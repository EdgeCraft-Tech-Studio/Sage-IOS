import XCTest

/// The same cases are tested in Dart (test/native/app_selection_test.dart, "AppLabelRules") so the
/// phone and Flutter can never disagree about what a valid name is.
final class AppLabelsTests: XCTestCase {
    func testLimitsMatchTheAppStoreRule() {
        XCTAssertEqual(AppLabelRules.minLength, 2)
        XCTAssertEqual(AppLabelRules.maxLength, 30)
        XCTAssertEqual(AppLabelRules.maxStarred, 3)
        XCTAssertEqual(AppLabelRules.maxApps, 50)
        XCTAssertEqual(AppLabelRules.maxItems, 80)
    }

    func testRealAppNamesAreValid() {
        for name in ["TikTok", "1Password", "Disney+", "Booking.com", "Yahoo!", "AT&T", "Coca-Cola",
                     "McDonald's", "9GAG", "ቴሌብር", "Café", "WeChat", "X App", "Clash of Clans"] {
            XCTAssertTrue(AppLabelRules.isValid(name), name)
        }
    }

    func testBlockedCharactersNeverAppearWhileTyping() {
        XCTAssertEqual(AppLabelRules.filterTyping("Tik$Tok"), "TikTok")
        XCTAssertEqual(AppLabelRules.filterTyping("a%b#c@d<e>f{g}h"), "abcdefgh")
        XCTAssertEqual(AppLabelRules.filterTyping("Insta😀gram"), "Instagram")
        XCTAssertEqual(AppLabelRules.filterTyping("1\u{FE0F}\u{20E3}"), "1")
        XCTAssertEqual(AppLabelRules.filterTyping("Line\nBreak"), "Line Break")
        XCTAssertEqual(AppLabelRules.filterTyping("Bad\u{202E}Name"), "BadName")
    }

    func testSmartKeyboardCharactersAreNormalized() {
        XCTAssertEqual(AppLabelRules.clean("McDonald\u{2019}s"), "McDonald's")
        XCTAssertEqual(AppLabelRules.clean("Coca\u{2014}Cola"), "Coca-Cola")
        XCTAssertEqual(AppLabelRules.clean("Two\u{00A0}Words"), "Two Words")
    }

    func testStartSpacesAndLength() {
        XCTAssertEqual(AppLabelRules.filterTyping("  !!Hello"), "Hello")
        XCTAssertEqual(AppLabelRules.filterTyping("a   b"), "a b")
        XCTAssertEqual(AppLabelRules.filterTyping("Tik "), "Tik ", "a trailing space is kept while typing")
        XCTAssertEqual(AppLabelRules.clean("Tik "), "Tik")
        let long = String(repeating: "a", count: 45)
        XCTAssertEqual(AppLabelRules.length(AppLabelRules.filterTyping(long)), 30)
        XCTAssertFalse(AppLabelRules.isValid(String(repeating: "a", count: 31)))
    }

    func testInvalidNames() {
        for name in ["", "a", " ab", "ab ", "a  b", "$$", "--", "😀😀", "a\u{0007}b"] {
            XCTAssertFalse(AppLabelRules.isValid(name), name)
        }
    }

    func testProblems() {
        XCTAssertEqual(AppLabelRules.problem(""), .empty)
        XCTAssertEqual(AppLabelRules.problem("$"), .empty)
        XCTAssertEqual(AppLabelRules.problem("a"), .tooShort)
        XCTAssertNil(AppLabelRules.problem("TikTok"))
        XCTAssertEqual(AppLabelRules.problems(["TikTok", "tiktok", "Café", "Cafe", ""]),
                       [nil, .duplicate, nil, .duplicate, .empty])
    }

    func testCleanListDropsInvalidAndDuplicates() {
        XCTAssertEqual(AppLabelRules.cleanList(["TikTok", "tiktok", "a", "$", "Disney+", " YouTube "]),
                       ["TikTok", "Disney+", "YouTube"])
        let many = (0..<200).map { "App \($0)" }
        XCTAssertEqual(AppLabelRules.cleanList(many).count, AppLabelRules.maxKnownNames)
    }

    func testSuggestionsAreValidAndDistinct() {
        XCTAssertEqual(AppLabelRules.cleanList(AppLabelRules.suggestions), AppLabelRules.suggestions)
    }

    func testStarLimits() {
        XCTAssertTrue(AppLabelRules.isValidStarCount(0))
        XCTAssertTrue(AppLabelRules.isValidStarCount(3))
        XCTAssertFalse(AppLabelRules.isValidStarCount(4))
        XCTAssertFalse(AppLabelRules.isValidStarCount(-1))
    }
}
