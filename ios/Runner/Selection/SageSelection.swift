import FamilyControls
import Foundation
import ManagedSettings

/// The apps the user picked, together with the name ("label") and star they gave each one.
///
/// Tokens and labels are saved TOGETHER in one blob, so a label can never end up on the wrong app.
/// The blob lives in the App Group (SelectionStore, key selection.v1, written by Runner only) and is
/// later read by the extensions (limit engine, shield). It is never uploaded, logged or sent to Dart:
/// Dart only ever receives `summary()`, which contains labels and counts, never tokens.
///
/// Compiled into Runner now; the extensions that need it (Step 4 and 5) will compile this file too.
struct SageSelection: Codable {
    static let currentSchema = 1

    enum Kind: String, Codable {
        case app, category, site
    }

    /// One row of the naming screen. Exactly one token is set, matching `kind`.
    struct Item: Codable, Equatable {
        var kind: Kind
        var app: ApplicationToken?
        var category: ActivityCategoryToken?
        var site: WebDomainToken?
        var label: String
        var starred: Bool
    }

    var schema: Int
    var selection: FamilyActivitySelection
    /// Display order. One item per token in `selection`.
    var items: [Item]

    var appCount: Int { selection.applicationTokens.count }
    var categoryCount: Int { selection.categoryTokens.count }
    var siteCount: Int { selection.webDomainTokens.count }
    var isEmpty: Bool { appCount == 0 && categoryCount == 0 && siteCount == 0 }
    var starredCount: Int { items.filter(\.starred).count }

    // MARK: - Building

    /// Builds the items for `selection`. Rows that were already there keep their label, star and order;
    /// new rows are added after them (apps, then categories, then websites). Removed tokens disappear.
    static func make(from selection: FamilyActivitySelection, keeping previous: SageSelection?) -> SageSelection {
        var items: [Item] = []
        var seenApps = Set<ApplicationToken>()
        var seenCategories = Set<ActivityCategoryToken>()
        var seenSites = Set<WebDomainToken>()

        for old in previous?.items ?? [] {
            switch old.kind {
            case .app:
                if let token = old.app, selection.applicationTokens.contains(token), seenApps.insert(token).inserted {
                    items.append(old)
                }
            case .category:
                if let token = old.category, selection.categoryTokens.contains(token),
                   seenCategories.insert(token).inserted {
                    items.append(old)
                }
            case .site:
                if let token = old.site, selection.webDomainTokens.contains(token), seenSites.insert(token).inserted {
                    items.append(old)
                }
            }
        }
        for token in selection.applicationTokens where !seenApps.contains(token) {
            items.append(Item(kind: .app, app: token, category: nil, site: nil, label: "", starred: false))
        }
        for token in selection.categoryTokens where !seenCategories.contains(token) {
            items.append(Item(kind: .category, app: nil, category: token, site: nil, label: "", starred: false))
        }
        for token in selection.webDomainTokens where !seenSites.contains(token) {
            items.append(Item(kind: .site, app: nil, category: nil, site: token, label: "", starred: false))
        }

        var result = SageSelection(schema: currentSchema, selection: selection, items: items)
        result.normalize()
        return result
    }

    /// Cleans every label (a name that isn't valid becomes "no name") and keeps at most
    /// `AppLabelRules.maxStarred` stars (the first ones win).
    mutating func normalize() {
        var stars = 0
        for index in items.indices {
            let cleaned = AppLabelRules.clean(items[index].label)
            items[index].label = AppLabelRules.isValid(cleaned) ? cleaned : ""
            if items[index].starred {
                if stars < AppLabelRules.maxStarred {
                    stars += 1
                } else {
                    items[index].starred = false
                }
            }
        }
    }

    /// True when every row has a valid name and no two names are the same. The naming screen only
    /// saves complete selections; an incomplete one (old demo data) makes Flutter ask for the names.
    var isComplete: Bool {
        AppLabelRules.problems(items.map(\.label)).allSatisfy { $0 == nil }
    }

    /// True when the data is consistent and within every limit (a name may still be missing).
    /// Only valid selections are saved or loaded.
    var isValid: Bool {
        guard schema == SageSelection.currentSchema, !isEmpty,
              appCount <= AppLabelRules.maxApps,
              items.count <= AppLabelRules.maxItems,
              items.count == appCount + categoryCount + siteCount,
              AppLabelRules.isValidStarCount(starredCount) else { return false }
        for item in items {
            guard item.label.isEmpty || AppLabelRules.isValid(item.label) else { return false }
            switch item.kind {
            case .app:
                guard let token = item.app, item.category == nil, item.site == nil,
                      selection.applicationTokens.contains(token) else { return false }
            case .category:
                guard let token = item.category, item.app == nil, item.site == nil,
                      selection.categoryTokens.contains(token) else { return false }
            case .site:
                guard let token = item.site, item.app == nil, item.category == nil,
                      selection.webDomainTokens.contains(token) else { return false }
            }
        }
        return true
    }

    // MARK: - What Dart may see

    /// Labels, stars and counts only. Never tokens.
    func summary() -> [String: Any] {
        [
            "schema": schema,
            "apps": appCount,
            "categories": categoryCount,
            "sites": siteCount,
            "complete": isComplete,
            "items": items.map { item -> [String: Any] in
                ["kind": item.kind.rawValue, "label": item.label, "starred": item.starred]
            },
        ]
    }
}

/// Reads and writes the selection blob through SelectionStore (App Group, key selection.v1).
enum SageSelectionStore {
    /// The saved selection, or nil when nothing usable is saved.
    /// Older data written by the buzz demo (a plain FamilyActivitySelection) is upgraded on the fly.
    /// Damaged or invalid data reads as nil, never as a crash; the user is simply asked to pick again.
    /// Throws only AppGroupError (App Group missing), so callers can tell "not set up" from "nothing saved".
    static func load() throws -> SageSelection? {
        let store = try SelectionStore.appGroup()
        guard let data = store.loadBlob() else { return nil }
        let decoder = JSONDecoder()
        if let saved = try? decoder.decode(SageSelection.self, from: data) {
            return saved.isValid ? saved : nil
        }
        if let legacy = try? decoder.decode(FamilyActivitySelection.self, from: data) {
            let upgraded = SageSelection.make(from: legacy, keeping: nil)
            return upgraded.isValid ? upgraded : nil
        }
        return nil
    }

    /// Saves a valid selection. Invalid data is refused (SharedStorageError.invalidInput).
    static func save(_ selection: SageSelection) throws {
        var value = selection
        value.normalize()
        guard value.isValid else { throw SharedStorageError.invalidInput }
        let data: Data
        do {
            data = try JSONEncoder().encode(value)
        } catch {
            throw SharedStorageError.encodingFailed
        }
        try SelectionStore.appGroup().saveBlob(data)
    }

    static func clear() throws {
        try SelectionStore.appGroup().clear()
    }
}
