import Foundation

/// Health/visual level for a module's current status badge.
public enum ModuleStatusLevel: String, Sendable {
    case idle
    case active
    case warning
    case error
}

/// Extensible module contract for KeepRun.
/// Future task-running features (e.g., CPU/thermal guard, webhooks, schedules)
/// can conform to this protocol and register in `AppState` to plug into the UI & lifecycle.
@MainActor
public protocol KeepRunModule: AnyObject {
    var moduleID: String { get }
    var displayName: String { get }
    var symbolName: String { get }
    var isEnabled: Bool { get }
    var statusSummary: String { get }
    var statusLevel: ModuleStatusLevel { get }

    /// Called when the application starts.
    func startMonitoring()
    /// Called when the application is terminating to cleanly release OS resources.
    func shutdown()
}
