import XCTest

final class ShieldCopyTests: XCTestCase {
    func testEveryReasonHasCompleteCopyWithinTheLengthLimits() {
        for reason in ShieldReason.allCases {
            let text = ShieldCopy.text(for: reason)
            XCTAssertFalse(text.title.isEmpty, "\(reason)")
            XCTAssertFalse(text.subtitle.isEmpty, "\(reason)")
            XCTAssertFalse(text.primaryButton.isEmpty, "\(reason)")
            XCTAssertFalse(text.secondaryButton.isEmpty, "\(reason)")
            XCTAssertLessThanOrEqual(text.title.count, ShieldCopy.maxTitleLength, "\(reason)")
            XCTAssertLessThanOrEqual(text.subtitle.count, ShieldCopy.maxSubtitleLength, "\(reason)")
            XCTAssertLessThanOrEqual(text.primaryButton.count, ShieldCopy.maxButtonLength, "\(reason)")
            XCTAssertLessThanOrEqual(text.secondaryButton.count, ShieldCopy.maxButtonLength, "\(reason)")
        }
    }

    func testCopyContainsNoPlaceholdersNumbersOrUserData() {
        for reason in ShieldReason.allCases {
            let text = ShieldCopy.text(for: reason)
            for part in [text.title, text.subtitle, text.primaryButton, text.secondaryButton] {
                XCTAssertNil(part.rangeOfCharacter(from: .decimalDigits), part)
                XCTAssertFalse(part.contains("%"), part)
                XCTAssertFalse(part.contains("{"), part)
                XCTAssertFalse(part.contains("@"), part)
                XCTAssertFalse(part.contains("!"), "calm tone: no exclamation marks: \(part)")
            }
        }
    }

    func testTitlesDifferBetweenReasons() {
        let titles = ShieldReason.allCases.map { ShieldCopy.text(for: $0).title }
        XCTAssertEqual(Set(titles).count, titles.count)
    }

    func testReasonRawValuesAndSafeParsing() {
        XCTAssertEqual(ShieldReason.allCases.map { $0.rawValue }, ["limit", "bedtime", "focus"])
        XCTAssertEqual(ShieldReason(storedValue: "limit"), .limit)
        XCTAssertEqual(ShieldReason(storedValue: "bedtime"), .bedtime)
        XCTAssertEqual(ShieldReason(storedValue: "focus"), .focus)
        XCTAssertNil(ShieldReason(storedValue: nil))
        XCTAssertNil(ShieldReason(storedValue: ""))
        XCTAssertNil(ShieldReason(storedValue: "Limit"))
        XCTAssertNil(ShieldReason(storedValue: "something-new"))
    }

    func testEachReasonMapsToAKnownStore() {
        for reason in ShieldReason.allCases {
            XCTAssertTrue(NamedStores.isKnown(reason.storeName), "\(reason)")
        }
        XCTAssertEqual(Set(ShieldReason.allCases.map { $0.storeName }).count, ShieldReason.allCases.count)
    }
}
