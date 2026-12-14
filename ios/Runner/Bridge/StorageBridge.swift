import Foundation

/// Runner-only. Handles the four storage methods of the channel sage/screentime:
/// saveRules, getRules, readEvents, getRoughUsage.
///
/// ScreenTimeBridge forwards these four methods here, so storage code stays out of the Step 1 bridge.
///
/// Rules of this file:
/// - Every argument is parsed by StrictInput (Shared, unit-tested without Dart).
/// - Work runs on a serial utility queue, never on the main thread.
/// - Every call is answered exactly once, with a generic BridgeError (no payloads, no native messages).
/// - Nothing here knows Apple tokens or exact usage. It only moves small rule and event records.
final class StorageBridge {
    static let shared = StorageBridge()

    private static let methods: Set<String> = [
        BridgeContract.ScreenTimeMethod.saveRules,
        BridgeContract.ScreenTimeMethod.getRules,
        BridgeContract.ScreenTimeMethod.readEvents,
        BridgeContract.ScreenTimeMethod.getRoughUsage,
    ]

    private let queue = DispatchQueue(label: "app.sage.bridge.storage2", qos: .utility)

    private init() {}

    func handles(_ method: String) -> Bool {
        StorageBridge.methods.contains(method)
    }

    func handle(method: String, arguments: Any?, reply: BridgeResult) {
        switch method {
        case BridgeContract.ScreenTimeMethod.saveRules:
            guard let rules = StrictInput.rules(from: arguments) else {
                reply.failure(.invalidArgument, method: method)
                return
            }
            queue.async {
                do {
                    try RulesStore.appGroup().save(rules)
                    reply.success(true)
                } catch is RulesError {
                    reply.failure(.invalidArgument, method: method)
                } catch is AppGroupError {
                    reply.failure(.unsupportedEnvironment, method: method)
                } catch {
                    reply.failure(.internalError, method: method)
                }
            }

        case BridgeContract.ScreenTimeMethod.getRules:
            guard BridgeValidation.hasNoArguments(arguments) else {
                reply.failure(.invalidArgument, method: method)
                return
            }
            queue.async {
                do {
                    // null means "nothing saved, or what is saved is not valid any more".
                    if let rules = try RulesStore.appGroup().load() {
                        reply.success(StorageBridge.rulesMap(rules))
                    } else {
                        reply.success(NSNull())
                    }
                } catch is AppGroupError {
                    reply.failure(.unsupportedEnvironment, method: method)
                } catch {
                    reply.failure(.internalError, method: method)
                }
            }

        case BridgeContract.ScreenTimeMethod.readEvents:
            guard let request = StrictInput.readEventsRequest(
                from: arguments,
                defaultLimit: BridgeContract.ReadEvents.defaultLimit,
                maxLimit: BridgeContract.ReadEvents.maxLimit
            ) else {
                reply.failure(.invalidArgument, method: method)
                return
            }
            queue.async {
                do {
                    let result = try EventLogReader.appGroup().readAll(afterCursor: request.cursor, limit: request.limit)
                    reply.success(StorageBridge.eventsMap(result))
                } catch is AppGroupError {
                    reply.failure(.unsupportedEnvironment, method: method)
                } catch {
                    reply.failure(.internalError, method: method)
                }
            }

        case BridgeContract.ScreenTimeMethod.getRoughUsage:
            guard let dayMs = StrictInput.dayMs(
                from: arguments,
                min: BridgeContract.minTimestampMs,
                max: BridgeContract.maxTimestampMs
            ) else {
                reply.failure(.invalidArgument, method: method)
                return
            }
            queue.async {
                do {
                    let defaults = try AppGroup.defaults()
                    let zone = RulesStore(defaults: defaults).load().flatMap { TimeZone(identifier: $0.timeZone) } ?? TimeZone.current
                    let day = LadderStore.dayNumber(forMs: dayMs, timeZone: zone)
                    let report = RoughUsage.report(
                        reading: LadderStore(defaults: defaults).reading(day: day),
                        stepMinutes: LadderStore.stepMinutes
                    )
                    reply.success(StorageBridge.usageMap(report))
                } catch is AppGroupError {
                    reply.failure(.unsupportedEnvironment, method: method)
                } catch {
                    reply.failure(.internalError, method: method)
                }
            }

        default:
            reply.failure(.internalError, method: method)
        }
    }

    // MARK: - Answers (explicit field lists: nothing else can leak)

    static func rulesMap(_ rules: Rules) -> [String: Any] {
        [
            "schema": rules.schema,
            "dailyLimitMinutes": rules.dailyLimitMinutes,
            "warnPercent": rules.warnPercent,
            "bedtime": [
                "enabled": rules.bedtime.enabled,
                "start": rules.bedtime.start,
                "end": rules.bedtime.end,
            ] as [String: Any],
            "graceMinutes": rules.graceMinutes,
            "timeZone": rules.timeZone,
        ]
    }

    static func eventsMap(_ result: EventReadResult) -> [String: Any] {
        let items: [[String: Any]] = result.events.map { event in
            [
                "writer": event.writer.rawValue,
                "id": Int64(clamping: event.id),
                "ts": event.ts,
                "type": event.type.rawValue,
                "data": event.data,
            ]
        }
        let cursor: [String: Any] = [
            "monitor": Int64(clamping: result.cursor.monitor),
            "shield": Int64(clamping: result.cursor.shield),
            "app": Int64(clamping: result.cursor.app),
        ]
        return ["events": items, "cursor": cursor, "eventsMissed": result.eventsMissed]
    }

    static func usageMap(_ report: RoughUsageReport) -> [String: Any] {
        switch report.status {
        case .noData:
            return ["status": "noData"]
        case .available:
            guard let estimate = report.estimate, let updated = report.updatedMs else {
                return ["status": "noData"]
            }
            return [
                "status": "available",
                "minutesAtLeast": estimate.minutesAtLeast,
                "minutesBelow": estimate.minutesBelow,
                "resolution": estimate.resolution,
                "updatedMs": updated,
            ]
        }
    }
}
