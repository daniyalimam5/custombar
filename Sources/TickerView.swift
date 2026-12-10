// The scrolling ticker itself: text, icons and every animation.

import Cocoa
import IOKit.ps

private let textFont = NSFont.monospacedDigitSystemFont(ofSize: 16, weight: .medium)
let tickerWidth: CGFloat = 912     // everything to the right of Exit

// MARK: - Live values

private func currentTimeText() -> String {
    let format = DateFormatter()
    format.dateFormat = "EEE d MMM · h:mm a"
    return format.string(from: Date())
}

private func batteryStatus() -> (percent: Int, charging: Bool)? {
    guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
          let sources = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] else { return nil }
    for source in sources {
        guard let details = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String: Any],
              let current = details[kIOPSCurrentCapacityKey] as? Int,
              let full = details[kIOPSMaxCapacityKey] as? Int, full > 0 else { continue }
        return (current * 100 / full, details[kIOPSPowerSourceStateKey] as? String == kIOPSACPowerValue)
    }
    return nil
}

// MARK: - Animation helpers

private func loop(_ keyPath: String, from: Any, to: Any, duration: Double, bounce: Bool = false, delay: Double = 0) -> CABasicAnimation {
    let animation = CABasicAnimation(keyPath: keyPath)
    animation.fromValue = from
    animation.toValue = to
    animation.duration = duration
    animation.autoreverses = bounce
    animation.repeatCount = .infinity
    animation.timeOffset = delay
    animation.isRemovedOnCompletion = false
    animation.timingFunction = CAMediaTimingFunction(name: bounce ? .easeInEaseOut : .linear)
    return animation
}

private func frames(_ keyPath: String, _ values: [Any], at times: [NSNumber], duration: Double) -> CAKeyframeAnimation {
    let animation = CAKeyframeAnimation(keyPath: keyPath)
    animation.values = values
    animation.keyTimes = times
    animation.duration = duration
    animation.repeatCount = .infinity
    animation.isRemovedOnCompletion = false
    return animation
}

private func setSymbol(_ name: String, size: CGFloat, on layer: CALayer, color: NSColor = .black) {
    // Older macOS versions call the battery icons "battery.100" instead of "battery.100percent".
    guard let image = (NSImage(systemSymbolName: name, accessibilityDescription: nil)
            ?? NSImage(systemSymbolName: name.replacingOccurrences(of: "percent", with: ""), accessibilityDescription: nil))?
        .withSymbolConfiguration(NSImage.SymbolConfiguration(pointSize: size, weight: .bold)
            .applying(.init(paletteColors: [color]))) else { return }
    layer.contents = image.layerContents(forContentsScale: 2)
    layer.contentsScale = 2
    layer.bounds = CGRect(origin: .zero, size: image.size)
}

private func symbolLayer(_ name: String, size: CGFloat, color: NSColor = .black) -> CALayer {
    let layer = CALayer()
    setSymbol(name, size: size, on: layer, color: color)
    return layer
}

private func styled(_ text: String) -> NSAttributedString {
    NSAttributedString(string: text, attributes: [.font: textFont, .foregroundColor: NSColor.white, .kern: 0.4])
}

private func textLayer(_ text: String, reserving widest: String? = nil) -> CATextLayer {
    let layer = CATextLayer()
    layer.string = styled(text)
    layer.contentsScale = 2
    let size = styled(widest ?? text).size()
    layer.bounds = CGRect(x: 0, y: 0, width: ceil(size.width) + 12, height: ceil(size.height))
    return layer
}

private func dotLayer(_ diameter: CGFloat, color: NSColor = .white) -> CALayer {
    let dot = CALayer()
    dot.bounds = CGRect(x: 0, y: 0, width: diameter, height: diameter)
    dot.cornerRadius = diameter / 2
    dot.backgroundColor = color.cgColor
    return dot
}

// MARK: - Ticker

/// A news-style ticker: equalizer bars on the left, then your headlines scrolling forever
/// from right to left. Tap it for a burst of speed and sparks.
final class TickerView: NSView {
    private let settings: TickerSettings
    private let barHeight: CGFloat = 30
    private let stageX: CGFloat = 46
    private var stageWidth: CGFloat { tickerWidth - stageX }

    private let stage = CALayer()            // clips and fades the scrolling area
    private let light = CAGradientLayer()    // the text colour, with a moving bright band
    private let belt = CAReplicatorLayer()   // repeats the headlines side by side
    private let strip = CALayer()            // one full set of headlines
    private var stripWidth: CGFloat = 0

    private let clock = textLayer(currentTimeText(), reserving: "Wed 30 Nov · 12:00 AM")
    private let batteryIcon = symbolLayer("battery.100percent", size: 15)
    private let batteryText = textLayer("–", reserving: "100%")
    private let plane = CALayer()

