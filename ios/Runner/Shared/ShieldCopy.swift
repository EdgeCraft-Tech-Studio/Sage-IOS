import Foundation

/// The four texts on a shield screen.
struct ShieldText: Equatable {
    let title: String
    let subtitle: String
    let primaryButton: String
    let secondaryButton: String
}

/// All shield wording lives here. The tone is "a mentor, not a cop": calm, no shaming, no threats.
/// There is no user data in any text: no names, no numbers, no app names.
/// UNVERIFIED: the maximum lengths that iOS shows without truncating (see ShieldCopyTests for the limits used).
enum ShieldCopy {
    static let maxTitleLength = 40
    static let maxSubtitleLength = 140
    static let maxButtonLength = 24

    static func text(for reason: ShieldReason) -> ShieldText {
        switch reason {
        case .limit:
            return ShieldText(
                title: "You've reached your line",
                subtitle: "You set this limit for yourself. Take a breath, then choose what comes next.",
                primaryButton: "Close",
                secondaryButton: "Take a breath"
            )
        case .bedtime:
            return ShieldText(
                title: "Time to wind down",
                subtitle: "Your evening rest has started. These apps will be here tomorrow.",
                primaryButton: "Close",
                secondaryButton: "Take a breath"
            )
        case .focus:
            return ShieldText(
                title: "Focus time",
                subtitle: "You asked SAGE to hold these apps for now. Come back when you are ready.",
                primaryButton: "Close",
                secondaryButton: "Take a breath"
            )
        }
    }
}
