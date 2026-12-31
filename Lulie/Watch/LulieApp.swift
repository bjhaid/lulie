import SwiftUI
import Combine
import UserNotifications

extension Symptom {
    var displayName: String {
        switch self {
        case .fatigue: return "Tired"
        case .bloating: return "Bloated"
        default: return rawValue
        }
    }
}

@MainActor
final class CycleStore: ObservableObject {
    @Published private(set) var history = CycleHistory()
    @Published var errorMessage: String?
    private(set) var loaded = false
    private let repository: CycleRepository

    init() {
        #if DEBUG
        if UITestSupport.enabled {
            do {
                repository = try UITestSupport.repository()!
                history = try repository.load()
                loaded = true
            } catch {
                fatalError("Could not prepare isolated UI test history: \(error)")
            }
            return
        }
        #endif
        let directory = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Lulie")
        repository = CycleRepository(url: directory.appendingPathComponent("history.json"))
        do {
            history = try repository.load()
            loaded = true
        } catch {
            errorMessage = "Your history could not be opened. Restart Lulie to retry. Your saved file has been kept."
        }
    }

    func save(_ period: Period) -> Bool {
        var updated = history
        do {
            try updated.save(period)
            return persist(updated)
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    func delete(_ period: Period) -> Bool {
        var updated = history
        updated.periods.removeAll { $0.id == period.id }
        return persist(updated)
    }

    private func persist(_ updated: CycleHistory) -> Bool {
        guard loaded else {
            errorMessage = "Restart Lulie to reopen your history before making changes."
            return false
        }
        do {
            try repository.save(updated)
            history = updated
            return true
        } catch {
            errorMessage = "This change could not be saved. Please try again."
            return false
        }
    }
}

@MainActor
final class PeriodReminders: ObservableObject {
    @Published private(set) var enabled: Bool
    @Published private(set) var hour: Int
    @Published private(set) var minute: Int
    @Published private(set) var status = ""
    @Published private(set) var requestingPermission = false
    private let center = UNUserNotificationCenter.current()
    private let defaults: UserDefaults
    private var history: CycleHistory?
    private var revision = 0
    private var refreshing = false

    init() {
        #if DEBUG
        defaults = UITestSupport.defaults ?? .standard
        #else
        defaults = .standard
        #endif
        enabled = defaults.bool(forKey: "periodRemindersEnabled")
        hour = defaults.object(forKey: "periodReminderHour") as? Int ?? 7
        minute = defaults.integer(forKey: "periodReminderMinute")
    }

    func setEnabled(_ value: Bool) async {
        #if DEBUG
        if UITestSupport.enabled {
            enabled = value
            defaults.set(value, forKey: "periodRemindersEnabled")
            refresh(history)
            return
        }
        #endif
        guard !requestingPermission else { return }
        requestingPermission = true
        defer { requestingPermission = false }
        if value {
            do {
                guard try await center.requestAuthorization(options: [.alert, .sound]) else {
                    status = "Allow Lulie notifications in Watch Settings to receive reminders."
                    return
                }
            } catch {
                status = "Notifications could not be enabled. Please try again."
                return
            }
        }
        enabled = value
        defaults.set(value, forKey: "periodRemindersEnabled")
        refresh(history)
    }

    func setTime(hour: Int, minute: Int) {
        self.hour = hour
        self.minute = minute
        defaults.set(hour, forKey: "periodReminderHour")
        defaults.set(minute, forKey: "periodReminderMinute")
        refresh(history)
    }

    func refresh(_ history: CycleHistory?) {
        self.history = history
        #if DEBUG
        if UITestSupport.enabled {
            status = enabled ? "UI test reminders enabled (no notifications scheduled)." : "Off"
            return
        }
        #endif
        revision += 1
        guard !refreshing else { return }
        refreshing = true
        Task { await reconcile() }
    }

    // Serialize scheduling so a late notification-add cannot restore stale reminders.
    private func reconcile() async {
        while true {
            let current = revision
            let snapshot = history
            let settings = await center.notificationSettings()
            let pending = await center.pendingNotificationRequests()
            center.removePendingNotificationRequests(withIdentifiers: pending.map(\.identifier).filter {
                $0.hasPrefix(ReminderPlan.prefix)
            })
            // Remove old cycle check-ins from Notification Center as well.
            let delivered = await center.deliveredNotifications()
            center.removeDeliveredNotifications(withIdentifiers: delivered.map { $0.request.identifier }.filter {
                $0.hasPrefix(ReminderPlan.prefix)
            })
            let allowed = settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional
            let plan = enabled && allowed ? snapshot.map { ReminderPlan.make(history: $0, hour: hour, minute: minute) } ?? [] : []
            var schedulingError = false
            for item in plan {
                if revision != current { break }
                let content = UNMutableNotificationContent()
                content.title = "Lulie"
                content.body = "A little check-in. Open Lulie when you have a moment."
                content.sound = .default
                let request = UNNotificationRequest(identifier: item.id, content: content,
                    trigger: UNCalendarNotificationTrigger(dateMatching: item.components, repeats: false))
                do { try await center.add(request) }
                catch { schedulingError = true; break }
            }
            if current != revision { continue }
            if schedulingError {
                center.removePendingNotificationRequests(withIdentifiers: plan.map(\.id))
                status = "Reminders could not be set. Open Lulie to retry."
            } else if !enabled {
                status = "Off"
            } else if !allowed {
                status = "Notifications are blocked. Allow Lulie notifications in Watch Settings."
            } else if snapshot == nil {
                status = "Reminders are paused until your history can be opened."
            } else if snapshot?.activePeriod != nil {
                status = "Paused while your period is happening."
            } else if snapshot?.prediction() == nil {
                status = "Ready. Save three period starts to get reminders."
            } else if plan.isEmpty {
                status = "This reminder window has passed. Log your next period when it starts."
            } else {
                status = "On. Daily from five days before the estimate through the estimated day."
            }
            refreshing = false
            return
        }
    }
}

@main
struct LulieApp: App {
    @StateObject private var store = CycleStore()
    @StateObject private var reminders = PeriodReminders()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            rootView
                .modifier(PreviewTypography())
                .privacySensitive()
                .environmentObject(store)
                .environmentObject(reminders)
                .tint(BrandPalette.pink)
                .fontDesign(.rounded)
                .sensoryFeedback(.success, trigger: store.history)
                .task { refreshReminders() }
                .onChange(of: store.history) { _, _ in refreshReminders() }
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active { refreshReminders() }
                }
                .alert("Lulie", isPresented: Binding(
                    get: { store.errorMessage != nil },
                    set: { if !$0 { store.errorMessage = nil } }
                )) {
                    Button("OK") { store.errorMessage = nil }
                } message: { Text(store.errorMessage ?? "") }
        }
    }

    @ViewBuilder
    private var rootView: some View {
        #if DEBUG && targetEnvironment(simulator)
        if ProcessInfo.processInfo.environment["LULIE_PREVIEW_SYMPTOMS"] == "1",
           let period = store.history.activePeriod {
            BrandedNavigation { SymptomsEditor(periodID: period.id, day: CivilDay.key(Date())) }
        } else if ProcessInfo.processInfo.environment["LULIE_PREVIEW_DATE"] == "1" {
            BrandedNavigation { DayChooser(day: .constant(CivilDay.key(Date())), earliest: "2000-01-01", latest: CivilDay.key(Date())) }
        } else if ProcessInfo.processInfo.environment["LULIE_PREVIEW_HISTORY"] == "1" {
            BrandedNavigation { PeriodHistoryView() }
        } else if ProcessInfo.processInfo.environment["LULIE_PREVIEW_SETTINGS"] == "1" {
            BrandedNavigation { SettingsView() }
        } else if ProcessInfo.processInfo.environment["LULIE_PREVIEW_REMINDERS"] == "1" {
            BrandedNavigation { ReminderSettings() }
        } else { BrandedNavigation { HomeView() } }
        #else
        BrandedNavigation { HomeView() }
        #endif
    }

    private func refreshReminders() {
        reminders.refresh(store.loaded ? store.history : nil)
    }
}

