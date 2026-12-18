import DeviceActivity
import Foundation
import UserNotifications

/// DeviceActivityMonitor extension (bundle co.sageband.app.ActivityMonitorExtension).
/// iOS runs it in its own small process (about 6 MB of memory), even when SAGE is not running.
///
/// TEST-BUILD DEMO job: when the demo limit is reached, write DemoSignal to the App Group so the app
/// (woken by the puck's heartbeat) can buzz the puck. It also shows a local notification, so the video
/// proves the limit fired even if Bluetooth fails.
///
/// Compiled together with Shared/AppGroup.swift and Shared/DemoSignal.swift (Foundation only).
final class SageActivityMonitor: DeviceActivityMonitor {
    override func eventDidReachThreshold(_ event: DeviceActivityEvent.Name, activity: DeviceActivityName) {
        super.eventDidReachThreshold(event, activity: activity)
        guard activity.rawValue == DemoSignal.activityName, event.rawValue == DemoSignal.eventName else { return }

        // Fail open: if the App Group is unavailable, nothing is written and nothing is blocked.
        if let signal = try? DemoSignal.appGroup() {
            signal.markReached(at: Date())
        }
        showNotification()
    }

    private func showNotification() {
        let content = UNMutableNotificationContent()
        content.title = "SAGE"
        content.body = "Time limit reached. Your puck is buzzing."
        content.sound = .default
        let request = UNNotificationRequest(
            identifier: "sage.demo.limit", content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request) { _ in }
    }
}
