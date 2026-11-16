import Foundation

enum Symptom: String, Codable, CaseIterable, Identifiable {
    case cramps = "Cramps", headache = "Headache", fatigue = "Fatigue", bloating = "Bloating"
    var id: String { rawValue }
}

// Gregorian civil days avoid changing a saved day during travel or daylight saving.
enum CivilDay {
    static var calendar: Calendar {
        var value = Calendar(identifier: .gregorian)
        value.timeZone = .current
        return value
    }

    static func key(_ date: Date, calendar: Calendar = calendar) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year!, parts.month!, parts.day!)
    }

    static func date(_ key: String, calendar: Calendar = calendar) -> Date? {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3,
              let date = calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: 12)),
              self.key(date, calendar: calendar) == key else { return nil }
        return date
    }

    static func adding(_ days: Int, to key: String, calendar: Calendar = calendar) -> String? {
        guard let date = date(key, calendar: calendar),
              let next = calendar.date(byAdding: .day, value: days, to: date) else { return nil }
        return self.key(next, calendar: calendar)
    }

    static func distance(from start: String, to end: String, calendar: Calendar = calendar) -> Int? {
        guard let a = date(start, calendar: calendar), let b = date(end, calendar: calendar) else { return nil }
        return calendar.dateComponents([.day], from: a, to: b).day
    }
}

struct SymptomDay: Codable, Equatable, Identifiable {
    var id: String
    var symptoms: Set<Symptom>
}

struct Period: Codable, Equatable, Identifiable {
    var id: UUID = UUID()
    var start: String
    // Inclusive: the last day of bleeding, not the first day without bleeding.
    var end: String?
    var days: [SymptomDay] = []

    func contains(_ day: String, today: String = CivilDay.key(Date())) -> Bool {
        start <= day && day <= (end ?? today)
    }
}

struct CyclePrediction: Equatable {
    var day: String
    var shortest: Int
    var longest: Int
    var cyclesUsed: Int
}

struct HistoryError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}

struct CycleHistory: Codable, Equatable {
    var version = 1
    var periods: [Period] = []

    var activePeriod: Period? { periods.first { $0.end == nil } }

    func validate() throws {
        guard version == 1 else { throw HistoryError(message: "This history needs a newer version of Lulie.") }
        guard Set(periods.map(\.id)).count == periods.count else {
            throw HistoryError(message: "This history contains duplicate periods.")
        }
        let sorted = periods.sorted { $0.start < $1.start }
        for (index, period) in sorted.enumerated() {
            guard CivilDay.date(period.start) != nil,
                  period.end.map({ CivilDay.date($0) != nil && $0 >= period.start }) ?? true else {
                throw HistoryError(message: "The last day must be on or after the first day.")
            }
            if index > 0 {
                guard let previousEnd = sorted[index - 1].end, previousEnd < period.start else {
                    throw HistoryError(message: "These dates overlap another period. Check your past periods.")
                }
            }
            guard Set(period.days.map(\.id)).count == period.days.count,
                  period.days.allSatisfy({ CivilDay.date($0.id) != nil && $0.id >= period.start && (period.end == nil || $0.id <= period.end!) }) else {
                throw HistoryError(message: "Saved symptoms fall outside these dates. Keep those days included, or remove their symptoms first.")
            }
        }
    }

    mutating func save(_ period: Period, today: String = CivilDay.key(Date())) throws {
        guard period.start <= today, period.end.map({ $0 <= today }) ?? true,
              period.days.allSatisfy({ $0.id <= today }) else {
            throw HistoryError(message: "Choose today or an earlier day.")
        }
        var updated = self
        updated.periods.removeAll { $0.id == period.id }
        updated.periods.append(period)
        updated.periods.sort { $0.start > $1.start }
        try updated.validate()
        self = updated
    }

    func prediction(calendar: Calendar = CivilDay.calendar) -> CyclePrediction? {
        let starts = periods.map(\.start).sorted().suffix(7)
        // Two observed intervals (three starts) before giving a personal estimate.
        guard starts.count >= 3 else { return nil }
        let intervals = zip(starts, starts.dropFirst()).compactMap {
            CivilDay.distance(from: $0.0, to: $0.1, calendar: calendar)
        }.sorted()
        guard intervals.count == starts.count - 1, let minimum = intervals.first,
              let maximum = intervals.last, minimum > 0, let latest = starts.last else { return nil }
        let middle = intervals.count / 2
        let median = intervals.count.isMultiple(of: 2)
            ? Int((Double(intervals[middle - 1] + intervals[middle]) / 2).rounded())
            : intervals[middle]
        guard let day = CivilDay.adding(median, to: latest, calendar: calendar) else { return nil }
        return CyclePrediction(day: day, shortest: minimum, longest: maximum, cyclesUsed: intervals.count)
    }
}

struct CycleRepository {
    let url: URL

    func load() throws -> CycleHistory {
        let manager = FileManager.default
        let history: CycleHistory
        if manager.fileExists(atPath: url.path) {
            let data = try Data(contentsOf: url)
            history = try JSONDecoder().decode(CycleHistory.self, from: data)
            try history.validate()
            // Rewrite older records with only the current schema, dropping retired fields.
            let fields = try JSONSerialization.jsonObject(with: data) as? [String: Any] ?? [:]
            if Set(fields.keys) != Set(["version", "periods"]) {
                try save(history)
            }
        } else {
            history = CycleHistory()
        }
        // Retired standalone logs are never imported into the period history.
        let retiredURL = url.deletingLastPathComponent().appendingPathComponent("logs.json")
        if manager.fileExists(atPath: retiredURL.path) {
            try manager.removeItem(at: retiredURL)
        }
        return history
    }

    func save(_ history: CycleHistory) throws {
        try history.validate()
        let data = try JSONEncoder().encode(history)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url, options: .atomic)
    }
}

struct PlannedReminder: Equatable {
    var id: String
    var components: DateComponents
}

enum ReminderPlan {
    static let prefix = "lulie.next-period."

    static func make(history: CycleHistory, hour: Int = 7, minute: Int = 0,
                     now: Date = Date(), calendar: Calendar = CivilDay.calendar) -> [PlannedReminder] {
        guard (0...23).contains(hour), (0...59).contains(minute), history.activePeriod == nil,
              let prediction = history.prediction(calendar: calendar) else { return [] }
        // Five days before the estimated start, through the estimated day itself.
        return (-5...0).compactMap { offset in
            guard let day = CivilDay.adding(offset, to: prediction.day, calendar: calendar),
                  let date = CivilDay.date(day, calendar: calendar) else { return nil }
            var components = calendar.dateComponents([.year, .month, .day], from: date)
            components.calendar = Calendar(identifier: .gregorian)
            // No pinned time zone: reminders use the wearer's local wall-clock time.
            components.hour = hour
            components.minute = minute
            guard let fireDate = calendar.date(from: components), fireDate > now else { return nil }
            return PlannedReminder(id: prefix + day, components: components)
        }
    }
}
