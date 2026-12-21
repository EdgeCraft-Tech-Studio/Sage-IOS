import FamilyControls
import ManagedSettings
import SwiftUI
import UIKit

// The native "choose your apps" sheet: page 1 = Apple's app picker, page 2 = name + star each pick.
// It must be SwiftUI: only Apple's own views can show which app a token is (icon and name).
// Colors come from the Flutter theme (NativeTheme), so the sheet looks like the rest of SAGE.

// MARK: - Theme

/// The SAGE theme colors sent by Flutter (ARGB integers). Validated by `parse`; unknown keys are ignored.
struct NativeTheme {
    let bg: Color
    let card: Color
    let line: Color
    let text: Color
    let sub: Color
    let gold: Color
    let ink: Color
    let dark: Bool

    /// Used when Flutter sends no valid theme (same values as the "Sage" theme in sage_theme.dart).
    static let fallback = NativeTheme(
        bg: argb(0xFF1E201B), card: argb(0xFF26281F), line: argb(0xFF34372B),
        text: argb(0xFFF5F2EA), sub: argb(0xFFA29E90), gold: argb(0xFFC7A24E),
        ink: argb(0xFF1E201B), dark: true)

    static func parse(_ raw: Any?) -> NativeTheme? {
        guard let map = raw as? [String: Any], map.count <= 16 else { return nil }
        func color(_ key: String) -> Color? {
            guard let value = BridgeValidation.int64(map[key]), value >= 0, value <= 0xFFFF_FFFF else { return nil }
            return argb(UInt32(value))
        }
        guard let bg = color("bg"), let card = color("card"), let line = color("line"),
              let text = color("text"), let sub = color("sub"), let gold = color("gold"),
              let ink = color("ink"), let dark = map["dark"] as? Bool else { return nil }
        return NativeTheme(bg: bg, card: card, line: line, text: text, sub: sub, gold: gold, ink: ink, dark: dark)
    }

    static func argb(_ value: UInt32) -> Color {
        Color(.sRGB,
              red: Double((value >> 16) & 0xFF) / 255,
              green: Double((value >> 8) & 0xFF) / 255,
              blue: Double(value & 0xFF) / 255,
              opacity: Double((value >> 24) & 0xFF) / 255)
    }
}

/// Where the sheet was opened from. Only the wording changes.
/// `repick`: Screen Time access was off, Apple voided the saved apps, the user picks them again.
enum AppSetupMode: String {
    case onboarding
    case settings
    case repick
}

// MARK: - Model

@MainActor
final class AppSetupModel: ObservableObject {
    enum Page { case pick, name }

    struct Row: Identifiable {
        let id: Int
        var item: SageSelection.Item
    }

    @Published var page: Page = .pick
    @Published var selection: FamilyActivitySelection
    @Published var rows: [Row] = []
    @Published var notice: String?
    @Published var saving = false

    /// The last named version, so going back to the picker and forward again never loses typed names.
    private var named: SageSelection?
    private var noticeTask: Task<Void, Never>?

    /// Names the user used before (this phone's old rows, plus the names saved on the server).
    /// Shown as one-tap chips: after an iOS token change, a new phone or a re-pick, the user taps
    /// "TikTok" instead of typing it again. SAGE never guesses which row it belongs to.
    let knownNames: [String]

    /// `fresh`: start with an empty picker (used after Screen Time access was off: the old tokens are void).
    init(previous: SageSelection?, knownNames: [String], fresh: Bool) {
        let previousNames = previous?.items.map(\.label) ?? []
        self.knownNames = AppLabelRules.cleanList(previousNames + knownNames)
        if fresh {
            selection = FamilyActivitySelection()
            named = nil
        } else {
            selection = previous?.selection ?? FamilyActivitySelection()
            named = previous
        }
    }