struct HomeView: BrandedScreen {
    @EnvironmentObject private var store: CycleStore
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.isLuminanceReduced) private var dimmed
    @State private var today = CivilDay.key(Date())
    @State private var page = 0

    var screenTitle: String? { "Lulie" }
    var screenLayout: BrandScreenLayout { .fill }
    var screenContent: some View {
            ZStack {
                // The pager owns sizing for Today and Forecast. Nesting vertical
                // scroll containers here stalled scene creation on watchOS 27.3.1.
                // Keep the scrollable Tools page last.
                TabView(selection: $page) {
                    TodayPage(today: today).tag(0)
                    ForecastPage(today: today).tag(1)
                    ToolsPage().tag(2)
                }
                .tabViewStyle(.verticalPage)
                .opacity(dimmed ? 0 : 1)
                .accessibilityHidden(dimmed)
                if dimmed { CompanionMark(size: 48) }
            }
            .disabled(!store.loaded)
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { today = CivilDay.key(Date()) }
        }
        .onAppear {
            #if DEBUG && targetEnvironment(simulator)
            if let previewPage = ProcessInfo.processInfo.environment["LULIE_PREVIEW_PAGE"].flatMap(Int.init),
               (0...2).contains(previewPage) { page = previewPage }
            #endif
        }
    }
}

