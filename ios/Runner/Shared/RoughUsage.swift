import Foundation

/// An approximation of how long the chosen apps were used today. It is NEVER exact.
/// It means: "at least `minutesAtLeast`, and less than `minutesBelow`".
struct RoughUsageEstimate: Equatable {
    let minutesAtLeast: Int
    let minutesBelow: Int
    /// The ladder step size in minutes: the best precision this estimate has.
    let resolution: Int
}

/// Whether there is an estimate at all.
enum RoughUsageStatus: String, Equatable {
    /// The monitor reported for today. The estimate is a lower bound.
    case available
    /// Nothing was recorded for today. This is NOT "low usage": nothing can be said.
    case noData
}

struct RoughUsageReport: Equatable {
    let status: RoughUsageStatus
    /// Present only when status is .available.
    let estimate: RoughUsageEstimate?
    /// When the monitor last wrote. Present only when status is .available.
    let updatedMs: Int64?
}

enum RoughUsage {
    static let defaultStepMinutes = 15
    static let stepMinutesRange = 5...120
    static let minutesPerDay = 1440

    /// `reachedSteps` are the ladder indexes (1, 2, 3, ...) whose threshold was crossed today.
    /// Step k means "k times the step size" minutes were reached. Because thresholds are cumulative, the
    /// highest reached step is the lower bound, even if the sequence has gaps (a missed callback).
    /// Invalid indexes (zero, negative, or beyond one day) are ignored. An invalid step size falls back
    /// to the default of 15 minutes.
    static func estimate(reachedSteps: Set<Int>, stepMinutes: Int = defaultStepMinutes) -> RoughUsageEstimate {
        let step = stepMinutesRange.contains(stepMinutes) ? stepMinutes : defaultStepMinutes
        let maxIndex = minutesPerDay / step
        let highest = reachedSteps.filter { $0 >= 1 && $0 <= maxIndex }.max() ?? 0
        let atLeast = highest * step
        return RoughUsageEstimate(
            minutesAtLeast: atLeast,
            minutesBelow: min(atLeast + step, minutesPerDay + 1),
            resolution: step
        )
    }

    /// Turns what the ladder says into something that can be shown honestly.
    /// No record for today means NO estimate (not "0 to 15 minutes"). A late or missed callback can only
    /// make the lower bound too low, never too high, so a value is always "at least", never exact.
    static func report(reading: LadderReading, stepMinutes: Int = defaultStepMinutes) -> RoughUsageReport {
        switch reading {
        case .missing:
            return RoughUsageReport(status: .noData, estimate: nil, updatedMs: nil)
        case .recorded(let steps, let updatedMs):
            return RoughUsageReport(
                status: .available,
                estimate: estimate(reachedSteps: steps, stepMinutes: stepMinutes),
                updatedMs: updatedMs
            )
        }
    }
}