    var appCount: Int { selection.applicationTokens.count }
    var categoryCount: Int { selection.categoryTokens.count }
    var siteCount: Int { selection.webDomainTokens.count }
    var total: Int { appCount + categoryCount + siteCount }
    var tooManyApps: Bool { appCount > AppLabelRules.maxApps }
    var canContinue: Bool { total > 0 && !tooManyApps && total <= AppLabelRules.maxItems }
    var starCount: Int { rows.filter { $0.item.starred }.count }

    /// The problem of each row (empty, too short, same name twice), keyed by row id.
    var problems: [Int: AppLabelRules.Problem] {
        let list = AppLabelRules.problems(rows.map(\.item.label))
        var out: [Int: AppLabelRules.Problem] = [:]
        for (row, problem) in zip(rows, list) {
            if let problem { out[row.id] = problem }
        }
        return out
    }

    var namedCount: Int { rows.count - problems.count }
    var isComplete: Bool { !rows.isEmpty && problems.isEmpty }

    /// The first row (in screen order) that still needs attention.
    var firstProblemId: Int? {
        let current = problems
        return rows.first { current[$0.id] != nil }?.id
    }

    /// Quick-fill chips for one row: names used before first, then common app names.
    /// Names already given to OTHER rows are left out, so a chip never creates a duplicate.
    func chips(for id: Int) -> (known: [String], suggestions: [String]) {
        let usedElsewhere = Set(rows.filter { $0.id != id }.map { AppLabelRules.key($0.item.label) })
        let known = knownNames.filter { !usedElsewhere.contains(AppLabelRules.key($0)) }
        let knownKeys = Set(known.map(AppLabelRules.key))
        let suggestions = AppLabelRules.suggestions.filter {
            let key = AppLabelRules.key($0)
            return !usedElsewhere.contains(key) && !knownKeys.contains(key)
        }
        return (known, suggestions)
    }

    func goToNames() {
        guard canContinue else { return }
        let built = SageSelection.make(from: selection, keeping: named)
        rows = built.items.enumerated().map { Row(id: $0.offset, item: $0.element) }
        page = .name
    }

    func backToPicker() {
        named = currentSelection()
        page = .pick
    }

    /// Stores the typed text, already filtered (blocked characters never get in; max 30).
    func setLabel(_ id: Int, _ text: String) {
        guard let index = rows.firstIndex(where: { $0.id == id }) else { return }
        let filtered = AppLabelRules.filterTyping(text)
        if rows[index].item.label != filtered { rows[index].item.label = filtered }
    }

    /// Returns false when the star limit is reached (the caller gives feedback).
    @discardableResult
    func toggleStar(_ id: Int) -> Bool {
        guard let index = rows.firstIndex(where: { $0.id == id }) else { return false }
        if rows[index].item.starred {
            rows[index].item.starred = false
            return true
        }
        guard starCount < AppLabelRules.maxStarred else { return false }
        rows[index].item.starred = true
        return true
    }

    /// The next row that still needs a name after `id` (wrapping to the top), if any.
    func nextUnnamed(after id: Int) -> Int? {
        guard let index = rows.firstIndex(where: { $0.id == id }) else { return nil }
        let current = problems
        let ordered = rows[(index + 1)...] + rows[..<index]
        return ordered.first { current[$0.id] != nil }?.id
    }

    func currentSelection() -> SageSelection {
        var value = SageSelection(schema: SageSelection.currentSchema, selection: selection, items: rows.map(\.item))
        value.normalize()
        return value
    }

    func show(_ message: String) {
        noticeTask?.cancel()
        withAnimation(.easeOut(duration: 0.2)) { notice = message }
        noticeTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 2_400_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(.easeIn(duration: 0.25)) { self?.notice = nil }
        }
    }
}

// MARK: - Haptics

private enum Haptic {
    static func tap() { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
    static func select() { UISelectionFeedbackGenerator().selectionChanged() }
    static func success() { UINotificationFeedbackGenerator().notificationOccurred(.success) }
    static func warning() { UINotificationFeedbackGenerator().notificationOccurred(.warning) }
}

// MARK: - Root view

struct AppSetupView: View {
    @ObservedObject var model: AppSetupModel
    let theme: NativeTheme
    let mode: AppSetupMode
    let onCancel: () -> Void
    /// Returns true when saved (the sheet closes), false to stay open and show an error.
    let onDone: (SageSelection) -> Bool

