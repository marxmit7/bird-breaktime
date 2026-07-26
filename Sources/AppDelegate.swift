import Cocoa
import ServiceManagement
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {

    private var statusItem: NSStatusItem!
    private var tickTimer: Timer?
    private var nextFire = Date.distantFuture
    private var isPaused = false
    private var settingsWindow: NSWindow?
    private let overlay = OverlayController()

    private var lastInterval: Double = 0
    private var lastLaunchAtLogin = false

    private var countdownItem: NSMenuItem!
    private var pauseItem: NSMenuItem!
    private var snoozeItem: NSMenuItem!

    // MARK: - Launch

    func applicationDidFinishLaunching(_ note: Notification) {
        Prefs.shared.registerDefaults()
        lastInterval = Prefs.shared.intervalMinutes
        lastLaunchAtLogin = Prefs.shared.launchAtLogin

        setUpStatusItem()
        scheduleNext()

        overlay.onFinish = { [weak self] in self?.scheduleNext() }

        let t = Timer(timeInterval: 1, target: self, selector: #selector(tick),
                      userInfo: nil, repeats: true)
        RunLoop.main.add(t, forMode: .common)
        tickTimer = t

        NotificationCenter.default.addObserver(
            self, selector: #selector(defaultsChanged),
            name: UserDefaults.didChangeNotification, object: nil)
        NotificationCenter.default.addObserver(
            self, selector: #selector(previewRequested),
            name: .breakBirdPreview, object: nil)

        applyLaunchAtLogin(Prefs.shared.launchAtLogin)

        // First run: show the settings window so the app isn't invisible.
        if !UserDefaults.standard.bool(forKey: "hasLaunchedBefore") {
            UserDefaults.standard.set(true, forKey: "hasLaunchedBefore")
            openSettings(nil)
        }
    }

    // MARK: - Status item

    private func setUpStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            let names = ["bird.fill", "bird", "leaf.fill"]
            var image: NSImage?
            for n in names where image == nil {
                image = NSImage(systemSymbolName: n, accessibilityDescription: "BreakBird")
            }
            if let image = image {
                image.isTemplate = true
                button.image = image
            } else {
                button.title = "🐦"
            }
        }

        let menu = NSMenu()
        menu.delegate = self
        menu.autoenablesItems = false

        countdownItem = NSMenuItem(title: "Next break in —", action: nil, keyEquivalent: "")
        countdownItem.isEnabled = false
        menu.addItem(countdownItem)
        menu.addItem(.separator())

        menu.addItem(item("Take a break now", #selector(takeBreakNow)))

        pauseItem = item("Pause reminders", #selector(togglePause))
        menu.addItem(pauseItem)

        snoozeItem = item("Snooze", #selector(snooze))
        menu.addItem(snoozeItem)

        menu.addItem(.separator())
        menu.addItem(item("Settings…", #selector(openSettings(_:)), key: ","))
        menu.addItem(.separator())
        menu.addItem(item("Quit BreakBird", #selector(quit), key: "q"))

        statusItem.menu = menu
    }

    private func item(_ title: String, _ action: Selector, key: String = "") -> NSMenuItem {
        let i = NSMenuItem(title: title, action: action, keyEquivalent: key)
        i.target = self
        i.isEnabled = true
        return i
    }

    func menuNeedsUpdate(_ theMenu: NSMenu) {
        pauseItem.title = isPaused ? "Resume reminders" : "Pause reminders"
        countdownItem.title = statusText()
        snoozeItem.title = "Snooze \(Int(Prefs.shared.snoozeMinutes)) min"
    }

    private func statusText() -> String {
        if isPaused { return "Reminders paused" }
        if overlay.isShowing { return "Break in progress" }
        let secs = Int(nextFire.timeIntervalSinceNow.rounded())
        if secs <= 0 { return "Next break: any moment" }
        if secs < 60 { return "Next break in \(secs)s" }
        let m = secs / 60, s = secs % 60
        if m < 60 { return String(format: "Next break in %d:%02d", m, s) }
        return String(format: "Next break in %dh %dm", m / 60, m % 60)
    }

    // MARK: - Scheduling

    private func scheduleNext() {
        nextFire = Date().addingTimeInterval(Prefs.shared.intervalMinutes * 60)
    }

    @objc private func tick() {
        guard !isPaused, !overlay.isShowing else { return }
        if Date() >= nextFire { fireBreak() }
    }

    private func fireBreak() {
        nextFire = .distantFuture   // rescheduled by overlay.onFinish
        overlay.show(duration: Prefs.shared.durationSeconds)
    }

    // MARK: - Actions

    @objc private func takeBreakNow() {
        guard !overlay.isShowing else { return }
        fireBreak()
    }

    @objc private func togglePause() {
        isPaused.toggle()
        if !isPaused { scheduleNext() }
    }

    @objc private func snooze() {
        nextFire = Date().addingTimeInterval(Prefs.shared.snoozeMinutes * 60)
        isPaused = false
    }

    @objc private func previewRequested() {
        guard !overlay.isShowing else { return }
        fireBreak()
    }

    @objc func openSettings(_ sender: Any?) {
        if settingsWindow == nil {
            let hosting = NSHostingController(rootView: SettingsView())
            let w = NSWindow(contentViewController: hosting)
            w.title = "BreakBird Settings"
            w.styleMask = [.titled, .closable, .miniaturizable]
            w.isReleasedWhenClosed = false
            w.center()
            settingsWindow = w
        }
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }

    // MARK: - Preference reactions

    @objc private func defaultsChanged() {
        let interval = Prefs.shared.intervalMinutes
        if abs(interval - lastInterval) > 0.001 {
            lastInterval = interval
            if !isPaused && !overlay.isShowing { scheduleNext() }
        }
        let login = Prefs.shared.launchAtLogin
        if login != lastLaunchAtLogin {
            lastLaunchAtLogin = login
            applyLaunchAtLogin(login)
        }
    }

    private func applyLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                if SMAppService.mainApp.status != .enabled {
                    try SMAppService.mainApp.register()
                }
            } else {
                if SMAppService.mainApp.status == .enabled {
                    try SMAppService.mainApp.unregister()
                }
            }
        } catch {
            NSLog("BreakBird: launch-at-login change failed: \(error)")
        }
    }
}
