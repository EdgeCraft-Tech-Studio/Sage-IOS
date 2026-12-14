import XCTest

final class SelectionStoreTests: XCTestCase {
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

    func testRoundTripAndClear() throws {
        let store = SelectionStore(defaults: try makeDefaults())
        XCTAssertNil(store.loadBlob())
        let blob = Data([1, 2, 3, 4, 5])
        try store.saveBlob(blob)
        XCTAssertEqual(store.loadBlob(), blob)
        store.clear()
        XCTAssertNil(store.loadBlob())
    }

    func testEmptyBlobIsRejected() throws {
        let store = SelectionStore(defaults: try makeDefaults())
        XCTAssertThrowsError(try store.saveBlob(Data())) { XCTAssertEqual($0 as? SharedStorageError, .invalidInput) }
        XCTAssertNil(store.loadBlob())
    }

    func testSizeCapBoundary() throws {
        let store = SelectionStore(defaults: try makeDefaults())
        let exactlyAtCap = Data(repeating: 0xAB, count: SelectionStore.maxBytes)
        XCTAssertNoThrow(try store.saveBlob(exactlyAtCap))
        XCTAssertEqual(store.loadBlob()?.count, SelectionStore.maxBytes)

        let overCap = Data(repeating: 0xCD, count: SelectionStore.maxBytes + 1)
        XCTAssertThrowsError(try store.saveBlob(overCap)) { XCTAssertEqual($0 as? SharedStorageError, .tooLarge) }
        XCTAssertEqual(store.loadBlob()?.count, SelectionStore.maxBytes, "a refused save must not change the stored value")
    }

    func testOversizedOrWrongTypeStoredValueLoadsNil() throws {
        let defaults = try makeDefaults()
        let store = SelectionStore(defaults: defaults)
        defaults.set(Data(repeating: 1, count: SelectionStore.maxBytes + 1), forKey: SelectionStore.key)
        XCTAssertNil(store.loadBlob())
        defaults.set("a string", forKey: SelectionStore.key)
        XCTAssertNil(store.loadBlob())
        defaults.set(Data(), forKey: SelectionStore.key)
        XCTAssertNil(store.loadBlob())
    }

    func testCapIsHalfAMegabyte() {
        XCTAssertEqual(SelectionStore.maxBytes, 524_288)
    }
}
