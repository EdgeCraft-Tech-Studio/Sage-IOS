import Foundation

/// What the ladder says about one day.
enum LadderReading: Equatable {
    /// Nothing was recorded for this day: monitoring has not reported. This is NOT "low usage".
    case missing
    /// Monitoring reported for this day. `steps` may be empty, which means "monitoring is running and
    /// no step was reached yet". `updatedMs` is when the monitor last wrote.
    case recorded(steps: Set<Int>, updatedMs: Int64)
}

/// The "ladder" of usage steps that were reached today. The monitor extension will record a step each
/// time a threshold (for example every 15 minutes of use) is crossed. This is how SAGE gets a rough,
/// SAGE-owned usage estimate without ever receiving Apple's exact numbers.
///
/// KEY OWNERSHIP (one writer per key):
///   ladder.monitor: written by SageMonitor ONLY (Task 4). Read by Runner.
/// Until Task 4 exists nothing writes it, so every reading is .missing ("no data").
///
/// Writes read, change and write the whole record, so they run under a process-wide lock.
/// A write for an EARLIER day than the stored one is ignored: a delayed callback from yesterday can
/// never erase today's record.
struct LadderStore {
    static let key = "ladder.monitor"
    static let schema = 1
    /// The ONE step size used by the monitor (writer, Task 4) and by getRoughUsage (reader).
    /// Step k always means k * stepMinutes minutes. Changing it requires a new schema, otherwise old
    /// records would be read with the wrong size.
    static let stepMinutes = RoughUsage.defaultStepMinutes
    /// 288 steps cover a whole day at the smallest supported step (5 minutes).
    static let maxStepIndex = 288
    private static let maxStoredBytes = 8192
    private static let lock = NSLock()

    private struct Envelope: Codable {
        var schema: Int
        var day: Int // local day number (days since 1970 in the rules' time zone)
        var steps: [Int]
        var updatedMs: Int64
    }

    private let defaults: UserDefaults

    init(defaults: UserDefaults) {
        self.defaults = defaults
    }

    static func appGroup() throws -> LadderStore {
        LadderStore(defaults: try AppGroup.defaults())
    }

    /// Monitor, at the start of a day's monitoring: creates an empty record for `day`, so "monitoring is
    /// running, nothing reached yet" can be told apart from "no data". It never removes steps already
    /// recorded for the same day. Returns false when `day` is older than the stored day (ignored).
    @discardableResult
    func beginDay(_ day: Int, nowMs: Int64 = EventLogWriter.currentMs()) throws -> Bool {
        try update(day: day, nowMs: nowMs) { _ in }
    }

    /// Monitor, when a threshold is reached. Returns false when `day` is older than the stored day (ignored).
    @discardableResult
    func recordStep(_ index: Int, day: Int, nowMs: Int64 = EventLogWriter.currentMs()) throws -> Bool {
        guard (1...LadderStore.maxStepIndex).contains(index) else { throw SharedStorageError.invalidInput }
        return try update(day: day, nowMs: nowMs) { steps in
            steps.insert(index)
        }
    }

    /// The record for `day`, or .missing for another day, corrupt data, or no data.
    func reading(day: Int) -> LadderReading {
        guard let envelope = load(), envelope.day == day else { return .missing }
        let steps = envelope.steps.filter { (1...LadderStore.maxStepIndex).contains($0) }
        return .recorded(steps: Set(steps), updatedMs: envelope.updatedMs)
    }

    /// Convenience: the steps recorded for `day` (empty when there is no record). Cannot tell "no data"
    /// from "nothing reached"; use reading(day:) when that difference matters.
    func reachedSteps(day: Int) -> Set<Int> {
        if case .recorded(let steps, _) = reading(day: day) { return steps }
        return []
    }

    /// The local day number of a timestamp. Plain arithmetic, no Calendar: lighter inside an extension.
    static func dayNumber(forMs ms: Int64, timeZone: TimeZone) -> Int {
        let seconds = ms / 1000
        let offset = Int64(timeZone.secondsFromGMT(for: Date(timeIntervalSince1970: TimeInterval(seconds))))
        let local = seconds + offset
        let day = local >= 0 ? local / 86_400 : -((-local + 86_399) / 86_400)
        return Int(day)
    }

    // MARK: - Private

    private func update(day: Int, nowMs: Int64, _ change: (inout Set<Int>) -> Void) throws -> Bool {
        guard nowMs >= 0 else { throw SharedStorageError.invalidInput }

        LadderStore.lock.lock()
        defer { LadderStore.lock.unlock() }

        var steps = Set<Int>()
        if let current = load() {
            if day < current.day { return false } // delayed callback from an earlier day
            if day == current.day { steps = Set(current.steps) }
        }
        change(&steps)

        let envelope = Envelope(schema: LadderStore.schema, day: day, steps: steps.sorted(), updatedMs: nowMs)
        let data: Data
        do {
            data = try JSONEncoder().encode(envelope)
        } catch {
            throw SharedStorageError.encodingFailed
        }
        defaults.set(data, forKey: LadderStore.key)
        return true
    }

    private func load() -> Envelope? {
        guard let data = defaults.data(forKey: LadderStore.key),
              data.count <= LadderStore.maxStoredBytes,
              let envelope = try? JSONDecoder().decode(Envelope.self, from: data),
              envelope.schema == LadderStore.schema,
              envelope.steps.count <= LadderStore.maxStepIndex,
              envelope.updatedMs >= 0 else { return nil }
        return envelope
    }
}