struct TodayPage: BrandedScreen {
    @EnvironmentObject private var store: CycleStore
    let today: String

    var screenLayout: BrandScreenLayout { .fill }
    var screenContent: some View {
        VStack(spacing: 6) {
            if let period = store.history.activePeriod {
                HStack(spacing: 8) {
                    CompanionMark(size: 40)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Day \(max(1, (CivilDay.distance(from: period.start, to: today) ?? 0) + 1))")
                            .font(.system(.title3, design: .rounded, weight: .bold))
                        if period.days.contains(where: { $0.id == today }) {
                            Label("Saved", systemImage: "checkmark.circle.fill")
                                .font(.caption).foregroundStyle(BrandPalette.blue)
                                .accessibilityLabel("Symptoms saved today")
                        } else {
                            Text("How you feel")
                                .font(.caption).foregroundStyle(BrandPalette.blue)
                        }
                    }
                }.privacySensitive()
                BrandedNavigationLink {
                    SymptomsEditor(periodID: period.id, day: today)
                } label: { Label("Symptoms", systemImage: "heart.fill") }
                    .buttonStyle(BrandButtonStyle(tint: BrandPalette.blue))
                BrandedNavigationLink {
                    PeriodEditor(period: period, ending: true)
                } label: { Label("End period", systemImage: "checkmark.circle") }
                    .buttonStyle(BrandButtonStyle())
            } else {
                CompanionMark(size: 64)
                Text("Here for you.")
                    .font(.system(.headline, design: .rounded))
                    .foregroundStyle(BrandPalette.blue)
                BrandedNavigationLink {
                    PeriodEditor(period: Period(start: today))
                } label: { Label("Start period", systemImage: "plus") }
                    .buttonStyle(BrandButtonStyle())
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 10)
    }
}

struct ForecastPage: BrandedScreen {
    @EnvironmentObject private var store: CycleStore
    let today: String

