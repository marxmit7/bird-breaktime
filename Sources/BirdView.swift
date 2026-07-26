import AppKit

/// One animated bird. Positions are in view coordinates (origin bottom-left).
private final class Bird {
    var origin = CGPoint.zero        // position along the straight baseline
    var dir = CGVector(dx: 1, dy: 0) // unit direction of travel
    var speed: CGFloat = 180
    var scale: CGFloat = 1
    var wavePhase: CGFloat = 0
    var waveFreq: CGFloat = 1.2      // radians/sec of the up-down bob
    var waveAmp: CGFloat = 26
    var flapPhase: CGFloat = 0
    var flapSpeed: CGFloat = 9       // radians/sec
}

final class BirdView: NSView {
    var showMessage = true
    var duration: TimeInterval = 20

    private var birds: [Bird] = []
    private var timer: Timer?
    private var lastTick = CFAbsoluteTimeGetCurrent()
    private var startedAt = CFAbsoluteTimeGetCurrent()
    private var previousRects: [CGRect] = []
    private var lastShownSecond = -1

    private let bodyColor = Prefs.shared.birdColor
    // Derived palette, built once instead of per frame.
    private lazy var bodyCG   = bodyColor.cgColor
    private lazy var darkCG   = BirdView.blend(bodyColor, with: .black, amount: 0.35).cgColor
    private lazy var lightCG  = BirdView.blend(bodyColor, with: .white, amount: 0.14).cgColor
    private lazy var beakCG   = NSColor(srgbRed: 0.95, green: 0.62, blue: 0.18, alpha: 1).cgColor
    private lazy var shadowCG = NSColor.black.withAlphaComponent(0.28).cgColor
    private lazy var dimCG    = NSColor.black.withAlphaComponent(dim).cgColor

    private let dim = CGFloat(Prefs.shared.dimOpacity)
    private let baseScale = CGFloat(Prefs.shared.birdScale)
    private let baseSpeed = CGFloat(Prefs.shared.birdSpeed)
    private let message = Prefs.shared.message
    private let wantsCountdown = Prefs.shared.showCountdown

    override var isOpaque: Bool { false }
    override var acceptsFirstResponder: Bool { false }

    // MARK: - Lifecycle

    func start(birdCount: Int, duration: TimeInterval) {
        self.duration = duration
        startedAt = CFAbsoluteTimeGetCurrent()
        lastTick = startedAt
        birds = (0..<birdCount).map { _ in spawn(fromEdge: true) }
        let t = Timer(timeInterval: 1.0 / 60.0, target: self, selector: #selector(tick),
                      userInfo: nil, repeats: true)
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    deinit { timer?.invalidate() }

    // MARK: - Simulation

    private func spawn(fromEdge initial: Bool) -> Bird {
        let b = Bird()
        let w = max(bounds.width, 200)
        let h = max(bounds.height, 200)

        // Mostly horizontal travel with a gentle tilt, alternating direction.
        let goRight = Bool.random()
        let tilt = CGFloat.random(in: -0.22...0.22)
        let dx: CGFloat = goRight ? cos(tilt) : -cos(tilt)
        let dy: CGFloat = sin(tilt)
        b.dir = CGVector(dx: dx, dy: dy)

        b.speed = baseSpeed * CGFloat.random(in: 0.75...1.3)
        b.scale = baseScale * CGFloat.random(in: 0.7...1.25)
        b.waveAmp = CGFloat.random(in: 14...42) * b.scale
        b.waveFreq = CGFloat.random(in: 0.7...1.8)
        b.wavePhase = CGFloat.random(in: 0...(2 * .pi))
        b.flapSpeed = CGFloat.random(in: 7...12)
        b.flapPhase = CGFloat.random(in: 0...(2 * .pi))

        let y = CGFloat.random(in: h * 0.12...h * 0.88)
        if initial {
            // First appearance: scatter across the screen so it fills up fast.
            b.origin = CGPoint(x: CGFloat.random(in: -w * 0.2...w * 0.9), y: y)
        } else {
            b.origin = CGPoint(x: goRight ? -120 * b.scale : w + 120 * b.scale, y: y)
        }
        return b
    }

    @objc private func tick() {
        let now = CFAbsoluteTimeGetCurrent()
        let dt = CGFloat(min(0.1, now - lastTick))
        lastTick = now

        let margin: CGFloat = 200
        for (i, b) in birds.enumerated() {
            b.origin.x += b.dir.dx * b.speed * dt
            b.origin.y += b.dir.dy * b.speed * dt
            b.wavePhase += b.waveFreq * dt
            b.flapPhase += b.flapSpeed * dt

            let p = renderPoint(b)
            if p.x < -margin || p.x > bounds.width + margin ||
               p.y < -margin || p.y > bounds.height + margin {
                birds[i] = spawn(fromEdge: false)
            }
        }

        // Repaint only where the birds are (and were), rather than the whole
        // screen 60 times a second.
        for r in previousRects { setNeedsDisplay(r) }
        previousRects = birds.map(birdRect)
        for r in previousRects { setNeedsDisplay(r) }

        if showMessage {
            let elapsed = now - startedAt
            let second = Int(ceil(duration - elapsed))
            // Redraw the card while it fades in/out, and once per second for
            // the countdown.
            if second != lastShownSecond || elapsed < 0.8 || duration - elapsed < 1.2 {
                lastShownSecond = second
                setNeedsDisplay(messageDirtyRect())
            }
        }
    }

    private func birdRect(_ b: Bird) -> CGRect {
        let p = renderPoint(b)
        let r = 46 * b.scale
        return CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)
    }

