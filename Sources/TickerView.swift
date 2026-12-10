// The scrolling ticker itself: text, icons and every animation.

import Cocoa
import IOKit.ps

let touchBarTickerWidth: CGFloat = 912     // everything to the right of Exit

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

func loop(_ keyPath: String, from: Any, to: Any, duration: Double, bounce: Bool = false, delay: Double = 0) -> CABasicAnimation {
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

func frames(_ keyPath: String, _ values: [Any], at times: [NSNumber], duration: Double) -> CAKeyframeAnimation {
    let animation = CAKeyframeAnimation(keyPath: keyPath)
    animation.values = values
    animation.keyTimes = times
    animation.duration = duration
    animation.repeatCount = .infinity
    animation.isRemovedOnCompletion = false
    return animation
}

func setSymbol(_ name: String, size: CGFloat, on layer: CALayer, color: NSColor = .black) {
    // Older macOS versions call the battery icons "battery.100" instead of "battery.100percent".
    guard let image = (NSImage(systemSymbolName: name, accessibilityDescription: nil)
            ?? NSImage(systemSymbolName: name.replacingOccurrences(of: "percent", with: ""), accessibilityDescription: nil))?
        .withSymbolConfiguration(NSImage.SymbolConfiguration(pointSize: size, weight: .bold)
            .applying(.init(paletteColors: [color]))) else { return }
    layer.contents = image.layerContents(forContentsScale: 2)
    layer.contentsScale = 2
    layer.bounds = CGRect(origin: .zero, size: image.size)
}

func symbolLayer(_ name: String, size: CGFloat, color: NSColor = .black) -> CALayer {
    let layer = CALayer()
    setSymbol(name, size: size, on: layer, color: color)
    return layer
}

private func styled(_ text: String, _ font: NSFont) -> NSAttributedString {
    NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: NSColor.white, .kern: 0.4])
}

private func textLayer(_ text: String, _ font: NSFont, reserving widest: String? = nil) -> CATextLayer {
    let layer = CATextLayer()
    layer.string = styled(text, font)
    layer.contentsScale = 2
    let size = styled(widest ?? text, font).size()
    layer.bounds = CGRect(x: 0, y: 0, width: ceil(size.width) + 12, height: ceil(size.height))
    return layer
}

func dotLayer(_ diameter: CGFloat, color: NSColor = .white) -> CALayer {
    let dot = CALayer()
    dot.bounds = CGRect(x: 0, y: 0, width: diameter, height: diameter)
    dot.cornerRadius = diameter / 2
    dot.backgroundColor = color.cgColor
    return dot
}

// MARK: - Ticker

/// A news-style ticker: your headlines scrolling forever from right to left, dressed in a theme. Tap it for a burst of speed and sparks.
final class TickerView: NSView {
    private let settings: TickerSettings
    private let width: CGFloat
    private let startLine: Int?          // the line to show first, instead of the slide-in
    private var lineStarts: [CGFloat] = []
    private let barHeight: CGFloat = 30
    private let stageX: CGFloat = 46
    private var stageWidth: CGFloat { width - stageX }

    private let stage = CALayer()            // clips and fades the scrolling area
    private let light = CAGradientLayer()    // the text colour, with a moving bright band
    private let belt = CAReplicatorLayer()   // repeats the headlines side by side
    private let strip = CALayer()            // one full set of headlines
    private var stripWidth: CGFloat = 0

    private let font: NSFont
    private let clock: CATextLayer
    private let batteryIcon = symbolLayer("battery.100percent", size: 15)
    private let batteryText: CATextLayer
    private var color: NSColor { settings.usesColor ? settings.theme.tint : .white }
    private lazy var art = ThemeArt(theme: settings.theme) { [weak self] layer, animation in
        guard let self, self.settings.effects else { return }
        self.motions.append((layer, animation))
    }

    /// Every endless animation, so they can all be restarted when the bar reappears.
    private var motions: [(layer: CALayer, animation: CAAnimation)] = []
    private var refreshTimer: Timer?
    private var boosted = false

