import XCTest
@testable import LulieCore

final class LogRepositoryTests: XCTestCase {
    func testEntriesSurviveRepositoryRecreation() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("nested/logs.json")
        let repository = LogRepository(url: url)
        XCTAssertEqual(try repository.load(), [])
        let log = DayLog(id: "2026-11-15", flow: .light, symptoms: [.cramps, .fatigue])
        try repository.save([log])
        XCTAssertEqual(try LogRepository(url: url).load(), [log])
        try repository.save([])
        XCTAssertEqual(try LogRepository(url: url).load(), [])
    }

    func testCorruptHistoryIsReportedAndPreserved() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        let bytes = Data("damaged history".utf8)
        try bytes.write(to: url)
        XCTAssertThrowsError(try LogRepository(url: url).load())
        XCTAssertEqual(try Data(contentsOf: url), bytes)
    }

    func testCivilDateAcrossDaylightSavingBoundary() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Chicago")!
        let date = calendar.date(from: DateComponents(year: 2026, month: 11, day: 1, hour: 12))!
        let key = DayLog.dayKey(for: date, calendar: calendar)
        XCTAssertEqual(key, "2026-11-01")
        let log = DayLog(id: key, flow: .medium, symptoms: [])
        XCTAssertEqual(DayLog.dayKey(for: try XCTUnwrap(log.date(calendar: calendar)), calendar: calendar), key)
    }
}
