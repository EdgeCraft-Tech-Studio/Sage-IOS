import Foundation

// SHARED FILE: compiled into the app AND into ActivityMonitorExtension. Foundation only.
//
// TEST-BUILD DEMO. The "limit reached" signal between the extension and the app:
//   1. The DeviceActivityMonitor extension (separate process, runs even when SAGE is closed)
//      writes reachedAt when the picked apps reach the demo limit.
//   2. The app is woken in the background by the puck's Bluetooth heartbeat, sees reachedAt is newer
//      than handledAt, sends "Start alert" to the puck, and then writes handledAt.
//
// KEY OWNERSHIP (one writer per key):
//   demo.reachedAt.v1  written by ActivityMonitorExtension ONLY (and cleared by Runner on reset)
//   demo.handledAt.v1  written by Runner ONLY
//   demo.minutes.v1    written by Runner ONLY
// Only times and a number are stored. No app names, no tokens, no usage.
struct DemoSignal {
    static let activityName = "sage.demo"
    static let eventName = "sage.demo.limit"

    static let reachedKey = "demo.reachedAt.v1"
    static let handledKey = "demo.handledAt.v1"
    static let minutesKey = "demo.minutes.v1"

    /// Demo limits allowed (minutes). 1 is the smallest whole minute DeviceActivity accepts.
    static let minMinutes = 1
    static let maxMinutes = 60

    /// A signal older than this is ignored, so the puck never buzzes for something that happened long ago
    /// (for example when it reconnects hours later).
    static let maxAge: TimeInterval = 15 * 60

    private let defaults: UserDefaults

    init(defaults: UserDefaults) {
        self.defaults = defaults
    }

    static func appGroup() throws -> DemoSignal {
        DemoSignal(defaults: try AppGroup.defaults())
    }

    static func isValidMinutes(_ minutes: Int) -> Bool {
        minutes >= minMinutes && minutes <= maxMinutes
    }

    // MARK: extension side

    func markReached(at date: Date) {
        defaults.set(date.timeIntervalSince1970, forKey: DemoSignal.reachedKey)
    }

    // MARK: app side

    var reachedAt: Date? { date(forKey: DemoSignal.reachedKey) }
    var handledAt: Date? { date(forKey: DemoSignal.handledKey) }

    var minutes: Int? {
        let value = defaults.integer(forKey: DemoSignal.minutesKey)
        return DemoSignal.isValidMinutes(value) ? value : nil
    }

    func setMinutes(_ minutes: Int) {
        defaults.set(minutes, forKey: DemoSignal.minutesKey)
    }

    /// The signal that still needs a buzz, or nil. A signal is pending when it is newer than the last
    /// handled one, not in the future (clock tolerance 60 s), and not older than maxAge.
    func pending(now: Date = Date()) -> Date? {
        guard let reached = reachedAt else { return nil }
        if let handled = handledAt, handled >= reached { return nil }
        let age = now.timeIntervalSince(reached)
        guard age >= -60, age <= DemoSignal.maxAge else { return nil }
        return reached
    }

    /// Records that the buzz for this signal was delivered.
    func markHandled(_ reached: Date) {
        defaults.set(reached.timeIntervalSince1970, forKey: DemoSignal.handledKey)
    }

    /// Called when a new demo starts or stops: forget old signals.
    func reset() {
        defaults.removeObject(forKey: DemoSignal.reachedKey)
        defaults.removeObject(forKey: DemoSignal.handledKey)
    }

    private func date(forKey key: String) -> Date? {
        let seconds = defaults.double(forKey: key)
        guard seconds > 0, seconds.isFinite else { return nil }
        return Date(timeIntervalSince1970: seconds)
    }
}