    var body: some View {
        ZStack(alignment: .bottom) {
            theme.bg.ignoresSafeArea()
            VStack(spacing: 0) {
                topBar
                ZStack {
                    if model.page == .pick {
                        PickPage(model: model, theme: theme, mode: mode)
                            .transition(.asymmetric(
                                insertion: .move(edge: .leading).combined(with: .opacity),
                                removal: .move(edge: .leading).combined(with: .opacity)))
                    } else {
                        NamePage(model: model, theme: theme, mode: mode, onDone: save)
                            .transition(.asymmetric(
                                insertion: .move(edge: .trailing).combined(with: .opacity),
                                removal: .move(edge: .trailing).combined(with: .opacity)))
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            if let notice = model.notice {
                NoticePill(text: notice, theme: theme)
                    .padding(.bottom, 118)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .allowsHitTesting(false)
            }
        }
        .preferredColorScheme(theme.dark ? .dark : .light)
        .tint(theme.gold)
    }

    private var topBar: some View {
        HStack {
            Button {
                Haptic.tap()
                if model.page == .name {
                    withAnimation(.spring(response: 0.42, dampingFraction: 0.9)) { model.backToPicker() }
                } else {
                    onCancel()
                }
            } label: {
                Text(model.page == .name ? "‹  Back" : "Cancel")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(theme.sub)
                    .padding(.vertical, 8)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(model.saving)
            Spacer()
            StepDots(active: model.page == .pick ? 0 : 1, theme: theme)
            Spacer()
            // Balances the leading button so the dots stay centered.
            Text(model.page == .name ? "‹  Back" : "Cancel")
                .font(.system(size: 15, weight: .medium))
                .hidden()
        }
        .padding(.horizontal, 22)
        .padding(.top, 14)
        .padding(.bottom, 6)
    }

    private func save() {
        guard !model.saving, model.isComplete else { return }
        model.saving = true
        let value = model.currentSelection()
        if onDone(value) {
            Haptic.success()
        } else {
            model.saving = false
            Haptic.warning()
            model.show("Couldn't save. Please try again.")
        }
    }
}

// MARK: - Page 1: pick

private struct PickPage: View {
    @ObservedObject var model: AppSetupModel
    let theme: NativeTheme
    let mode: AppSetupMode

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Header(
                kicker: "STEP 1 OF 2",
                title: title,
                sub: sub,
                theme: theme)

            FamilyActivityPicker(selection: $model.selection)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(theme.card)
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .stroke(theme.line, lineWidth: 1))
                .padding(.horizontal, 18)
                .padding(.top, 16)

            VStack(spacing: 10) {
                Text(countText)
                    .font(.system(size: 13, weight: model.tooManyApps ? .semibold : .regular))
                    .foregroundColor(model.tooManyApps ? theme.gold : theme.sub)
                    .multilineTextAlignment(.center)
                    .animation(.easeOut(duration: 0.2), value: model.total)
                GoldButton(title: "Continue", theme: theme, enabled: model.canContinue) {
                    Haptic.tap()
                    withAnimation(.spring(response: 0.42, dampingFraction: 0.9)) { model.goToNames() }
                }
            }
            .padding(.horizontal, 26)
            .padding(.top, 14)
            .padding(.bottom, 18)
        }
    }

    private var title: String {
        switch mode {
        case .onboarding: return "Which apps pull\nyou in?"
        case .settings: return "Your counted apps"
        case .repick: return "Pick your apps\nagain"
        }
    }

    private var sub: String {
        switch mode {
        case .repick:
            return "Screen Time was turned off, so Apple cleared your list. Pick them again. Your old names are ready to tap."
        case .onboarding, .settings:
            return "Pick the ones that count toward your daily limit. Apps you don't pick never count."
        }
    }

    private var countText: String {
        if model.tooManyApps {
            return "Apple allows up to \(AppLabelRules.maxApps) apps. Pick a category for more."
        }
        if model.total == 0 { return "Nothing picked yet" }
        var parts: [String] = []
        if model.appCount > 0 { parts.append(model.appCount == 1 ? "1 app" : "\(model.appCount) apps") }
        if model.categoryCount > 0 {
            parts.append(model.categoryCount == 1 ? "1 category" : "\(model.categoryCount) categories")
        }
        if model.siteCount > 0 { parts.append(model.siteCount == 1 ? "1 website" : "\(model.siteCount) websites") }
        return parts.joined(separator: " · ")
    }
}

// MARK: - Page 2: name and star

private struct NamePage: View {
    @ObservedObject var model: AppSetupModel
    let theme: NativeTheme
    let mode: AppSetupMode
    let onDone: () -> Void
    @FocusState private var focused: Int?

