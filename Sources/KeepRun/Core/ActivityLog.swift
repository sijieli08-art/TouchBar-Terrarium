import Foundation

public enum ActivityCategory: String, CaseIterable, Sendable {
    case sleep = "防休眠"
    case network = "网络"
    case power = "电源"
    case process = "进程"
    case system = "系统"

    public var symbolName: String {
        switch self {
        case .sleep: return "bolt.shield"
        case .network: return "wifi"
        case .power: return "battery.75percent"
        case .process: return "terminal"
        case .system: return "gearshape"
        }
    }
}

public enum ActivitySeverity: String, Sendable {
    case info
    case success
    case warning
    case error
}

public struct ActivityEntry: Identifiable, Sendable, Equatable {
    public let id: UUID
    public let timestamp: Date
    public let category: ActivityCategory
    public let severity: ActivitySeverity
    public let message: String

    public init(
        id: UUID = UUID(),
        timestamp: Date = Date(),
        category: ActivityCategory,
        severity: ActivitySeverity = .info,
        message: String
    ) {
        self.id = id
        self.timestamp = timestamp
        self.category = category
        self.severity = severity
        self.message = message
    }
}

@MainActor
public final class ActivityLog: ObservableObject {
    @Published public private(set) var entries: [ActivityEntry] = []
    public let maxEntries: Int

    public init(maxEntries: Int = 200) {
        self.maxEntries = maxEntries
    }

    public func record(
        _ category: ActivityCategory,
        _ message: String,
        severity: ActivitySeverity = .info
    ) {
        let entry = ActivityEntry(category: category, severity: severity, message: message)
        entries.insert(entry, at: 0)
        if entries.count > maxEntries {
            entries.removeLast(entries.count - maxEntries)
        }
    }

    public func clear() {
        entries.removeAll()
    }
}