    /// Every endless animation, so they can all be restarted when the bar reappears.
    private var motions: [(layer: CALayer, animation: CAAnimation)] = []
    private var refreshTimer: Timer?
    private var boosted = false

    init(settings: TickerSettings) {
        self.settings = settings
        super.init(frame: NSRect(x: 0, y: 0, width: tickerWidth, height: 30))
        wantsLayer = true
        layer?.backgroundColor = NSColor(white: 0.13, alpha: 1).cgColor
        layer?.cornerRadius = 8
        layer?.masksToBounds = true
        widthAnchor.constraint(equalToConstant: tickerWidth).isActive = true

        buildEqualizer()
        buildStrip()
        buildStage()
        refreshLiveValues()

        let tap = NSClickGestureRecognizer(target: self, action: #selector(boost))
        tap.allowedTouchTypes = .direct
        addGestureRecognizer(tap)
        DistributedNotificationCenter.default().addObserver(
            self, selector: #selector(boost), name: Signal.boost, object: nil)
    }

    required init?(coder: NSCoder) { nil }

    // MARK: Building

    private func buildEqualizer() {
        for index in 0..<4 {
            let bar = CALayer()
            bar.backgroundColor = NSColor.white.cgColor
            bar.cornerRadius = 1.5
            bar.bounds = CGRect(x: 0, y: 0, width: 3, height: 16)
            bar.position = CGPoint(x: 15 + CGFloat(index) * 6, y: barHeight / 2)
            layer?.addSublayer(bar)
            motions.append((bar, loop("transform.scale.y", from: 0.25, to: 1.0, duration: [0.42, 0.58, 0.36, 0.50][index],
                                      bounce: true, delay: Double(index) * 0.17)))
        }
    }

    private func buildStrip() {
        var x: CGFloat = 0
        func place(_ item: CALayer, gapAfter: CGFloat) {
            item.position = CGPoint(x: x + item.bounds.width / 2, y: barHeight / 2)
            strip.addSublayer(item)
            x += item.bounds.width + gapAfter
        }
        func icon(_ layer: CALayer) {
            place(layer, gapAfter: 10)
            motions.append((layer, loop("transform.scale", from: 0.86, to: 1.14, duration: 0.7, bounce: true, delay: Double(x / 400))))
        }
        func sparkle() {
            let star = symbolLayer("sparkle", size: 11)
            place(star, gapAfter: 28)
            motions.append((star, loop("transform.rotation.z", from: 0, to: -CGFloat.pi * 2, duration: 4)))
        }

        // Each line gets its own extra: a wave, thinking dots, or a tiny workflow.
        for (index, line) in settings.visibleLines.enumerated() {
            icon(symbolLayer(line.icon, size: 15))
            switch index % 3 {
            case 0:
                place(wavingText(line.text), gapAfter: 22)
            case 1:
                place(textLayer(line.text), gapAfter: 2)
                place(thinkingDots(), gapAfter: 28)
            default:
                place(textLayer(line.text), gapAfter: 6)
                place(workflow(), gapAfter: 28)
            }
            sparkle()
        }
        if settings.showClock {
            icon(symbolLayer("clock.fill", size: 15))
            clock.alignmentMode = .center
            place(clock, gapAfter: 20)
            sparkle()
        }
        if settings.showBattery, batteryStatus() != nil {
            icon(batteryIcon)
            place(batteryText, gapAfter: 16)
            sparkle()
        }

        stripWidth = x
        strip.frame = CGRect(x: 0, y: 0, width: stripWidth, height: barHeight)
    }

    /// Each letter rides a wave that travels through the word.
    private func wavingText(_ text: String) -> CALayer {
        // Joined scripts such as Urdu and Arabic must be drawn whole, or the letters come apart.
        guard text.unicodeScalars.allSatisfy({ $0.value < 0x0590 }) else { return textLayer(text) }
        let word = CALayer()
        let whole = styled(text)
        word.bounds = CGRect(x: 0, y: 0, width: ceil(whole.size().width), height: ceil(whole.size().height))
        for (index, character) in text.enumerated() {
            let before = styled(String(text.prefix(index))).size().width
            let letter = textLayer(String(character))
            letter.anchorPoint = .zero
            letter.position = CGPoint(x: index == 0 ? 0 : before, y: 0)
            word.addSublayer(letter)
            let wave = frames("transform.translation.y", [0, 4, -1, 0, 0], at: [0, 0.10, 0.20, 0.28, 1], duration: 2.6)
            wave.timeOffset = 2.6 - Double(index) * 0.07
            wave.calculationMode = .cubic
            motions.append((letter, wave))
        }
        return word
    }

    /// Three dots that hop like an AI that is thinking.
    private func thinkingDots() -> CALayer {
        let holder = CALayer()
        holder.bounds = CGRect(x: 0, y: 0, width: 24, height: 14)
        for index in 0..<3 {
            let dot = dotLayer(5)
            dot.position = CGPoint(x: 4 + CGFloat(index) * 8, y: 4)
            holder.addSublayer(dot)
            let hop = frames("transform.translation.y", [0, 6, 0, 0], at: [0, 0.18, 0.36, 1], duration: 1.2)
            hop.timeOffset = 1.2 - Double(index) * 0.16
            motions.append((dot, hop))
        }
        return holder
    }

    /// A tiny automation: nodes joined by lines, with a signal running through them.
    private func workflow() -> CALayer {
        let holder = CALayer()
        holder.bounds = CGRect(x: 0, y: 0, width: 84, height: 24)
        let points = [CGPoint(x: 6, y: 12), CGPoint(x: 30, y: 18), CGPoint(x: 54, y: 6), CGPoint(x: 78, y: 12)]
        let path = CGMutablePath()
        path.addLines(between: points)
        let wire = CAShapeLayer()
        wire.path = path
        wire.strokeColor = NSColor.white.withAlphaComponent(0.4).cgColor
        wire.fillColor = nil
        wire.lineWidth = 1.5
        holder.addSublayer(wire)

        for (index, point) in points.enumerated() {
            let node = dotLayer(8)
            node.position = point
            holder.addSublayer(node)
            let hit = 0.02 + Double(index) * 0.22
            motions.append((node, frames("transform.scale", [1, 1, 1.5, 1, 1],
                                         at: [0, NSNumber(value: hit), NSNumber(value: hit + 0.06), NSNumber(value: hit + 0.18), 1],
                                         duration: 2.2)))
        }
        let signal = dotLayer(5)
        signal.position = points[0]
        holder.addSublayer(signal)
        let run = CAKeyframeAnimation(keyPath: "position")
        run.path = path
        run.calculationMode = .paced
        run.duration = 2.2 * 0.72
        let group = CAAnimationGroup()
        group.animations = [run]
        group.duration = 2.2
        group.repeatCount = .infinity
        group.isRemovedOnCompletion = false
        motions.append((signal, group))
        return holder
    }

    private func buildStage() {
        stage.frame = CGRect(x: stageX, y: 0, width: stageWidth, height: barHeight)

        // Faint stars drifting slowly behind the text.
        for index in 0..<(settings.showExtras ? 16 : 0) {
            let star = dotLayer(index % 3 == 0 ? 2.5 : 1.5)
            star.position = CGPoint(x: -10, y: CGFloat(4 + (index * 11) % 23))
            star.opacity = 0.35
            stage.addSublayer(star)
            let drift = 16 + Double((index * 7) % 13)
            motions.append((star, loop("position.x", from: stageWidth + 10, to: -10, duration: drift,
                                       delay: drift * Double(index) / 16)))
            motions.append((star, loop("opacity", from: 0.10, to: 0.55, duration: 0.8 + Double(index % 5) * 0.3, bounce: true)))
        }

        let copies = Int(ceil(stageWidth / stripWidth)) + 2
        belt.anchorPoint = .zero
        belt.bounds = CGRect(x: 0, y: 0, width: stripWidth * CGFloat(copies), height: barHeight)
        belt.position = .zero
        belt.instanceCount = copies
        belt.instanceTransform = CATransform3DMakeTranslation(stripWidth, 0, 0)
        belt.addSublayer(strip)
        motions.append((belt, loop("position.x", from: 0, to: -stripWidth, duration: Double(stripWidth / CGFloat(settings.speed)))))

        let base = NSColor(white: 0.78, alpha: 1).cgColor
        light.frame = stage.bounds
        light.startPoint = CGPoint(x: 0, y: 0.5)
        light.endPoint = CGPoint(x: 1, y: 0.5)
        light.colors = [base, NSColor.white.cgColor, base]
        light.locations = [-0.4, -0.2, 0]
        light.mask = belt
        stage.addSublayer(light)
        motions.append((light, loop("locations", from: [-0.4, -0.2, 0], to: [1.0, 1.2, 1.4], duration: 3.6)))

        if settings.showExtras { buildPlane() }

        // Headlines fade in on the right and fade out on the left.
        let edges = CAGradientLayer()
        edges.frame = stage.bounds
        edges.startPoint = CGPoint(x: 0, y: 0.5)
        edges.endPoint = CGPoint(x: 1, y: 0.5)
        edges.colors = [NSColor.clear.cgColor, NSColor.white.cgColor, NSColor.white.cgColor, NSColor.clear.cgColor]
        edges.locations = [0, 0.06, 0.94, 1]
        stage.mask = edges
        layer?.addSublayer(stage)
    }

    /// A paper plane with a light trail that crosses the bar every 12 seconds.
    private func buildPlane() {
        plane.bounds = CGRect(x: 0, y: 0, width: 130, height: 20)
        plane.position = CGPoint(x: -140, y: barHeight / 2)
        let trail = CAGradientLayer()
        trail.frame = CGRect(x: 0, y: 9, width: 108, height: 2)
        trail.startPoint = CGPoint(x: 0, y: 0.5)
        trail.endPoint = CGPoint(x: 1, y: 0.5)
        trail.colors = [NSColor.clear.cgColor, NSColor.white.cgColor]
        plane.addSublayer(trail)
        let body = symbolLayer("paperplane.fill", size: 14, color: .white)
        body.position = CGPoint(x: 118, y: 10)
        body.setAffineTransform(CGAffineTransform(rotationAngle: -.pi / 4))
        plane.addSublayer(body)
        stage.addSublayer(plane)
        motions.append((plane, frames("position.x", [-140, -140, stageWidth + 140, stageWidth + 140], at: [0, 0.3, 0.48, 1], duration: 12)))
        motions.append((plane, frames("position.y", [10, 10, 20, 9, 17, 17], at: [0, 0.3, 0.36, 0.42, 0.48, 1], duration: 12)))
    }

    // MARK: Running

    /// Runs every time the bar appears, including after Exit and 👤.
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        refreshTimer?.invalidate()
        refreshTimer = nil
        guard window != nil else { return }

        for (index, motion) in motions.enumerated() { motion.layer.add(motion.animation, forKey: "motion\(index)") }

        // Slide in from the right on top of the scrolling.
        let entrance = CABasicAnimation(keyPath: "position.x")
        entrance.fromValue = tickerWidth
        entrance.toValue = 0
        entrance.duration = 1.4
        entrance.isAdditive = true
        entrance.timingFunction = CAMediaTimingFunction(controlPoints: 0.16, 1, 0.3, 1)
        belt.add(entrance, forKey: "entrance")

        refreshLiveValues()
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in self?.refreshLiveValues() }
    }

