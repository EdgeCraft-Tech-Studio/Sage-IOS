import XCTest

// These tests compile the Shared/*.swift files directly (no host application).

final class AppGroupTests: XCTestCase {
    private func info(_ value: Any?) -> [String: Any] {
        guard let value = value else { return [:] }
        return [AppGroup.infoPlistKey: value]
    }

    func testValidIdentifierIsAccepted() throws {
        XCTAssertEqual(try AppGroup.identifier(from: info("group.com.example.sage")), "group.com.example.sage")
        XCTAssertEqual(try AppGroup.identifier(from: info("  group.co.sageband-dev.app \n")), "group.co.sageband-dev.app")
    }

    func testMissingKeyEmptyOrNonStringIsMissing() {
        XCTAssertThrowsError(try AppGroup.identifier(from: nil)) { XCTAssertEqual($0 as? AppGroupError, .missingIdentifier) }
        XCTAssertThrowsError(try AppGroup.identifier(from: [:])) { XCTAssertEqual($0 as? AppGroupError, .missingIdentifier) }
        XCTAssertThrowsError(try AppGroup.identifier(from: info(""))) { XCTAssertEqual($0 as? AppGroupError, .missingIdentifier) }
        XCTAssertThrowsError(try AppGroup.identifier(from: info("   "))) { XCTAssertEqual($0 as? AppGroupError, .missingIdentifier) }
        XCTAssertThrowsError(try AppGroup.identifier(from: info(42))) { XCTAssertEqual($0 as? AppGroupError, .missingIdentifier) }
    }

    func testUnresolvedBuildVariableIsDetected() {
        XCTAssertThrowsError(try AppGroup.identifier(from: info("$(SAGE_APP_GROUP_ID)"))) {
            XCTAssertEqual($0 as? AppGroupError, .unresolvedIdentifier)
        }
        XCTAssertThrowsError(try AppGroup.identifier(from: info("group.$(SAGE_BUNDLE_BASE)"))) {
            XCTAssertEqual($0 as? AppGroupError, .unresolvedIdentifier)
        }
    }

    func testInvalidShapesAreRejected() {
        let bad = [
            "com.example.sage", // no "group." prefix
            "group.", // nothing after the prefix
            "group..example", // empty segment
            "group.example.", // trailing dot
            "group.exa mple", // space
            "group.exämple", // non-ASCII
            "group.example_name", // underscore is not allowed
            "Group.example", // wrong case of the prefix
            "group." + String(repeating: "a", count: 123), // 129 characters
        ]
        for value in bad {
            XCTAssertThrowsError(try AppGroup.identifier(from: info(value)), value) {
                XCTAssertEqual($0 as? AppGroupError, .invalidIdentifier, value)
            }
        }
    }

    func testLengthBoundary() throws {
        let longestValid = "group." + String(repeating: "a", count: 122) // exactly 128 characters
        XCTAssertEqual(longestValid.utf8.count, 128)
        XCTAssertEqual(try AppGroup.identifier(from: info(longestValid)), longestValid)
    }

    // MARK: - Container check (regression: an unavailable App Group must never look like a successful save)

    func testUnavailableContainerThrowsInsteadOfReturningDefaults() {
        XCTAssertThrowsError(try AppGroup.defaults(identifier: "group.com.example.sage", containerLookup: { _ in nil })) {
            XCTAssertEqual($0 as? AppGroupError, .containerUnavailable)
        }
    }

    func testAvailableContainerReturnsDefaultsAndAsksForTheRightGroup() throws {
        let url = URL(fileURLWithPath: NSTemporaryDirectory())
        // The lookup answers only for the expected group, so asking for any other group would throw.
        XCTAssertNoThrow(try AppGroup.defaults(identifier: "group.com.example.sage", containerLookup: { id in
            id == "group.com.example.sage" ? url : nil
        }))
    }
}