    var body: some View {
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        Header(
                            kicker: "STEP 2 OF 2",
                            title: "Name each one,\nstar your toughest",
                            sub: "Apple keeps the real app private, so you give it a name. Names are only shared if you choose to.",
                            theme: theme)
                        LazyVStack(spacing: 12) {
                            ForEach(model.rows) { row in
                                NameRow(
                                    row: row,
                                    theme: theme,
                                    focused: $focused,
                                    problem: showProblems ? problems[row.id] : nil,
                                    chips: focused == row.id ? model.chips(for: row.id) : (known: [], suggestions: []),
                                    onChange: { model.setLabel(row.id, $0) },
                                    onStar: { star(row.id) },
                                    onSuggestion: { suggestion in pick(suggestion, for: row.id) },
                                    onSubmit: { focused = model.nextUnnamed(after: row.id) })
                                    .id(row.id)
                            }
                        }
                        .padding(.horizontal, 18)
                        .padding(.top, 18)
                        .padding(.bottom, 24)
                    }
                }
                .scrollDismissesKeyboard(.interactively)
                .onChange(of: focused) { _, id in
                    guard let id else { return }
                    withAnimation(.easeOut(duration: 0.25)) { proxy.scrollTo(id, anchor: .center) }
                }
            }

            VStack(spacing: 10) {
                Text(progressText)
                    .font(.system(size: 13))
                    .foregroundColor(theme.sub)
                    .animation(.easeOut(duration: 0.2), value: model.namedCount)
                GoldButton(
                    title: model.saving ? "Saving…" : (mode == .settings ? "Save changes" : "Save my apps"),
                    theme: theme,
                    enabled: !model.saving
                ) {
                    trySave()
                }
            }
            .padding(.horizontal, 26)
            .padding(.top, 12)
            .padding(.bottom, 18)
            .background(theme.bg)
        }
    }

    /// Errors are shown only after the first Save attempt, so the screen doesn't start out red.
    @State private var showProblems = false

    private var problems: [Int: AppLabelRules.Problem] { model.problems }

    private var progressText: String {
        "\(model.namedCount) of \(model.rows.count) named · \(model.starCount)/\(AppLabelRules.maxStarred) starred"
    }

    /// Every app needs its own valid name. Otherwise jump to the first one that needs attention.
    private func trySave() {
        guard let first = model.firstProblemId else {
            focused = nil
            onDone()
            return
        }
        showProblems = true
        Haptic.warning()
        let left = problems.count
        model.show(left == 1 ? "One app still needs a name." : "\(left) apps still need a name.")
        focused = first
    }

    private func star(_ id: Int) {
        if model.toggleStar(id) {
            Haptic.select()
        } else {
            Haptic.warning()
            model.show("You can star up to \(AppLabelRules.maxStarred). Unstar one first.")
        }
    }

    private func pick(_ suggestion: String, for id: Int) {
        Haptic.tap()
        model.setLabel(id, suggestion)
        focused = model.nextUnnamed(after: id)
    }
}

