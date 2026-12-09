import Foundation

/// A validated request for the usage-report platform view.
struct ReportRequest {
    enum Scene: String { case week, day, apps }
    enum Segment: String { case daily, hourly }

    let scene: Scene
    let segment: Segment
    let startMs: Int64
    let endMs: Int64
}

/// Everything that arrives from Dart is untrusted. These helpers check type, length, range and size.
enum BridgeValidation {
    static let maxStringLength = 32
    static let maxEntries = 16

    /// True when Dart sent no arguments (nil, null, or an empty map).
    static func hasNoArguments(_ arguments: Any?) -> Bool {
        if arguments == nil { return true }
        if arguments is NSNull { return true }
        if let dictionary = arguments as? [String: Any] { return dictionary.isEmpty }
        return false
    }

    /// An integer, or nil. Booleans and floating-point numbers are rejected.
    static func int64(_ value: Any?) -> Int64? {
        guard let number = value as? NSNumber else { return nil }
        let type = String(cString: number.objCType)
        if type == "c" || type == "B" || type == "d" || type == "f" { return nil }
        return number.int64Value
    }

    /// Validates the platform view creation parameters. Unknown keys are ignored (forward compatible).
    static func reportRequest(_ arguments: Any?) -> ReportRequest? {
        guard let dictionary = arguments as? [String: Any], dictionary.count <= maxEntries else { return nil }

        guard let sceneRaw = dictionary["scene"] as? String, sceneRaw.count <= maxStringLength,
              let scene = ReportRequest.Scene(rawValue: sceneRaw) else { return nil }
        guard let segmentRaw = dictionary["segment"] as? String, segmentRaw.count <= maxStringLength,
              let segment = ReportRequest.Segment(rawValue: segmentRaw) else { return nil }
        guard let start = int64(dictionary["startMs"]), let end = int64(dictionary["endMs"]) else { return nil }
        guard start >= BridgeContract.minTimestampMs, end <= BridgeContract.maxTimestampMs, start <= end else {
            return nil
        }
        return ReportRequest(scene: scene, segment: segment, startMs: start, endMs: end)
    }
}