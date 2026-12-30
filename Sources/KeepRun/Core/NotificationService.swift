import Foundation
import AppKit
import UserNotifications

@MainActor
public final class NotificationService: ObservableObject {
    @Published public private(set) var authorizationGranted: Bool = false

    private let isAppBundle: Bool

    public init() {
        let bundleURL = Bundle.main.bundleURL
        let hasBundleID = (Bundle.main.bundleIdentifier?.isEmpty == false)
        self.isAppBundle = bundleURL.pathExtension == "app" && hasBundleID
    }

    public func requestAuthorizationIfNeeded() {
        guard isAppBundle else { return }
        Task { @MainActor [weak self] in
            guard let self else { return }
            let center = UNUserNotificationCenter.current()
            let settings = await center.notificationSettings()
            switch settings.authorizationStatus {
            case .authorized, .provisional:
                self.authorizationGranted = true
            case .notDetermined:
                do {
                    let granted = try await center.requestAuthorization(options: [.alert, .sound, .badge])
                    self.authorizationGranted = granted
                } catch {
                    self.authorizationGranted = false
                }
            default:
                self.authorizationGranted = false
            }
        }
    }

    public func notify(
        title: String,
        body: String,
        playSound: Bool = true,
        soundName: NSSound.Name = NSSound.Name("Glass")
    ) {
        if playSound {
            NSSound(named: soundName)?.play()
        }

        guard isAppBundle else { return }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        if playSound {
            content.sound = .default
        }

        let request = UNNotificationRequest(
            identifier: UUID().uuidString,
            content: content,
            trigger: nil
        )
        UNUserNotificationCenter.current().add(request) { _ in }
    }
}
