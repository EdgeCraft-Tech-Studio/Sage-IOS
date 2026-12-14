import XCTest

final class RulesStoreTests: XCTestCase {
    private var suite = ""

    override func setUp() {
        super.setUp()
        suite = "sage.tests.\(UUID().uuidString)"
    }

    override func tearDown() {
        UserDefaults.standard.removePersistentDomain(forName: suite)
        super.tearDown()
    }

    private func makeDefaults() throws -> UserDefaults {
        try XCTUnwrap(UserDefaults(suiteName: suite))
    }

    private func sample() -> Rules {
        Rules(
            schema: 1,
            dailyLimitMinutes: 90,
            warnPercent: 75,
            bedtime: Rules.Bedtime(enabled: false, start: "23:00", end: "07:00"),
            graceMinutes: [5, 2],
            timeZone: "Africa/Addis_Ababa"
        )
    }

    func testNothingStoredLoadsNil() throws {
        XCTAssertNil(RulesStore(defaults: try makeDefaults()).load())
    }

    func testSaveThenLoadRoundTrip() throws {
        let store = RulesStore(defaults: try makeDefaults())
        try store.save(sample())
        XCTAssertEqual(store.load(), sample())
    }

    func testInvalidRulesAreNeverSavedAndKeepThePreviousValue() throws {
        let store = RulesStore(defaults: try makeDefaults())
        try store.save(sample())
        var bad = sample()
        bad.dailyLimitMinutes = 5
        XCTAssertThrowsError(try store.save(bad)) { XCTAssertEqual($0 as? RulesError, .dailyLimitOutOfRange) }
        XCTAssertEqual(store.load(), sample())
    }

    func testCorruptStoredDataLoadsNil() throws {
        let defaults = try makeDefaults()
        let store = RulesStore(defaults: defaults)
        let corruptValues: [Any] = [
            Data([0x00, 0x01, 0x02]), // not JSON
            Data("{}".utf8), // missing fields
            "a string, not Data", // wrong type
            42, // wrong type
            Data(repeating: 0x20, count: Rules.maxEncodedBytes + 1), // oversized
            Data(#"{"schema":2,"dailyLimitMinutes":90,"warnPercent":75,"bedtime":{"enabled":false,"start":"23:00","end":"07:00"},"graceMinutes":[5],"timeZone":"UTC"}"#.utf8), // future schema
            Data(#"{"schema":1,"dailyLimitMinutes":9000,"warnPercent":75,"bedtime":{"enabled":false,"start":"23:00","end":"07:00"},"graceMinutes":[5],"timeZone":"UTC"}"#.utf8), // out of range
        ]
        for value in corruptValues {
            defaults.set(value, forKey: RulesStore.key)
            XCTAssertNil(store.load(), "\(value)")
        }
    }

    func testClearRemovesTheValue() throws {
        let store = RulesStore(defaults: try makeDefaults())
        try store.save(sample())
        store.clear()
        XCTAssertNil(store.load())
    }

    func testStoredSizeStaysSmall() throws {
        let defaults = try makeDefaults()
        try RulesStore(defaults: defaults).save(sample())
        let size = defaults.data(forKey: RulesStore.key)?.count ?? Int.max
        XCTAssertLessThan(size, Rules.maxEncodedBytes)
    }
}