    var screenLayout: BrandScreenLayout { .fill }
    var screenContent: some View {
        VStack(spacing: 10) {
            Label("Next period", systemImage: "sparkles")
                .font(.system(.body, design: .rounded, weight: .semibold))
                .foregroundStyle(BrandPalette.blue)
            if let prediction = store.history.prediction(), let date = CivilDay.date(prediction.day) {
                VStack(spacing: 3) {
                    Text(prediction.day < today ? "Last estimate" : "Around")
                        .font(.caption).foregroundStyle(.white.opacity(0.85))
                    Text(date, format: .dateTime.month(.abbreviated).day())
                        .font(.system(.largeTitle, design: .rounded, weight: .bold))
                        .foregroundStyle(BrandPalette.blue)
                        .minimumScaleFactor(0.75)
                    Text("Dates can vary.")
                        .font(.caption).foregroundStyle(.white.opacity(0.85))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .modifier(BrandGlass(tint: BrandPalette.blue))
                .privacySensitive()
            } else {
                HStack(spacing: 12) {
                    ForEach(0..<3) { index in
                        Image(systemName: index < store.history.periods.count ? "heart.fill" : "heart")
                            .font(.title3)
                            .foregroundStyle(index < store.history.periods.count ? BrandPalette.pink : BrandPalette.blue)
                    }
                }
                .padding(.vertical, 8)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(min(3, store.history.periods.count)) of 3 period starts saved")
                Text("Getting to know you")
                    .font(.system(.headline, design: .rounded))
                Text("An estimate after 3 starts.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 10)
    }
}

struct ToolsPage: BrandedScreen {
    @EnvironmentObject private var reminders: PeriodReminders
    var screenContent: some View {
            VStack(spacing: 10) {
                BrandedNavigationLink { PeriodHistoryView() } label: {
                    Label("Past periods", systemImage: "calendar")
                }.buttonStyle(BrandButtonStyle(tint: BrandPalette.blue))
                BrandedNavigationLink { ReminderSettings() } label: {
                    Label("Reminders", systemImage: "bell.fill")
                }.buttonStyle(BrandButtonStyle())
                BrandedNavigationLink { SettingsView() } label: {
                    Label("Settings", systemImage: "gearshape")
                }.buttonStyle(BrandButtonStyle(tint: BrandPalette.blue))
            }
    }
}

struct PeriodEditor: BrandedScreen {
    @EnvironmentObject private var store: CycleStore
    @Environment(\.dismiss) private var dismiss
    @State private var draft: Period
    private let isNew: Bool
    private let ending: Bool

    init(period: Period, isNew: Bool = true, ending: Bool = false) {
        var draft = period
        if ending { draft.end = CivilDay.key(Date()) }
        _draft = State(initialValue: draft)
        self.isNew = isNew && !ending
        self.ending = ending
    }

    var screenTitle: String? { ending ? "End period" : isNew ? "Start period" : "Edit dates" }
    var screenContent: some View {
        VStack(alignment: .leading, spacing: 10) {
            if ending {
                Text("Choose the last day of bleeding.").font(.caption).foregroundStyle(.secondary)
            }
            if !ending {
                BrandedNavigationLink {
                    DayChooser(day: $draft.start, earliest: "2000-01-01", latest: draft.end ?? CivilDay.key(Date()))
                } label: { DateCard(title: "First day", day: draft.start, editable: true) }.buttonStyle(.plain)
            }
            if let end = draft.end {
                BrandedNavigationLink {
                    DayChooser(day: Binding(get: { draft.end ?? end }, set: { draft.end = $0 }),
                               earliest: draft.start, latest: CivilDay.key(Date()))
                } label: { DateCard(title: "Last day", day: end, editable: true) }.buttonStyle(.plain)
            }
            Button(ending ? "Save end date" : isNew ? "Start period" : "Save dates") {
                if store.save(draft) { dismiss() }
            }
            .buttonStyle(BrandButtonStyle())
            if isNew && !ending {
                Text("Starts today unless you choose another date.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}

struct DayChooser: BrandedScreen {
    @Environment(\.dismiss) private var dismiss
    @Binding var day: String
    let earliest: String
    let latest: String
    @State private var year = 2026
    @State private var month = 1
    @State private var number = 1
    @State private var choosingYear = false
    @State private var hasLoaded = false

    private var calendar: Calendar {
        var value = CivilDay.calendar
        value.locale = .current
        return value
    }
    private var daysInMonth: Int {
        let date = calendar.date(from: DateComponents(year: year, month: month, day: 1))!
        return calendar.range(of: .day, in: .month, for: date)!.count
    }
    private var choice: String { String(format: "%04d-%02d-%02d", year, month, min(number, daysInMonth)) }
    private var firstYear: Int { Int(earliest.prefix(4)) ?? 2000 }
    private var lastYear: Int { Int(latest.prefix(4)) ?? calendar.component(.year, from: Date()) }

    var screenTitle: String? { "Choose date" }
    var screenContent: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 4) {
                BrandWheel(title: "Month", selection: $month) {
                    ForEach(1...12, id: \.self) { Text(calendar.shortMonthSymbols[$0 - 1]).tag($0) }
                }
                BrandWheel(title: "Day", selection: $number) {
                    ForEach(1...daysInMonth, id: \.self) { Text(String($0)).tag($0) }
                }
            }.frame(height: 98)
            if let date = CivilDay.date(choice) {
                Text(date, format: .dateTime.month(.abbreviated).day().year())
                    .font(.headline).foregroundStyle(BrandPalette.blue)
                    .frame(maxWidth: .infinity)
            }
            Button { choosingYear = true } label: {
                Text("Year \(year.formatted(.number.grouping(.never)))")
            }.buttonStyle(BrandButtonStyle(tint: BrandPalette.blue))
            Button("Use date") { day = choice; dismiss() }
                .buttonStyle(BrandButtonStyle())
                .disabled(choice < earliest || choice > latest)
            if choice < earliest || choice > latest {
                Text("Choose a date within these period dates, up to today.")
                    .font(.caption).foregroundStyle(BrandPalette.blue)
            }
        }
        .brandSheet(isPresented: $choosingYear) {
            YearChooser(year: $year, range: firstYear...max(firstYear, lastYear))
        }
        .onAppear {
            guard !hasLoaded else { return }
            let parts = calendar.dateComponents([.year, .month, .day], from: CivilDay.date(day) ?? Date())
            year = parts.year!; month = parts.month!; number = parts.day!
            hasLoaded = true
        }
        .onChange(of: month) { _, _ in number = min(number, daysInMonth) }
        .onChange(of: year) { _, _ in number = min(number, daysInMonth) }
    }
}

struct YearChooser: BrandedScreen {
    @Environment(\.dismiss) private var dismiss
    @Binding var year: Int
    let range: ClosedRange<Int>

    var screenTitle: String? { "Year" }
    var screenLayout: BrandScreenLayout { .fill }
    var screenContent: some View {
        ScrollViewReader { proxy in
            BrandScroll {
                ForEach(Array(range.reversed()), id: \.self) { value in
                    Button {
                        year = value
                        dismiss()
                    } label: {
                        HStack {
                            Text(String(value))
                            if year == value { Image(systemName: "checkmark") }
                        }
                    }
                    .buttonStyle(BrandButtonStyle(tint: year == value ? BrandPalette.pink : BrandPalette.blue))
                    .accessibilityAddTraits(year == value ? [.isSelected] : [])
                    .id(value)
                }
            }.onAppear { proxy.scrollTo(year, anchor: .center) }
        }
    }
}

struct SymptomsEditor: BrandedScreen {
    @EnvironmentObject private var store: CycleStore
    @Environment(\.dismiss) private var dismiss
    let periodID: UUID
    @State private var day: String
    @State private var symptoms: Set<Symptom> = []
    @State private var loaded = false
    @State private var confirmingDelete = false
    @Environment(\.isLuminanceReduced) private var dimmed
    @Environment(\.dynamicTypeSize) private var typeSize

    init(periodID: UUID, day: String) {
        self.periodID = periodID
        _day = State(initialValue: day)
    }
    private var period: Period? { store.history.periods.first { $0.id == periodID } }

    private func symbol(for symptom: Symptom) -> String {
        switch symptom {
        case .cramps: return "bolt.heart.fill"
        case .headache: return "brain.head.profile"
        case .fatigue: return "moon.zzz.fill"
        case .bloating: return "cloud.fill"
        }
    }

    var screenTitle: String? {
        day == CivilDay.key(Date()) ? "Today" : CivilDay.date(day)?.formatted(.dateTime.month(.abbreviated).day()) ?? "Symptoms"
    }
    var screenLayout: BrandScreenLayout { .fill }
    var screenContent: some View {
        GeometryReader { geometry in
            let singleColumn = geometry.size.width < 190 || typeSize >= .xxLarge
            BrandScroll(verticalInset: 8) {
            VStack(spacing: 10) {
                if let period {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: singleColumn ? 1 : 2), spacing: 8) {
                        ForEach(Symptom.allCases) { symptom in
                            let selected = symptoms.contains(symptom)
                            Button {
                                if selected { symptoms.remove(symptom) }
                                else { symptoms.insert(symptom) }
                            } label: {
                                Group {
                                    if singleColumn {
                                        HStack(spacing: 10) {
                                            Image(systemName: selected ? "checkmark.circle.fill" : symbol(for: symptom))
                                                .font(.title3).frame(width: 24)
                                            Text(symptom.displayName)
                                                .lineLimit(1).minimumScaleFactor(0.85)
                                                .layoutPriority(1)
                                            Spacer(minLength: 0)
                                        }.padding(.horizontal, 12)
                                    } else {
                                        VStack(spacing: 6) {
                                            Image(systemName: selected ? "checkmark.circle.fill" : symbol(for: symptom))
                                                .font(.title3)
                                            Text(symptom.displayName).lineLimit(1).minimumScaleFactor(0.85)
                                        }.padding(.horizontal, 4)
                                    }
                                }
                                .font(.system(.body, design: .rounded, weight: .semibold))
                                .foregroundStyle(selected ? BrandPalette.ink : .white)
                                .frame(maxWidth: .infinity, minHeight: singleColumn ? 44 : 64)
                                .background(selected ? BrandPalette.blue : BrandPalette.blueSurface,
                                            in: RoundedRectangle(cornerRadius: 20))
                                .overlay(RoundedRectangle(cornerRadius: 20)
                                    .strokeBorder(BrandPalette.blue.opacity(selected ? 1 : 0.35), lineWidth: 1))
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(symptom.displayName)
                            .accessibilityValue(selected ? "Selected" : "Not selected")
                            .accessibilityAddTraits(selected ? [.isSelected] : [])
                        }
                    }
                    Button("Save symptoms") {
                        guard var updated = self.period else { return }
                        updated.days.removeAll { $0.id == day }
                        updated.days.append(SymptomDay(id: day, symptoms: symptoms))
                        if store.save(updated) { dismiss() }
                    }.buttonStyle(BrandButtonStyle())
                    Text(symptoms.isEmpty ? "Nothing to add? You can save as is." : "Choose what fits today.")
                        .font(.caption).foregroundStyle(.secondary)
                    BrandedNavigationLink {
                        DayChooser(day: $day, earliest: period.start, latest: period.end ?? CivilDay.key(Date()))
                    } label: { Label("Change date", systemImage: "calendar") }
                        .accessibilityHint("Choose which day's symptoms to log.")
                        .buttonStyle(BrandButtonStyle(tint: BrandPalette.blue))
                    if period.days.contains(where: { $0.id == day }) {
                        Button("Remove this log", role: .destructive) { confirmingDelete = true }
                            .confirmationDialog("Remove this day's symptoms?", isPresented: $confirmingDelete, titleVisibility: .visible) {
                                Button("Remove log", role: .destructive) {
                                    guard var updated = self.period else { return }
                                    updated.days.removeAll { $0.id == day }
                                    if store.save(updated) { dismiss() }
                                }
                            }
                    }
                }
            }
            }
        }
        .privacySensitive()
        .redacted(reason: dimmed ? .placeholder : [])
        .onAppear { if !loaded { loadDay(); loaded = true } }
        .onChange(of: day) { _, _ in loadDay() }
    }
    private func loadDay() { symptoms = period?.days.first { $0.id == day }?.symptoms ?? [] }
}

struct PeriodHistoryView: BrandedScreen {
    @EnvironmentObject private var store: CycleStore
    var screenTitle: String? { "Past periods" }
    var screenContent: some View {
        VStack(alignment: .leading, spacing: 10) {
            BrandedNavigationLink { PastPeriodEditor() } label: {
                Label("Add past period", systemImage: "plus")
            }.buttonStyle(BrandButtonStyle())
            if store.history.periods.isEmpty {
                Text("Your periods will appear here.")
                    .foregroundStyle(.secondary).padding(.vertical, 12)
            }
            ForEach(store.history.periods.sorted { $0.start > $1.start }) { period in
                BrandedNavigationLink { PeriodDetail(periodID: period.id) } label: {
                    DateCard(title: period.end == nil ? "Happening now" : "Period", day: period.start, editable: true)
                }.buttonStyle(.plain)
            }
        }
    }
}

struct PastPeriodEditor: BrandedScreen {
    @EnvironmentObject private var store: CycleStore
    @Environment(\.dismiss) private var dismiss
    @State private var start = CivilDay.key(Date())
    @State private var end = CivilDay.key(Date())
    var screenTitle: String? { "Past period" }
    var screenContent: some View {
        VStack(alignment: .leading, spacing: 10) {
            BrandedNavigationLink { DayChooser(day: $start, earliest: "2000-01-01", latest: end) } label: {
                DateCard(title: "First day", day: start, editable: true)
            }.buttonStyle(.plain)
            BrandedNavigationLink { DayChooser(day: $end, earliest: start, latest: CivilDay.key(Date())) } label: {
                DateCard(title: "Last day of bleeding", day: end, editable: true)
            }.buttonStyle(.plain)
            Button("Save period") {
                if store.save(Period(start: start, end: end)) { dismiss() }
            }.buttonStyle(BrandButtonStyle())
        }
    }
}

struct PeriodDetail: BrandedScreen {
    @EnvironmentObject private var store: CycleStore
    @Environment(\.dismiss) private var dismiss
    let periodID: UUID
    @State private var confirmingDelete = false
    private var period: Period? { store.history.periods.first { $0.id == periodID } }
    var screenTitle: String? { "Period" }
    var screenContent: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let period {
                DateCard(title: "First day", day: period.start)
                if let end = period.end { DateCard(title: "Last day", day: end) }
                else { Text("Happening now").foregroundStyle(BrandPalette.pink) }
                BrandedNavigationLink { PeriodEditor(period: period, isNew: false) } label: {
                    Label("Edit dates", systemImage: "calendar")
                }.buttonStyle(BrandButtonStyle(tint: BrandPalette.blue))
                if period.end != nil && store.history.activePeriod == nil {
                    Button("Still happening") {
                        var reopened = period
                        reopened.end = nil
                        _ = store.save(reopened)
                    }.buttonStyle(BrandButtonStyle(tint: BrandPalette.blue))
                }
                BrandedNavigationLink {
                    SymptomsEditor(periodID: period.id,
                        day: period.contains(CivilDay.key(Date())) ? CivilDay.key(Date()) : period.end ?? period.start)
                } label: { Label("Log symptoms", systemImage: "heart.fill") }
                    .buttonStyle(BrandButtonStyle())
                Text("Saved days").font(.headline).foregroundStyle(BrandPalette.blue)
                    .padding(.top, 6)
                if period.days.isEmpty { Text("No symptoms logged yet.").foregroundStyle(.secondary) }
                ForEach(period.days.sorted { $0.id > $1.id }) { day in
                    BrandedNavigationLink { SymptomsEditor(periodID: period.id, day: day.id) } label: {
                        VStack(alignment: .leading, spacing: 5) {
                            if let date = CivilDay.date(day.id) {
                                Text(date, format: .dateTime.month(.abbreviated).day()).font(.headline)
                            }
                            Text(day.symptoms.isEmpty ? "No symptoms" : day.symptoms.map(\.displayName).sorted().joined(separator: ", "))
                                .font(.caption).foregroundStyle(BrandPalette.blue)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading).padding(12)
                        .modifier(BrandGlass(tint: BrandPalette.blue))
                    }.buttonStyle(.plain)
                }
                Button("Delete period", role: .destructive) { confirmingDelete = true }
                    .buttonStyle(.bordered).tint(.red)
                    .confirmationDialog("Delete this period and its symptoms?", isPresented: $confirmingDelete, titleVisibility: .visible) {
                        Button("Delete period", role: .destructive) { if store.delete(period) { dismiss() } }
                    }
            }
        }
    }
}

struct ReminderSettings: BrandedScreen {
    @EnvironmentObject private var reminders: PeriodReminders
    var screenTitle: String? { "Reminders" }
    private var selectedTime: String {
        let hour = reminders.hour % 12 == 0 ? 12 : reminders.hour % 12
        return "\(hour):\(String(format: "%02d", reminders.minute)) \(reminders.hour < 12 ? "a.m." : "p.m.")"
    }
    var screenContent: some View {
        BrandToggle(title: "Remind me", isOn: Binding(get: { reminders.enabled }, set: { value in
            Task { await reminders.setEnabled(value) }
        })).disabled(reminders.requestingPermission)
        HStack(spacing: 4) {
            BrandWheel(title: "Hour", selection: Binding(get: { reminders.hour }, set: {
                reminders.setTime(hour: $0, minute: reminders.minute)
            })) {
                ForEach(0...23, id: \.self) { hour in
                    Text("\(hour % 12 == 0 ? 12 : hour % 12)\(hour < 12 ? "am" : "pm")").tag(hour)
                }
            }
            BrandWheel(title: "Minute", selection: Binding(get: { reminders.minute }, set: {
                reminders.setTime(hour: reminders.hour, minute: $0)
            })) {
                ForEach(0...59, id: \.self) { Text(String(format: "%02d", $0)).tag($0) }
            }
        }.frame(height: 98)
        Text(selectedTime).font(.headline).foregroundStyle(BrandPalette.blue)
            .frame(maxWidth: .infinity)
        BrandCard {
            Text(reminders.status).foregroundStyle(BrandPalette.blue)
            Text("One daily reminder, starting five days before the estimate. Logging a period start stops the remaining reminders.")
            Text("The message simply says: A little check-in.").foregroundStyle(.secondary)
        }
    }
}

struct SettingsView: BrandedScreen {
    @EnvironmentObject private var store: CycleStore
    var screenTitle: String? { "Settings" }
    var screenContent: some View {
        BrandedNavigationLink { ReminderSettings() } label: {
            Label("Reminders", systemImage: "bell")
        }
        Text("Estimates").font(.headline).foregroundStyle(BrandPalette.blue).padding(.top, 6)
        BrandCard {
            Text("Lulie learns from the time between your period starts. It uses the middle length of your last six cycles, after at least three starts.")
            if let prediction = store.history.prediction() {
                Text("Based on \(prediction.cyclesUsed) cycles. Saved lengths: \(prediction.shortest)–\(prediction.longest) days.")
                    .foregroundStyle(BrandPalette.blue)
            }
            Text("Dates can vary, especially when periods first begin. An estimate is a guide, not a promise.")
        }
        Text("Your privacy").font(.headline).foregroundStyle(BrandPalette.blue).padding(.top, 6)
        BrandCard {
            Text("Your history stays on this Watch. No account or phone app is needed.")
            Text("There is no backup or export yet. Removing Lulie or resetting the Watch can erase your history.")
        }
        BrandedNavigationLink { PrivacyPolicyView() } label: {
            Label("Privacy policy", systemImage: "hand.raised")
        }
        Text("Support").font(.headline).foregroundStyle(BrandPalette.blue).padding(.top, 6)
        BrandCard {
            Text("roomers_spoked.98@icloud.com")
            Text("Please do not email health records or screenshots of your history.").foregroundStyle(.secondary)
        }
        Text("About").font(.headline).foregroundStyle(BrandPalette.blue).padding(.top, 6)
        BrandCard { Text("Lulie") }
    }
}

struct PrivacyPolicyView: BrandedScreen {
    var screenTitle: String? { "Privacy policy" }
    var screenContent: some View {
        Text("Effective December 23, 2026").font(.caption).foregroundStyle(.secondary)
        BrandCard {
            Text("On your Watch").font(.headline)
            Text("Lulie stores your period dates, optional symptoms, and reminder preferences locally. It uses them on this device to show history, calculate estimates, and schedule optional local notifications.")
            Text("The app does not upload your records to the developer. It has no account system, advertising, analytics, tracking, third-party SDKs, HealthKit access, or developer-operated server. We do not sell or share your health records.")
        }
        BrandCard {
            Text("Your choices").font(.headline)
            Text("Edit or delete records in Past periods. Deleting a period also deletes its symptom logs. You can disable reminders in Lulie or revoke notification permission in Watch settings.")
            Text("Records remain until you delete them or app storage is removed. Removing the app removes its local data. System-managed backups, if any, depend on Apple and your device settings. Lulie has no in-app backup, export, or cloud sync. We cannot access or recover your records.")
        }
        BrandCard {
            Text("Support and external services").font(.headline)
            Text("If you email support, our email services handle that correspondence. We use your message and reply address to respond. You may request deletion of support correspondence. Please do not send health records or sensitive information.")
            Text("GitHub handles visits to the public support repository under its privacy policy. Apple handles App Store downloads and system services under its policies and your settings.")
            Text("We will update this policy and its effective date if our practices change.")
            Text("Contact: roomers_spoked.98@icloud.com")
        }
    }
}