    private func messageDirtyRect() -> CGRect {
        let w = min(bounds.width * 0.95, 1100)
        let h: CGFloat = 320
        return CGRect(x: (bounds.width - w) / 2, y: (bounds.height - h) / 2,
                      width: w, height: h)
    }

    private func renderPoint(_ b: Bird) -> CGPoint {
        let perp = CGVector(dx: -b.dir.dy, dy: b.dir.dx)
        let off = sin(b.wavePhase) * b.waveAmp
        return CGPoint(x: b.origin.x + perp.dx * off, y: b.origin.y + perp.dy * off)
    }

    // MARK: - Drawing

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }

        if dim > 0.001 {
            ctx.setFillColor(dimCG)
            ctx.fill(bounds)
        }

        for b in birds where birdRect(b).intersects(dirtyRect) {
            drawBird(b, in: ctx)
        }

        if showMessage { drawMessage(in: ctx) }
    }

    private func drawBird(_ b: Bird, in ctx: CGContext) {
        let p = renderPoint(b)
        // Angle of travel plus a little banking from the sine wave.
        let bank = cos(b.wavePhase) * 0.22
        let angle = atan2(b.dir.dy, b.dir.dx) + bank

        ctx.saveGState()
        ctx.translateBy(x: p.x, y: p.y)
        ctx.rotate(by: angle)
        // Keep the bird upright when flying leftwards instead of belly-up.
        if cos(angle) < 0 { ctx.scaleBy(x: 1, y: -1) }
        ctx.scaleBy(x: b.scale, y: b.scale)

        let flap = sin(b.flapPhase)            // -1 ... 1

        ctx.setShadow(offset: .zero, blur: 6, color: shadowCG)

        // Far wing (behind the body, flaps out of phase).
        ctx.setFillColor(darkCG)
        ctx.addPath(wingPath(tipOffset: -flap * 10, spread: 0.85))
        ctx.fillPath()

        // Forked tail.
        ctx.setFillColor(darkCG)
        let tail = CGMutablePath()
        tail.move(to: CGPoint(x: -10, y: 2))
        tail.addLine(to: CGPoint(x: -25, y: 7))
        tail.addLine(to: CGPoint(x: -22, y: 0.5))
        tail.addLine(to: CGPoint(x: -25, y: -5))
        tail.addLine(to: CGPoint(x: -10, y: -2))
        tail.closeSubpath()
        ctx.addPath(tail)
        ctx.fillPath()

        // Body.
        ctx.setFillColor(bodyCG)
        ctx.fillEllipse(in: CGRect(x: -14, y: -7, width: 28, height: 14))

        // Head.
        ctx.fillEllipse(in: CGRect(x: 9, y: -1.5, width: 13, height: 13))

        // Beak.
        ctx.setShadow(offset: .zero, blur: 0, color: nil)
        ctx.setFillColor(beakCG)
        let bk = CGMutablePath()
        bk.move(to: CGPoint(x: 20, y: 6.2))
        bk.addLine(to: CGPoint(x: 27, y: 4.2))
        bk.addLine(to: CGPoint(x: 20, y: 2.4))
        bk.closeSubpath()
        ctx.addPath(bk)
        ctx.fillPath()

        // Eye.
        ctx.setFillColor(NSColor.white.cgColor)
        ctx.fillEllipse(in: CGRect(x: 15.6, y: 5.2, width: 4.4, height: 4.4))
        ctx.setFillColor(NSColor.black.cgColor)
        ctx.fillEllipse(in: CGRect(x: 17.0, y: 6.4, width: 2.0, height: 2.0))

        // Near wing.
        ctx.setShadow(offset: .zero, blur: 6, color: shadowCG)
        ctx.setFillColor(lightCG)
        ctx.addPath(wingPath(tipOffset: flap * 14, spread: 1.0))
        ctx.fillPath()

        ctx.restoreGState()
    }

    /// A swept wing blade rooted along the back. The tip rises and sweeps
    /// backwards as `tipOffset` grows, which is what reads as "flapping".
    private func wingPath(tipOffset off: CGFloat, spread s: CGFloat) -> CGPath {
        let tx = (-3 - abs(off) * 0.30) * s
        let tipA = CGPoint(x: tx + 1.5 * s, y: 2 + off)
        let tipB = CGPoint(x: tx - 1.5 * s, y: 2 + off * 0.95)
        let p = CGMutablePath()
        p.move(to: CGPoint(x: 8 * s, y: 2))
        p.addQuadCurve(to: tipA, control: CGPoint(x: 7.5 * s, y: 2 + off * 0.85))
        p.addQuadCurve(to: tipB, control: CGPoint(x: tx, y: 2.5 + off * 1.06))
        p.addQuadCurve(to: CGPoint(x: -9 * s, y: 0),
                       control: CGPoint(x: tx - 4 * s, y: 2 + off * 0.45))
        p.closeSubpath()
        return p
    }

    private static func blend(_ a: NSColor, with b: NSColor, amount: CGFloat) -> NSColor {
        let x = a.usingColorSpace(.sRGB) ?? a
        let y = b.usingColorSpace(.sRGB) ?? b
        return NSColor(srgbRed: x.redComponent + (y.redComponent - x.redComponent) * amount,
                       green: x.greenComponent + (y.greenComponent - x.greenComponent) * amount,
                       blue: x.blueComponent + (y.blueComponent - x.blueComponent) * amount,
                       alpha: 1)
    }

    // MARK: - Message card

    private func drawMessage(in ctx: CGContext) {
        let elapsed = CFAbsoluteTimeGetCurrent() - startedAt
        let remaining = max(0, duration - elapsed)

        // Fade the card in at the start and out at the end.
        var alpha: CGFloat = 1
        if elapsed < 0.7 { alpha = CGFloat(elapsed / 0.7) }
        if remaining < 1.0 { alpha = min(alpha, CGFloat(remaining / 1.0)) }
        alpha = max(0, min(1, alpha))
        if alpha <= 0.01 || message.isEmpty { return }

        let title = NSMutableAttributedString(
            string: message,
            attributes: [
                .font: NSFont.systemFont(ofSize: 34, weight: .semibold),
                .foregroundColor: NSColor.white.withAlphaComponent(alpha),
            ])
        let para = NSMutableParagraphStyle()
        para.alignment = .center
        para.lineBreakMode = .byWordWrapping
        title.addAttribute(.paragraphStyle, value: para,
                           range: NSRange(location: 0, length: title.length))

        let maxWidth = min(bounds.width * 0.7, 820)
        var textSize = title.boundingRect(
            with: NSSize(width: maxWidth, height: 400),
            options: [.usesLineFragmentOrigin, .usesFontLeading]).size
        textSize.width = ceil(textSize.width)
        textSize.height = ceil(textSize.height)

        var sub: NSAttributedString?
        if wantsCountdown {
            sub = NSAttributedString(
                string: "\(Int(ceil(remaining)))s",
                attributes: [
                    .font: NSFont.monospacedDigitSystemFont(ofSize: 17, weight: .medium),
                    .foregroundColor: NSColor.white.withAlphaComponent(alpha * 0.65),
                    .paragraphStyle: para,
                ])
        }
        let subHeight: CGFloat = sub == nil ? 0 : 26

        let padX: CGFloat = 40, padY: CGFloat = 30
        let cardW = textSize.width + padX * 2
        let cardH = textSize.height + subHeight + padY * 2
        let card = CGRect(x: (bounds.width - cardW) / 2,
                          y: (bounds.height - cardH) / 2,
                          width: cardW, height: cardH)

        ctx.saveGState()
        let bg = CGPath(roundedRect: card, cornerWidth: 22, cornerHeight: 22, transform: nil)
        ctx.setShadow(offset: CGSize(width: 0, height: -4), blur: 24,
                      color: NSColor.black.withAlphaComponent(0.35 * alpha).cgColor)
        ctx.setFillColor(NSColor.black.withAlphaComponent(0.72 * alpha).cgColor)
        ctx.addPath(bg)
        ctx.fillPath()
        ctx.setShadow(offset: .zero, blur: 0, color: nil)
        ctx.setLineWidth(1)
        ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.14 * alpha).cgColor)
        ctx.addPath(bg)
        ctx.strokePath()
        ctx.restoreGState()

        let textRect = NSRect(x: card.minX + padX,
                              y: card.minY + padY + subHeight,
                              width: textSize.width,
                              height: textSize.height)
        title.draw(with: textRect, options: [.usesLineFragmentOrigin, .usesFontLeading])

        if let sub = sub {
            let r = NSRect(x: card.minX + padX, y: card.minY + padY - 4,
                           width: textSize.width, height: 22)
            sub.draw(with: r, options: [.usesLineFragmentOrigin, .usesFontLeading])
        }
    }
}
