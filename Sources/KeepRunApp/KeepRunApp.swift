import AppKit
import SwiftUI
import Combine
import KeepRunCore

@main
@MainActor
final class KeepRunAppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var popover: NSPopover!
    private var appState: AppState!
    private var cancellables: Set<AnyCancellable> = []
    private var globalClickMonitor: Any?

    static func main() {
        let app = NSApplication.shared
        let delegate = KeepRunAppDelegate()
        app.delegate = delegate
        // Pure menu bar app: never occupy the Dock or Cmd+Tab switcher.
        app.setActivationPolicy(.accessory)
        app.run()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        appState = AppState()
        appState.onRequestOpenPanel = { [weak self] in
            guard let self, let button = self.statusItem?.button else { return }
            if !self.popover.isShown {
                self.togglePopover(button)
            }
        }
        appState.start()

        setupStatusItem()
        setupPopover()
        observeStateForMenuBarUpdates()
        updateStatusItemAppearance()
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls {
            appState?.handleURL(url)
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        if let monitor = globalClickMonitor {
            NSEvent.removeMonitor(monitor)
            globalClickMonitor = nil
        }
        appState.shutdown()
    }

    // MARK: - Status Item & Popover Setup

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        guard let button = statusItem.button else { return }

        button.target = self
        button.action = #selector(handleStatusItemClick(_:))
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        button.imagePosition = .imageLeading
    }

    private func setupPopover() {
        let rootView = MenuBarPopoverView(appState: appState) {
            NSApp.terminate(nil)
        }

        popover = NSPopover()
        popover.contentSize = NSSize(width: 418, height: 610)
        popover.behavior = .transient
        popover.animates = true
        popover.contentViewController = NSHostingController(rootView: rootView)
    }

    private func observeStateForMenuBarUpdates() {
        appState.objectWillChange
            .throttle(for: .milliseconds(350), scheduler: RunLoop.main, latest: true)
            .sink { [weak self] _ in
                self?.updateStatusItemAppearance()
                self?.appState.publishStatusSnapshot()
            }
            .store(in: &cancellables)
    }

    private func updateStatusItemAppearance() {
        guard let button = statusItem?.button else { return }

        let symbolConfig = NSImage.SymbolConfiguration(pointSize: 13.5, weight: .medium)
        if let img = NSImage(systemSymbolName: appState.menuBarSymbolName, accessibilityDescription: "KeepRun")?
            .withSymbolConfiguration(symbolConfig) {
            img.isTemplate = true
            button.image = img
        }

        let titleText = appState.menuBarTitleText
        if titleText.isEmpty {
            button.title = ""
        } else {
            let font = NSFont.monospacedDigitSystemFont(ofSize: 11.5, weight: .medium)
            button.attributedTitle = NSAttributedString(
                string: " " + titleText,
                attributes: [.font: font]
            )
        }

        button.toolTip = "KeepRun · \(appState.sleepGuard.statusSummary) · 电脑：\(appState.performanceGuard.statusSummary) · 网络：\(appState.networkGuard.statusSummary)"
    }

    // MARK: - Click Handling (Left: Popover, Right: Quick Menu)

    @objc private func handleStatusItemClick(_ sender: NSStatusBarButton) {
        guard let event = NSApp.currentEvent else {
            togglePopover(sender)
            return
        }

        if event.type == .rightMouseUp || event.modifierFlags.contains(.control) {
            showQuickContextMenu()
        } else {
            togglePopover(sender)
        }
    }

    private func togglePopover(_ sender: NSStatusBarButton) {
        if popover.isShown {
            closePopover()
        } else {
            NSApp.activate(ignoringOtherApps: true)
            popover.show(relativeTo: sender.bounds, of: sender, preferredEdge: .minY)
            popover.contentViewController?.view.window?.makeKey()

            globalClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.closePopover()
                }
            }
        }
    }

    private func closePopover() {
        popover.performClose(nil)
        if let monitor = globalClickMonitor {
            NSEvent.removeMonitor(monitor)
            globalClickMonitor = nil
        }
    }

    private func showQuickContextMenu() {
        if popover.isShown {
            closePopover()
        }

        let menu = NSMenu()

        let statusHeader = NSMenuItem(
            title: "KeepRun · \(appState.sleepGuard.statusSummary)",
            action: nil,
            keyEquivalent: ""
        )
        statusHeader.isEnabled = false
        menu.addItem(statusHeader)
        menu.addItem(.separator())

        let toggleItem = NSMenuItem(
            title: appState.sleepGuard.isActive ? "关闭防休眠" : "开启防休眠（合盖不休眠）",
            action: #selector(menuToggleSleep),
            keyEquivalent: ""
        )
        toggleItem.target = self
        menu.addItem(toggleItem)

        let durationMenu = NSMenu()
        for preset in SleepDurationPreset.standardPresets {
            let item = NSMenuItem(title: preset.label, action: #selector(menuSelectPreset(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = preset
            if appState.sleepGuard.selectedDuration == preset {
                item.state = .on
            }
            durationMenu.addItem(item)
        }
        let durationRoot = NSMenuItem(title: "快速定时开启", action: nil, keyEquivalent: "")
        durationRoot.submenu = durationMenu
        menu.addItem(durationRoot)

        menu.addItem(.separator())

        let openPanel = NSMenuItem(title: "打开控制面板", action: #selector(menuOpenPopover), keyEquivalent: "")
        openPanel.target = self
        menu.addItem(openPanel)

        let quitItem = NSMenuItem(title: "退出 KeepRun", action: #selector(menuQuit), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    @objc private func menuToggleSleep() {
        Task {
            await appState.sleepGuard.toggle(reason: "右键菜单切换")
        }
    }

    @objc private func menuSelectPreset(_ sender: NSMenuItem) {
        guard let preset = sender.representedObject as? SleepDurationPreset else { return }
        Task {
            await appState.sleepGuard.start(duration: preset, reason: "右键快速定时")
        }
    }

    @objc private func menuOpenPopover() {
        if let button = statusItem.button {
            togglePopover(button)
        }
    }

    @objc private func menuQuit() {
        NSApp.terminate(nil)
    }
}