    private func refreshLiveValues() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        clock.string = styled(currentTimeText())
        if let battery = batteryStatus() {
            batteryText.string = styled("\(battery.percent)%")
            let level = battery.percent > 87 ? 100 : battery.percent > 62 ? 75 : battery.percent > 37 ? 50 : battery.percent > 12 ? 25 : 0
            setSymbol(battery.charging ? "battery.100percent.bolt" : "battery.\(level)percent", size: 15, on: batteryIcon)
        }
        CATransaction.commit()
    }

    /// Tap: the text races for a moment and sparks fly out.
    @objc private func boost() {
        guard !boosted, window != nil else { return }
        boosted = true
        setBeltSpeed(5)
        burst()
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in
            self?.setBeltSpeed(1)
            self?.boosted = false
        }
    }

    /// Changes speed without making the text jump.
    private func setBeltSpeed(_ speed: Float) {
        let now = CACurrentMediaTime()
        let parent = belt.superlayer?.convertTime(now, from: nil) ?? now
        let local = belt.convertTime(now, from: nil)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        belt.timeOffset = local
        belt.beginTime = parent
        belt.speed = speed
        CATransaction.commit()
    }

    private func burst() {
        let center = CGPoint(x: stageWidth / 2, y: barHeight / 2)
        for index in 0..<28 {
            let spark = dotLayer(CGFloat(2 + index % 3))
            spark.position = center
            spark.opacity = 0
            stage.addSublayer(spark)
            let side: CGFloat = index % 2 == 0 ? 1 : -1
            let fly = CABasicAnimation(keyPath: "position")
            fly.fromValue = NSValue(point: center)
            fly.toValue = NSValue(point: CGPoint(x: center.x + side * .random(in: 60...420), y: .random(in: 2...28)))
            let fade = CABasicAnimation(keyPath: "opacity")
            fade.fromValue = 1
            fade.toValue = 0
            let group = CAAnimationGroup()
            group.animations = [fly, fade]
            group.duration = .random(in: 0.7...1.2)
            group.timingFunction = CAMediaTimingFunction(name: .easeOut)
            spark.add(group, forKey: "spark")
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.3) { spark.removeFromSuperlayer() }
        }
    }
}

/// Holds the ticker inside the Touch Bar so it can be swapped when settings change.
final class TickerHost: NSView {
    init() {
        super.init(frame: NSRect(x: 0, y: 0, width: tickerWidth, height: 30))
        widthAnchor.constraint(equalToConstant: tickerWidth).isActive = true
        reload()
    }

    required init?(coder: NSCoder) { nil }

    func reload() {
        subviews.forEach { $0.removeFromSuperview() }
        let ticker = TickerView(settings: .load())
        ticker.frame = bounds
        ticker.autoresizingMask = [.height]
        addSubview(ticker)
    }
}
