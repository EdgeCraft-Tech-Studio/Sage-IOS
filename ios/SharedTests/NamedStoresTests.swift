import XCTest

final class NamedStoresTests: XCTestCase {
    func testNamesAreExactlyAsAgreed() {
        XCTAssertEqual(NamedStores.limits, "limits")
        XCTAssertEqual(NamedStores.bedtime, "bedtime")
        XCTAssertEqual(NamedStores.focus, "focus")
    }

    func testAllListsEveryNameOnceInAFixedOrder() {
        XCTAssertEqual(NamedStores.all, ["limits", "bedtime", "focus"])
        XCTAssertEqual(Set(NamedStores.all).count, NamedStores.all.count)
    }

    func testIsKnown() {
        XCTAssertTrue(NamedStores.isKnown("limits"))
        XCTAssertFalse(NamedStores.isKnown("Limits"))
        XCTAssertFalse(NamedStores.isKnown(""))
        XCTAssertFalse(NamedStores.isKnown("anything-else"))
    }
}
