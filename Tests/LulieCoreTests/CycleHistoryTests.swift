import XCTest
@testable import LulieCore

final class CycleHistoryTests: XCTestCase {
    private var calendar: Calendar {
        var value = Calendar(identifier: .gregorian)
        value.timeZone = TimeZone(identifier: "America/Chicago")!
        return value
    }
    private func date(_ key: String, hour: Int = 12) -> Date {
        let day = CivilDay.date(key, calendar: calendar)!
        return calendar.date(bySettingHour: hour, minute: 0, second: 0, of: day)!
    }
    private func history(_ starts: [String]) throws -> CycleHistory {
        var value = CycleHistory()
        for start in starts {
            try value.save(Period(start: start, end: CivilDay.adding(4, to: start)), today: "2027-12-31")
        }
        return value
    }

    func testStartEndAndSymptomsSurviveRepositoryRecreation() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let repository = CycleRepository(url: folder.appendingPathComponent("history.json"))
        var value = try repository.load()
        var period = Period(start: "2026-11-10")
        try value.save(period, today: "2026-11-15")
        XCTAssertEqual(value.activePeriod?.id, period.id)
        period.days = [SymptomDay(id: "2026-11-10", symptoms: [.cramps]), SymptomDay(id: "2026-11-11", symptoms: [])]
        period.end = "2026-11-14"
        try value.save(period, today: "2026-11-15")
        try repository.save(value)
        let reloaded = try repository.load()
        XCTAssertEqual(reloaded, value)
        XCTAssertNil(reloaded.activePeriod)
        XCTAssertEqual(reloaded.periods.count, 1)
        XCTAssertEqual(reloaded.periods[0].days[1].symptoms, [])
    }

    func testOverlappingOrSecondActivePeriodIsRejectedWithoutChangingHistory() throws {
        var value = CycleHistory()
        try value.save(Period(start: "2026-11-10"), today: "2026-11-15")
        let original = value
        XCTAssertThrowsError(try value.save(Period(start: "2026-11-12"), today: "2026-11-15"))
        XCTAssertThrowsError(try value.save(Period(start: "2026-11-08", end: "2026-11-10"), today: "2026-11-15"))
        XCTAssertEqual(value, original)
    }

    func testInvalidFutureAndReversedDatesAreRejected() {
        var value = CycleHistory()
        for period in [Period(start: "2026-02-30"), Period(start: "2026-11-16"),
                       Period(start: "2026-11-10", end: "2026-11-09"),
                       Period(start: "2026-11-10", end: "2026-11-16")] {
            XCTAssertThrowsError(try value.save(period, today: "2026-11-15"))
        }
        XCTAssertTrue(value.periods.isEmpty)
    }

    func testEndDayIsInclusiveAndSameDayPeriodIsAllowed() throws {
        var value = CycleHistory()
        let period = Period(start: "2026-11-10", end: "2026-11-10",
                            days: [SymptomDay(id: "2026-11-10", symptoms: [.headache])])
        try value.save(period, today: "2026-11-15")
        XCTAssertTrue(period.contains("2026-11-10"))
        XCTAssertFalse(period.contains("2026-11-11"))
    }

    func testChangingBoundsCannotSilentlyLoseSymptoms() throws {
        var value = CycleHistory()
        var period = Period(start: "2026-11-10", end: "2026-11-14",
                            days: [SymptomDay(id: "2026-11-14", symptoms: [.cramps])])
        try value.save(period, today: "2026-11-15")
        let original = value
        period.end = "2026-11-13"
        XCTAssertThrowsError(try value.save(period, today: "2026-11-15"))
        XCTAssertEqual(value, original)
    }

    func testPredictionUsesStartsRatherThanEndDatesAndNeedsThreeStarts() throws {
        var value = try history(["2026-08-01", "2026-08-29"])
        XCTAssertNil(value.prediction())
        try value.save(Period(start: "2026-09-28", end: "2026-10-04"), today: "2026-11-15")
        XCTAssertEqual(value.prediction(), CyclePrediction(day: "2026-10-27", shortest: 28, longest: 30, cyclesUsed: 2))
    }

    func testMedianResistsOneLongIntervalAndUsesOnlySixRecentCycles() throws {
        let starts = ["2026-01-01", "2026-01-11", "2026-02-08", "2026-03-08", "2026-04-05", "2026-05-03", "2026-05-31", "2026-08-29"]
        let value = try history(starts)
        XCTAssertEqual(value.prediction()?.day, "2026-09-26")
        XCTAssertEqual(value.prediction()?.cyclesUsed, 6)
        XCTAssertEqual(value.prediction()?.shortest, 28)
        XCTAssertEqual(value.prediction()?.longest, 90)
    }

    func testPredictionRecalculatesAfterEditOrDeletion() throws {
        var value = try history(["2026-08-01", "2026-08-29", "2026-09-26"])
        XCTAssertEqual(value.prediction()?.day, "2026-10-24")
        var latest = value.periods[0]
        latest.start = "2026-09-28"
        latest.end = "2026-10-02"
        try value.save(latest, today: "2026-11-15")
        XCTAssertEqual(value.prediction()?.day, "2026-10-27")
        value.periods.removeAll { $0.id == latest.id }
        XCTAssertNil(value.prediction())
    }

    func testSixRemindersBeginFiveDaysBeforeEstimateAtSevenAMAcrossDST() throws {
        let value = try history(["2026-08-15", "2026-09-12", "2026-10-10"])
        XCTAssertEqual(value.prediction(calendar: calendar)?.day, "2026-11-07")
        let plan = ReminderPlan.make(history: value, now: date("2026-11-01"), calendar: calendar)
        XCTAssertEqual(plan.count, 6)
        XCTAssertEqual(plan.first?.id, ReminderPlan.prefix + "2026-11-02")
        XCTAssertEqual(plan.last?.id, ReminderPlan.prefix + "2026-11-07")
        XCTAssertTrue(plan.allSatisfy { $0.components.hour == 7 && $0.components.minute == 0 && $0.components.timeZone == nil })
        for reminder in plan {
            let fireDate = try XCTUnwrap(calendar.date(from: reminder.components))
            XCTAssertEqual(calendar.component(.hour, from: fireDate), 7)
        }
    }

    func testNoPastRemindersOrNotificationsWithoutEnoughHistory() throws {
        let value = try history(["2026-08-15", "2026-09-12", "2026-10-10"])
        let remaining = ReminderPlan.make(history: value, now: date("2026-11-05", hour: 8), calendar: calendar)
        XCTAssertEqual(remaining.map(\.id), ["2026-11-06", "2026-11-07"].map { ReminderPlan.prefix + $0 })
        XCTAssertTrue(ReminderPlan.make(history: value, now: date("2026-11-08"), calendar: calendar).isEmpty)
        XCTAssertTrue(ReminderPlan.make(history: CycleHistory(), calendar: calendar).isEmpty)
    }

    func testStartingEarlyCancelsReminderPlanAndTimeCanBeChanged() throws {
        var value = try history(["2026-08-15", "2026-09-12", "2026-10-10"])
        let oldPlan = ReminderPlan.make(history: value, hour: 18, minute: 30, now: date("2026-11-01"), calendar: calendar)
        XCTAssertEqual(oldPlan.first?.components.hour, 18)
        XCTAssertEqual(oldPlan.first?.components.minute, 30)
        try value.save(Period(start: "2026-11-03"), today: "2026-11-03")
        XCTAssertTrue(ReminderPlan.make(history: value, now: date("2026-11-03"), calendar: calendar).isEmpty)
    }

    func testCivilDayMathUsesCalendarDaysAcrossDSTAndLeapDay() {
        XCTAssertEqual(CivilDay.adding(1, to: "2026-10-31", calendar: calendar), "2026-11-01")
        XCTAssertEqual(CivilDay.distance(from: "2026-10-31", to: "2026-11-02", calendar: calendar), 2)
        XCTAssertEqual(CivilDay.adding(1, to: "2028-02-28", calendar: calendar), "2028-02-29")
        XCTAssertNil(CivilDay.date("2026-02-29", calendar: calendar))
    }

    func testRetiredFieldsAndStandaloneLogsAreDeletedWithoutChangingPeriods() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("history.json")
        let retiredURL = folder.appendingPathComponent("logs.json")
        var expected = CycleHistory()
        try expected.save(Period(start: "2026-11-10", end: "2026-11-14",
                                 days: [SymptomDay(id: "2026-11-11", symptoms: [.cramps])]),
                          today: "2026-11-15")
        var oldRecord = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(expected)) as? [String: Any])
        oldRecord["earlierLogs"] = [["id": "2026-10-01", "flow": "Heavy", "symptoms": ["Headache"]]]
        try JSONSerialization.data(withJSONObject: oldRecord).write(to: url)
        try Data("retired standalone log".utf8).write(to: retiredURL)
        let repository = CycleRepository(url: url)
        XCTAssertEqual(try repository.load(), expected)
        let saved = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        XCTAssertEqual(Set(saved.keys), Set(["version", "periods"]))
        XCTAssertFalse(FileManager.default.fileExists(atPath: retiredURL.path))
        XCTAssertEqual(try repository.load(), expected)
    }

    func testStandaloneLogsAreDeletedWithoutCreatingPeriodDates() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let retiredURL = folder.appendingPathComponent("logs.json")
        try Data("retired log, including unreadable content".utf8).write(to: retiredURL)
        let repository = CycleRepository(url: folder.appendingPathComponent("history.json"))
        XCTAssertEqual(try repository.load(), CycleHistory())
        XCTAssertFalse(FileManager.default.fileExists(atPath: retiredURL.path))
    }

    func testInvalidHistoryStopsCleanupAndRemainsUntouched() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("history.json")
        let retiredURL = folder.appendingPathComponent("logs.json")
        let original = Data("unreadable history".utf8)
        try original.write(to: url)
        try Data("retired log".utf8).write(to: retiredURL)
        XCTAssertThrowsError(try CycleRepository(url: url).load())
        XCTAssertEqual(try Data(contentsOf: url), original)
        XCTAssertTrue(FileManager.default.fileExists(atPath: retiredURL.path))
    }

    func testCorruptOrUnsupportedHistoryIsPreserved() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("history.json")
        let repository = CycleRepository(url: url)
        for bytes in [Data("damaged history".utf8), Data(#"{"version":999,"periods":[],"earlierLogs":[]}"#.utf8)] {
            try bytes.write(to: url)
            XCTAssertThrowsError(try repository.load())
            XCTAssertEqual(try Data(contentsOf: url), bytes)
        }
    }
}
