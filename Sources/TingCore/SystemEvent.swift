import Foundation

/// A change of the Mac's state that can leave global hotkeys or launcher windows stale:
/// sleep, a lock, a change of screens or Spaces. Ting logs each one.
public enum SystemEvent: String, CaseIterable, Sendable {
    case willSleep, didWake
    case screensDidSleep, screensDidWake
    case sessionDidResignActive, sessionDidBecomeActive
    case screenLocked, screenUnlocked
    case screenParametersChanged
    case activeSpaceChanged

    /// Ting repairs its hotkeys and launcher windows after these: the Mac woke, the screen
    /// was unlocked, or the screens changed (a display reconnected on wake, or the resolution).
    public var needsRepair: Bool {
        switch self {
        case .didWake, .screenUnlocked, .screenParametersChanged: true
        default: false
        }
    }

    /// Seconds to wait after the last such event, so the screens have time to reconnect.
    /// Events within this time are repaired once.
    public static let repairDelay: TimeInterval = 1
}
