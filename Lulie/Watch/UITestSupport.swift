#if DEBUG
import Foundation

// UI tests use a separate repository and preferences; never seed the wearer's history.
enum UITestSupport {
    static var session: String? {
        guard let value = ProcessInfo.processInfo.environment["LULIE_UI_TEST_SESSION"],
              UUID(uuidString: value) != nil else { return nil }
        return value
    }

    static var enabled: Bool { session != nil }

    static func repository() throws -> CycleRepository? {
        guard let session else { return nil }
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("LulieUITests").appendingPathComponent(session)
        let repository = CycleRepository(url: directory.appendingPathComponent("history.json"))
        if !FileManager.default.fileExists(atPath: repository.url.path) {
            var history = CycleHistory()
            let fixture = ProcessInfo.processInfo.environment["LULIE_UI_TEST_FIXTURE"]
            let today = CivilDay.key(Date())
            if fixture == "completed" {
                for offset in [-84, -56, -28] {
                    let start = CivilDay.adding(offset, to: today)!
                    try history.save(Period(start: start, end: CivilDay.adding(4, to: start)))
                }
            } else if fixture == "active" {
                try history.save(Period(start: today))
            }
            try repository.save(history)
        }
        return repository
    }

    static var defaults: UserDefaults? {
        session.flatMap { UserDefaults(suiteName: "com.bjhaid.lulie.uitests.\($0)") }
    }
}
#endif
