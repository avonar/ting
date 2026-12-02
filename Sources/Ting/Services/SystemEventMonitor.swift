// Watches sleep, wake, locks, screen and Space changes. Logs each one and, after a wake, an unlock
// or a change of screens, asks for one repair `SystemEvent.repairDelay` seconds after the last.
import AppKit
import TingCore

@MainActor
final class SystemEventMonitor {
    /// Runs once per burst of events that need a repair; the argument is the last such event.
    var onRepair: ((SystemEvent) -> Void)?

    private var observers: [(NotificationCenter, NSObjectProtocol)] = []
    private var pendingRepair: DispatchWorkItem?

    func start() {
        guard observers.isEmpty else { return }
        let workspace = NSWorkspace.shared.notificationCenter
        let distributed = DistributedNotificationCenter.default()
        let names: [(NotificationCenter, Notification.Name, SystemEvent)] = [
            (workspace, NSWorkspace.willSleepNotification, .willSleep),
            (workspace, NSWorkspace.didWakeNotification, .didWake),
            (workspace, NSWorkspace.screensDidSleepNotification, .screensDidSleep),
            (workspace, NSWorkspace.screensDidWakeNotification, .screensDidWake),
            (workspace, NSWorkspace.sessionDidResignActiveNotification, .sessionDidResignActive),
            (workspace, NSWorkspace.sessionDidBecomeActiveNotification, .sessionDidBecomeActive),
            (workspace, NSWorkspace.activeSpaceDidChangeNotification, .activeSpaceChanged),
            (distributed, Notification.Name("com.apple.screenIsLocked"), .screenLocked),
            (distributed, Notification.Name("com.apple.screenIsUnlocked"), .screenUnlocked),
            (NotificationCenter.default, NSApplication.didChangeScreenParametersNotification, .screenParametersChanged),
        ]
        for (center, name, event) in names {
            let token = center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.receive(event) }
            }
            observers.append((center, token))
        }
    }

    func stop() {
        for (center, token) in observers { center.removeObserver(token) }
        observers.removeAll()
        pendingRepair?.cancel()
        pendingRepair = nil
    }

    func receive(_ event: SystemEvent) {
        switch event {
        case .screenParametersChanged, .didWake, .screensDidWake:
            TingLog.system.notice("system: \(event.rawValue, privacy: .public); screens: \(TingLog.screens(), privacy: .public)")
        default:
            TingLog.system.notice("system: \(event.rawValue, privacy: .public)")
        }
        guard event.needsRepair else { return }
        pendingRepair?.cancel()
        let work = DispatchWorkItem { [weak self] in
            MainActor.assumeIsolated {
                self?.pendingRepair = nil
                self?.onRepair?(event)
            }
        }
        pendingRepair = work
        DispatchQueue.main.asyncAfter(deadline: .now() + SystemEvent.repairDelay, execute: work)
    }
}