    init(settings: TickerSettings, width: CGFloat = touchBarTickerWidth, startLine: Int? = nil) {
        self.settings = settings
        self.width = width
        self.startLine = startLine
        font = settings.theme.font
        clock = textLayer(currentTimeText(), font, reserving: "Wed 30 Nov · 12:00 AM")
        batteryText = textLayer("–", font, reserving: "100%")
        super.init(frame: NSRect(x: 0, y: 0, width: width, height: 30))
        wantsLayer = true
        layer?.backgroundColor = NSColor(white: 0.13, alpha: 1).cgColor
        layer?.cornerRadius = 8
        layer?.masksToBounds = true
        widthAnchor.constraint(equalToConstant: width).isActive = true

        if let layer { art.addCorner(to: layer, color: color) }
        buildStrip()
        buildStage()
        refreshLiveValues()

        let tap = NSClickGestureRecognizer(target: self, action: #selector(boost))
        tap.allowedTouchTypes = .direct   // fingers on the Touch Bar; mouse clicks work in the preview
        addGestureRecognizer(tap)
        DistributedNotificationCenter.default().addObserver(
            self, selector: #selector(boost), name: Signal.boost, object: nil)
    }

    required init?(coder: NSCoder) { nil }

    // MARK: Building

    private func buildStrip() {
        var x: CGFloat = 0
        func place(_ item: CALayer, gapAfter: CGFloat) {
            item.position = CGPoint(x: x + item.bounds.width / 2, y: barHeight / 2)
            strip.addSublayer(item)
            x += item.bounds.width + gapAfter
        }
        func icon(_ layer: CALayer) {
            place(layer, gapAfter: 10)
            guard settings.effects else { return }
            motions.append((layer, loop("transform.scale", from: 0.86, to: 1.14, duration: 0.7, bounce: true, delay: Double(x / 400))))
        }
        func separator() {
            place(art.separator(), gapAfter: 28)
        }

        if let leader = art.leader() { place(leader, gapAfter: 12) }
        for (index, line) in settings.visibleLines.enumerated() {
            lineStarts.append(index == 0 ? 0 : x)
            icon(symbolLayer(line.icon, size: 15))
            // Classic gives each line its own extra: a wave, thinking dots, or a tiny workflow.
            let classic = settings.effects && settings.theme == .classic
            if index == 0, settings.effects, settings.theme != .hacker, settings.theme != .race {
                place(wavingText(line.text), gapAfter: 22)
            } else {
                place(textLayer(line.text, font), gapAfter: classic ? 4 : 16)
            }
            if classic, index == 1 { place(thinkingDots(), gapAfter: 28) }
            if classic, index == 2 { place(workflow(), gapAfter: 28) }
            separator()
        }
        if settings.showClock {
            icon(symbolLayer("clock.fill", size: 15))
            clock.alignmentMode = .center
            place(clock, gapAfter: 20)
            separator()
        }
        if settings.showBattery, batteryStatus() != nil {
            icon(batteryIcon)
            place(batteryText, gapAfter: 16)
            separator()
        }

        stripWidth = x
        strip.frame = CGRect(x: 0, y: 0, width: stripWidth, height: barHeight)
    }

    /// Each letter rides a wave that travels through the word.
    private func wavingText(_ text: String) -> CALayer {
        // Joined scripts such as Urdu and Arabic must be drawn whole, or the letters come apart.
        guard text.unicodeScalars.allSatisfy({ $0.value < 0x0590 }) else { return textLayer(text, font) }
        let word = CALayer()
        let whole = styled(text, font)
        word.bounds = CGRect(x: 0, y: 0, width: ceil(whole.size().width), height: ceil(whole.size().height))
        for (index, character) in text.enumerated() {
            let before = styled(String(text.prefix(index)), font).size().width
            let letter = textLayer(String(character), font)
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

        if settings.effects { art.addBackdrop(behind: stage, width: stageWidth, color: color) }

        let copies = Int(ceil(stageWidth / stripWidth)) + 2
        belt.anchorPoint = .zero
        belt.bounds = CGRect(x: 0, y: 0, width: stripWidth * CGFloat(copies), height: barHeight)
        belt.position = .zero
        belt.instanceCount = copies
        belt.instanceTransform = CATransform3DMakeTranslation(stripWidth, 0, 0)
        belt.addSublayer(strip)
        motions.append((belt, loop("position.x", from: 0, to: -stripWidth, duration: Double(stripWidth / CGFloat(settings.speed)))))

        // White text with a soft shine, or the theme's colour when that's switched on.
        let base = (settings.usesColor ? color : NSColor(white: 0.78, alpha: 1)).cgColor
        light.frame = stage.bounds
        light.startPoint = CGPoint(x: 0, y: 0.5)
        light.endPoint = CGPoint(x: 1, y: 0.5)
        light.colors = [base, NSColor.white.cgColor, base]
        light.locations = [-0.4, -0.2, 0]
        light.mask = belt
        stage.addSublayer(light)
        motions.append((light, loop("locations", from: [-0.4, -0.2, 0], to: [1.0, 1.2, 1.4], duration: 3.6)))

        if settings.effects { art.addVisitor(to: stage, width: stageWidth, color: color) }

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

    // MARK: Running

    /// Runs every time the bar appears, including after Exit and 👤.
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        refreshTimer?.invalidate()
        refreshTimer = nil
        guard window != nil else { return }

        for (index, motion) in motions.enumerated() { motion.layer.add(motion.animation, forKey: "motion\(index)") }

        if let startLine, !lineStarts.isEmpty {
            let first = lineStarts[min(startLine, lineStarts.count - 1)]
            let scroll = loop("position.x", from: 0, to: -stripWidth, duration: Double(stripWidth / CGFloat(settings.speed)),
                              delay: Double(max(0, first - 30) / CGFloat(settings.speed)))
            belt.removeAllAnimations()
            belt.add(scroll, forKey: "scroll")
            return startLiveValues()
        }

        // Slide in from the right on top of the scrolling.
        let entrance = CABasicAnimation(keyPath: "position.x")
        entrance.fromValue = width
        entrance.toValue = 0
        entrance.duration = 1.4
        entrance.isAdditive = true
        entrance.timingFunction = CAMediaTimingFunction(controlPoints: 0.16, 1, 0.3, 1)
        belt.add(entrance, forKey: "entrance")
        startLiveValues()
    }

    private func startLiveValues() {
        refreshLiveValues()
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in self?.refreshLiveValues() }
    }

    private func refreshLiveValues() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        clock.string = styled(currentTimeText(), font)
        if let battery = batteryStatus() {
            batteryText.string = styled("\(battery.percent)%", font)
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
            let spark = dotLayer(CGFloat(2 + index % 3), color: color)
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
        super.init(frame: NSRect(x: 0, y: 0, width: touchBarTickerWidth, height: 30))
        widthAnchor.constraint(equalToConstant: touchBarTickerWidth).isActive = true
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