private struct NameRow: View {
    let row: AppSetupModel.Row
    let theme: NativeTheme
    var focused: FocusState<Int?>.Binding
    let problem: AppLabelRules.Problem?
    let chips: (known: [String], suggestions: [String])
    let onChange: (String) -> Void
    let onStar: () -> Void
    let onSuggestion: (String) -> Void
    let onSubmit: () -> Void

    /// The text field's own copy. Every change is filtered right away, so a blocked character ($, emoji…)
    /// or a 31st character never shows, not even for a moment.
    @State private var text: String
    @State private var starBounce = false

    init(row: AppSetupModel.Row, theme: NativeTheme, focused: FocusState<Int?>.Binding,
         problem: AppLabelRules.Problem?, chips: (known: [String], suggestions: [String]),
         onChange: @escaping (String) -> Void, onStar: @escaping () -> Void,
         onSuggestion: @escaping (String) -> Void, onSubmit: @escaping () -> Void) {
        self.row = row
        self.theme = theme
        self.focused = focused
        self.problem = problem
        self.chips = chips
        self.onChange = onChange
        self.onStar = onStar
        self.onSuggestion = onSuggestion
        self.onSubmit = onSubmit
        _text = State(initialValue: row.item.label)
    }

    var body: some View {
        let isFocused = focused.wrappedValue == row.id
        let isNamed = AppLabelRules.isValid(AppLabelRules.clean(text))
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                TokenLabel(item: row.item)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(theme.text)
                    .lineLimit(1)
                Spacer(minLength: 8)
                Button {
                    onStar()
                    starBounce.toggle()
                } label: {
                    Image(systemName: row.item.starred ? "star.fill" : "star")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundColor(row.item.starred ? theme.gold : theme.sub)
                        .symbolEffect(.bounce, value: starBounce)
                        .frame(width: 40, height: 40)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(row.item.starred ? "Unstar" : "Star as one of your toughest")
            }

            HStack(spacing: 8) {
                TextField("", text: $text, prompt: Text(placeholder).foregroundColor(theme.sub.opacity(0.8)))
                    .font(.system(size: 16, weight: .medium))
                    .foregroundColor(theme.text)
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()
                    .keyboardType(.default)
                    .submitLabel(.next)
                    .focused(focused, equals: row.id)
                    .onSubmit(onSubmit)
                    .onChange(of: text) { _, newValue in
                        let filtered = AppLabelRules.filterTyping(newValue)
                        if filtered != newValue {
                            text = filtered
                            return // onChange runs again with the filtered text
                        }
                        onChange(filtered)
                    }
                    .onChange(of: row.item.label) { _, stored in
                        // A chip was tapped: show the stored name.
                        if stored != AppLabelRules.filterTyping(text) { text = stored }
                    }
                if isNamed && problem == nil {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 17))
                        .foregroundColor(theme.gold)
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .padding(.horizontal, 14)
            .frame(height: 46)
            .background(theme.bg)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(borderColor(isFocused: isFocused), lineWidth: isFocused || problem != nil ? 1.5 : 1))

            if let problem {
                Text(message(for: problem))
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(theme.gold)
                    .transition(.opacity)
            }

