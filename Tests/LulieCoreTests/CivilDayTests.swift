import XCTest
@testable import LulieCore

final class CivilDayTests: XCTestCase {
    func testCivilDateAcrossDaylightSavingBoundary() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Chicago")!
        let date = calendar.date(from: DateComponents(year: 2026, month: 11, day: 1, hour: 12))!
        let key = CivilDay.key(date, calendar: calendar)
        XCTAssertEqual(key, "2026-11-01")
        XCTAssertEqual(CivilDay.key(try XCTUnwrap(CivilDay.date(key, calendar: calendar)), calendar: calendar), key)
    }
}
