import AppKit
import SwiftUI
import UserNotifications

class AppDelegate: NSObject, NSApplicationDelegate {
    var statusItem: NSStatusItem?
    var popover: NSPopover?
    var monitor = NetworkMonitor.shared
    var store = ProfileStore()
    var settings = AppSettings.load()
    var onboardingWindow: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }

        setupStatusItem()
        setupPopover()

        if !settings.hasCompletedOnboarding || !PrivilegeSetup.shared.isConfigured {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                self.showOnboarding()
            }
        } else {
            startMonitoring()
        }
    }

    // MARK: - Status Bar

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = statusItem?.button {
            if let icon = NSImage(named: "MenubarIcon") {
                icon.size = NSSize(width: 16, height: 16)
                button.image = icon
            }
            button.action = #selector(togglePopover)
            button.target = self
        }
    }

    private func setupPopover() {
        popover = NSPopover()
        popover?.contentSize = NSSize(width: 300, height: 420)
        popover?.behavior = .transient
        popover?.animates = true

        let statusView = StatusView(monitor: monitor, store: store, settings: settings)
        popover?.contentViewController = NSHostingController(rootView: statusView)
    }

    @objc func togglePopover() {
        guard let button = statusItem?.button else { return }
        if popover?.isShown == true {
            popover?.performClose(nil)
        } else {
            popover?.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            popover?.contentViewController?.view.window?.makeKey()
        }
    }

    // MARK: - Onboarding

    func showOnboarding() {
        NSApp.activate(ignoringOtherApps: true)

        let onboardingView = OnboardingView(settings: settings) { [weak self] in
            self?.onboardingWindow?.close()
            self?.startMonitoring()
        }
        let controller = NSHostingController(rootView: onboardingView)
        let window = NSWindow(contentViewController: controller)
        window.title = "WifiIPSwitcher 初始化"
        window.styleMask = [.titled, .closable]
        window.center()
        window.level = .floating
        window.makeKeyAndOrderFront(nil)
        onboardingWindow = window
    }

    // MARK: - Monitoring

    func startMonitoring() {
        monitor.start(profileStore: store, settings: settings)
    }
}
