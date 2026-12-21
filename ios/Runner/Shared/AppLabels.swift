import Foundation

// SHARED FILE: Foundation only (no FamilyControls, UIKit, SwiftUI or Flutter), so it is unit-tested on macOS.
//
// Rules for the names ("labels") a user gives to the apps they picked.
// Apple never tells SAGE which app a token is; the label is the ONLY name that can ever leave the phone
// (mentor, Family Circle, backend). It is typed by the user, so it is treated as untrusted text.
//
// The rules follow Apple's App Store name rule: an app name is 2 to 30 characters.
// Allowed: letters in any language (English, Amharic, …), digits, spaces and . + & ' - !
// (real app names use them: 1Password, Disney+, Booking.com, Yahoo!, AT&T).
// Blocked: every other symbol ($ % # @ < > { } …), emoji, line breaks and invisible characters.
//
// Length is counted in Unicode code points, exactly like Dart (`runes.length`) and Postgres
// (`char_length`), so the phone, Flutter and the server always agree.
// The SAME rules exist in Dart (lib/core/native/models/app_selection.dart, AppLabelRules) and in the
// Supabase SQL (supabase/step3_app_labels.sql). Change all three together.
enum AppLabelRules {
    static let minLength = 2
    static let maxLength = 30

    /// At most this many picked items may be starred ("the ones I struggle with most").
    static let maxStarred = 3

    /// Apple's ManagedSettings shield accepts at most 50 application tokens. Picking more would make
    /// blocking silently incomplete later, so the setup screen refuses it up front.
    static let maxApps = 50

    /// Upper bound on rows (apps + categories + websites) on the naming screen and in the saved data.
    static let maxItems = 80

    /// Upper bound on "names you used before" that Flutter may send to the naming screen.
    static let maxKnownNames = 80

    /// Quick-fill buttons on the naming screen. The user can always type anything else.
    static let suggestions: [String] = [
        "TikTok", "Instagram", "YouTube", "Snapchat", "X App", "Facebook",
        "Reddit", "Netflix", "WhatsApp", "Telegram", "Discord", "Games",
    ]

    /// The symbols a name may contain besides letters and digits.
    static let allowedSymbols: Set<Unicode.Scalar> = [" ", ".", "+", "&", "'", "-", "!"]

    /// Why a name can't be saved yet. Nil = the name is fine.
    enum Problem: Equatable {
        case empty
        case tooShort
        case duplicate
    }

    // MARK: - Characters

    /// True for letters (any language), combining marks that belong to letters, digits 0-9 of any
    /// script, and the allowed symbols. Emoji, other symbols, punctuation and control characters are false.
    static func isAllowed(_ scalar: Unicode.Scalar) -> Bool {
        if allowedSymbols.contains(scalar) { return true }
        if (0xFE00...0xFE0F).contains(scalar.value) { return false } // emoji variation selectors
        switch scalar.properties.generalCategory {
        case .uppercaseLetter, .lowercaseLetter, .titlecaseLetter, .modifierLetter, .otherLetter,
             .nonspacingMark, .spacingMark, .decimalNumber:
            return true
        default:
            return false
        }
    }

    /// Letters and digits: a name must start with one and contain at least one.
    static func isLetterOrDigit(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.properties.generalCategory {
        case .uppercaseLetter, .lowercaseLetter, .titlecaseLetter, .modifierLetter, .otherLetter, .decimalNumber:
            return true
        default:
            return false
        }
    }

    /// What the iPhone keyboard types "smartly" is turned back into the plain allowed character:
    /// curly apostrophes become ', long dashes become -, other spaces and line breaks become a space.
    static func normalizeTyped(_ scalar: Unicode.Scalar) -> Unicode.Scalar {
        switch scalar.value {
        case 0x2018, 0x2019, 0x201B, 0x02BC, 0x2032: return "'"
        case 0x2010, 0x2011, 0x2012, 0x2013, 0x2014, 0x2212: return "-"
        case 0x0009, 0x000A, 0x000D, 0x00A0, 0x2007, 0x202F, 0x3000: return " "
        default: return scalar
        }
    }

    // MARK: - Cleaning

    /// Applied on EVERY keystroke, so a blocked character never even appears in the text field:
    /// smart characters are normalized, blocked ones dropped, the name can't start with a space or
    /// symbol, double spaces become one, and the text stops at `maxLength`. A trailing space is kept
    /// (the user may be typing a second word).
    static func filterTyping(_ raw: String) -> String {
        var out = String.UnicodeScalarView()
        var count = 0
        var lastWasSpace = false
        for original in raw.unicodeScalars {
            let scalar = normalizeTyped(original)
            guard isAllowed(scalar) else { continue }
            if out.isEmpty && !isLetterOrDigit(scalar) { continue } // starts with a letter or digit
            if scalar == " " {
                if lastWasSpace { continue }
                lastWasSpace = true
            } else {
                lastWasSpace = false
            }
            guard count < maxLength else { break }
            out.append(scalar)
            count += 1
        }
        return String(out)
    }

    /// The final, stored form: `filterTyping` without trailing spaces. An empty result means "no name".
    static func clean(_ raw: String) -> String {
        var text = filterTyping(raw)
        while text.hasSuffix(" ") { text.removeLast() }
        return text
    }

    /// Code-point length (the same number Dart and Postgres see).
    static func length(_ text: String) -> Int {
        text.unicodeScalars.count
    }

    /// True when `label` is a complete, storable name.
    static func isValid(_ label: String) -> Bool {
        let n = length(label)
        return n >= minLength && n <= maxLength && label == clean(label)
            && label.unicodeScalars.contains(where: isLetterOrDigit)
    }

    /// The problem with a single name (duplicates are checked by `problems`).
    static func problem(_ label: String) -> Problem? {
        let cleaned = clean(label)
        if cleaned.isEmpty { return .empty }
        if !isValid(cleaned) { return .tooShort }
        return nil
    }

    /// Two names that differ only in capitals or accents count as the same name ("Tiktok" = "TikTok").
    static func key(_ label: String) -> String {
        clean(label).folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil)
    }

    /// The problem of each name in a list, in order. A later copy of an earlier name is `.duplicate`.
    static func problems(_ labels: [String]) -> [Problem?] {
        var seen = Set<String>()
        return labels.map { label in
            if let problem = problem(label) { return problem }
            return seen.insert(key(label)).inserted ? nil : .duplicate
        }
    }

    /// Cleans names that come from outside (Flutter / the server): invalid ones are dropped, duplicates
    /// removed, order kept, at most `maxKnownNames`.
    static func cleanList(_ raw: [String]) -> [String] {
        var seen = Set<String>()
        var out: [String] = []
        for value in raw {
            let label = clean(value)
            guard isValid(label), seen.insert(key(label)).inserted else { continue }
            out.append(label)
            if out.count == maxKnownNames { break }
        }
        return out
    }

    /// True when `starredCount` is allowed.
    static func isValidStarCount(_ starredCount: Int) -> Bool {
        starredCount >= 0 && starredCount <= maxStarred
    }
}