            if isFocused && !(chips.known.isEmpty && chips.suggestions.isEmpty) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(chips.known, id: \.self) { name in
                            chip(name, used: true)
                        }
                        ForEach(chips.suggestions, id: \.self) { name in
                            chip(name, used: false)
                        }
                    }
                    .padding(.horizontal, 1)
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(16)
        .background(theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(row.item.starred ? theme.gold.opacity(0.7) : theme.line, lineWidth: 1))
        .animation(.spring(response: 0.35, dampingFraction: 0.85), value: isFocused)
        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: row.item.starred)
        .animation(.easeOut(duration: 0.2), value: problem)
        .animation(.easeOut(duration: 0.2), value: isNamed)
    }

    /// One quick-fill chip. Names used before get a small clock icon so the user recognises them.
    private func chip(_ name: String, used: Bool) -> some View {
        let on = AppLabelRules.key(text) == AppLabelRules.key(name)
        return Button { onSuggestion(name) } label: {
            HStack(spacing: 5) {
                if used {
                    Image(systemName: "clock.arrow.circlepath")
                        .font(.system(size: 11, weight: .bold))
                }
                Text(name)
                    .font(.system(size: 13.5, weight: on ? .bold : .medium))
            }
            .foregroundColor(on ? theme.ink : (used ? theme.gold : theme.text))
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(Capsule().fill(on ? theme.gold : Color.clear))
            .overlay(Capsule().stroke(on || used ? theme.gold : theme.line, lineWidth: 1.5))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(used ? "Used before: \(name)" : name)
    }

    private func borderColor(isFocused: Bool) -> Color {
        if problem != nil { return theme.gold }
        return isFocused ? theme.gold : theme.line
    }

    private func message(for problem: AppLabelRules.Problem) -> String {
        switch problem {
        case .empty: return "Give it a name"
        case .tooShort: return "At least \(AppLabelRules.minLength) letters"
        case .duplicate: return "You already used this name"
        }
    }

    private var placeholder: String {
        switch row.item.kind {
        case .app: return "Name it, e.g. TikTok"
        case .category: return "Name it, e.g. Social"
        case .site: return "Name it, e.g. YouTube web"
        }
    }
}

/// Apple's own view of a token: the real icon and name, rendered by iOS. SAGE can show it but never read it.
private struct TokenLabel: View {
    let item: SageSelection.Item

    var body: some View {
        switch item.kind {
        case .app:
            if let token = item.app { Label(token) } else { fallback("app.fill") }
        case .category:
            if let token = item.category { Label(token) } else { fallback("square.grid.2x2.fill") }
        case .site:
            if let token = item.site { Label(token) } else { fallback("globe") }
        }
    }

    private func fallback(_ symbol: String) -> some View {
        Label("Unknown", systemImage: symbol)
    }
}

// MARK: - Small pieces

private struct Header: View {
    let kicker: String
    let title: String
    let sub: String
    let theme: NativeTheme

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "leaf.fill")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(theme.gold)
                Text(kicker)
                    .font(.system(size: 11, weight: .bold))
                    .tracking(3)
                    .foregroundColor(theme.gold)
            }
            .padding(.bottom, 12)
            Text(title)
                .font(.system(size: 28, weight: .bold))
                .foregroundColor(theme.text)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
            Text(sub)
                .font(.system(size: 15))
                .foregroundColor(theme.sub)
                .lineSpacing(5)
                .padding(.top, 10)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 26)
        .padding(.top, 10)
    }
}

private struct StepDots: View {
    let active: Int
    let theme: NativeTheme

    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<2, id: \.self) { index in
                Capsule()
                    .fill(index == active ? theme.gold : theme.line)
                    .frame(width: index == active ? 22 : 8, height: 8)
            }
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: active)
        .accessibilityHidden(true)
    }
}

private struct GoldButton: View {
    let title: String
    let theme: NativeTheme
    let enabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 16, weight: .heavy))
                .tracking(0.4)
                .foregroundColor(theme.ink)
                .frame(maxWidth: .infinity)
                .frame(height: 56)
                .background(Capsule().fill(theme.gold))
                .contentShape(Capsule())
        }
        .buttonStyle(PressScale())
        .opacity(enabled ? 1 : 0.35)
        .disabled(!enabled)
        .animation(.easeOut(duration: 0.2), value: enabled)
    }
}

private struct PressScale: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .opacity(configuration.isPressed ? 0.88 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

private struct NoticePill: View {
    let text: String
    let theme: NativeTheme

    var body: some View {
        Text(text)
            .font(.system(size: 13.5, weight: .semibold))
            .foregroundColor(theme.text)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .background(Capsule().fill(theme.card))
            .overlay(Capsule().stroke(theme.gold.opacity(0.6), lineWidth: 1))
            .shadow(color: .black.opacity(0.18), radius: 12, y: 4)
            .padding(.horizontal, 26)
    }
}
