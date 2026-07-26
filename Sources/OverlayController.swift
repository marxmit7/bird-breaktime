import AppKit

/// Puts a transparent, click-through window on each screen and flies birds
/// across it for a fixed duration.
final class OverlayController {
    private var windows: [NSWindow] = []
    private var views: [BirdView] = []
    private var endTimer: Timer?
    private var fadeTimer: Timer?

    var onFinish: (() -> Void)?
    var isShowing: Bool { !windows.isEmpty }

    func show(duration: TimeInterval) {
        guard !isShowing else { return }

        let screens: [NSScreen]
        if Prefs.shared.allScreens {
            screens = NSScreen.screens
        } else {
            screens = [NSScreen.main ?? NSScreen.screens.first].compactMap { $0 }
        }
        guard !screens.isEmpty else { return }

        let count = Prefs.shared.birdCount

        for (index, screen) in screens.enumerated() {
            let frame = screen.frame
            let window = NSWindow(contentRect: frame,
                                  styleMask: [.borderless],
                                  backing: .buffered,
                                  defer: false)
            window.isOpaque = false
            window.backgroundColor = .clear
            window.hasShadow = false
            window.ignoresMouseEvents = true
            window.isReleasedWhenClosed = false
            window.level = NSWindow.Level(
                rawValue: Int(CGWindowLevelForKey(.screenSaverWindow)))
            window.collectionBehavior = [.canJoinAllSpaces,
                                         .fullScreenAuxiliary,
                                         .stationary,
                                         .ignoresCycle]
            window.alphaValue = 0

            let view = BirdView(frame: NSRect(origin: .zero, size: frame.size))
            view.autoresizingMask = [.width, .height]
            view.showMessage = (index == 0) && Prefs.shared.showMessage
            window.contentView = view

            window.setFrame(frame, display: true)
            window.orderFrontRegardless()

            view.start(birdCount: count, duration: duration)

            windows.append(window)
            views.append(view)
        }

        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.55
            for w in windows { w.animator().alphaValue = 1 }
        }

        if Prefs.shared.soundEnabled {
            NSSound(named: NSSound.Name(Prefs.shared.soundName))?.play()
        }

        endTimer?.invalidate()
        endTimer = Timer.scheduledTimer(withTimeInterval: duration, repeats: false) {
            [weak self] _ in self?.hide()
        }
        RunLoop.main.add(endTimer!, forMode: .common)
    }

    func hide() {
        endTimer?.invalidate(); endTimer = nil
        guard isShowing else { return }

        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.45
            for w in windows { w.animator().alphaValue = 0 }
        }

        fadeTimer?.invalidate()
        fadeTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: false) {
            [weak self] _ in
            guard let self = self else { return }
            for v in self.views { v.stop() }
            for w in self.windows { w.orderOut(nil); w.close() }
            self.views.removeAll()
            self.windows.removeAll()
            self.onFinish?()
        }
        RunLoop.main.add(fadeTimer!, forMode: .common)
    }
}
