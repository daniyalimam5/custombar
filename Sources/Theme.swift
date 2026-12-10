// The themes: what each one is called, and everything it draws and moves.
//
// To add one: add a case to TickerTheme, fill in its details, then give it a leader (pulls the
// text along), a separator (between lines), a corner (far left) and a backdrop in ThemeArt.

import Cocoa

enum TickerTheme: String, CaseIterable {
    case classic, space, race, capybara, ocean, hacker, cat, snow

    var title: String {
        switch self {
        case .race: return "Race car"
        default: return rawValue.capitalized
        }
    }

    var symbol: String {
        switch self {
        case .classic: return "sparkles"
        case .space: return "moon.stars.fill"
        case .race: return "flag.checkered"
        case .capybara: return "pawprint.fill"
        case .ocean: return "fish.fill"
        case .hacker: return "terminal.fill"
        case .cat: return "cat.fill"
        case .snow: return "snowflake"
        }
    }

    /// Points per second.
    var speed: Double {
        switch self {
        case .classic, .hacker, .cat: return 70
        case .space: return 60
        case .race: return 110
        case .capybara, .snow: return 45
        case .ocean: return 50
        }
    }

    /// Used only when "Colour" is on.
    var tint: NSColor {
        switch self {
        case .classic: return NSColor(srgbRed: 1.00, green: 0.84, blue: 0.45, alpha: 1)
        case .space: return NSColor(srgbRed: 0.72, green: 0.70, blue: 1.00, alpha: 1)
        case .race: return NSColor(srgbRed: 1.00, green: 0.42, blue: 0.36, alpha: 1)
        case .capybara: return NSColor(srgbRed: 0.94, green: 0.68, blue: 0.42, alpha: 1)
        case .ocean: return NSColor(srgbRed: 0.38, green: 0.84, blue: 0.95, alpha: 1)
        case .hacker: return NSColor(srgbRed: 0.35, green: 0.95, blue: 0.50, alpha: 1)
        case .cat: return NSColor(srgbRed: 1.00, green: 0.66, blue: 0.76, alpha: 1)
        case .snow: return NSColor(srgbRed: 0.70, green: 0.88, blue: 1.00, alpha: 1)
        }
    }

    var font: NSFont {
        switch self {
        case .race:
            let base = NSFont.monospacedDigitSystemFont(ofSize: 16, weight: .semibold)
            return NSFont(descriptor: base.fontDescriptor.withSymbolicTraits(.italic), size: 16) ?? base
        case .hacker: return .monospacedSystemFont(ofSize: 15, weight: .medium)
        default: return .monospacedDigitSystemFont(ofSize: 16, weight: .medium)
        }
    }
}

/// Draws the pictures for one theme. Everything is white; the ticker colours it.
struct ThemeArt {
    let theme: TickerTheme
    /// Registers an endless animation, so the ticker can restart it when the bar reappears.
    let animate: (CALayer, CAAnimation) -> Void

    private static let height: CGFloat = 30

    // MARK: Drawing helpers

    private func picture(_ width: CGFloat, _ height: CGFloat, _ draw: (CGContext) -> Void) -> CALayer {
        let layer = CALayer()
        layer.bounds = CGRect(x: 0, y: 0, width: width, height: height)
        let scale: CGFloat = 4
        guard let context = CGContext(data: nil, width: Int(width * scale), height: Int(height * scale), bitsPerComponent: 8,
                                      bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return layer }
        context.scaleBy(x: scale, y: scale)
        context.setFillColor(.white)
        context.setStrokeColor(.white)
        context.setLineCap(.round)
        context.setLineJoin(.round)
        draw(context)
        layer.contents = context.makeImage()
        layer.contentsScale = scale
        layer.minificationFilter = .trilinear
        return layer
    }

    private func circle(_ context: CGContext, _ x: CGFloat, _ y: CGFloat, _ radius: CGFloat) {
        context.fillEllipse(in: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2))
    }

    private func pill(_ context: CGContext, _ rect: CGRect, _ radius: CGFloat) {
        context.addPath(CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil))
        context.fillPath()
    }

    private func polygon(_ context: CGContext, _ points: [(CGFloat, CGFloat)]) {
        context.addLines(between: points.map { CGPoint(x: $0.0, y: $0.1) })
        context.closePath()
        context.fillPath()
    }

    /// Cuts holes, such as eyes and windows.
    private func cut(_ context: CGContext, _ draw: () -> Void) {
        context.setBlendMode(.clear)
        draw()
        context.setBlendMode(.normal)
    }

    private func holder(_ width: CGFloat) -> CALayer {
        let layer = CALayer()
        layer.bounds = CGRect(x: 0, y: 0, width: width, height: Self.height)
        return layer
    }

    private func add(_ part: CALayer, to parent: CALayer, at x: CGFloat, _ y: CGFloat) {
        part.position = CGPoint(x: x, y: y)
        parent.addSublayer(part)
    }

    private func spin(_ layer: CALayer, seconds: Double) {
        animate(layer, loop("transform.rotation.z", from: 0, to: CGFloat.pi * 2, duration: seconds))
    }

    /// Legs that swing from the hip. Opposite pairs move together.
    private func addLegs(to parent: CALayer, xs: [CGFloat], hip: CGFloat, length: CGFloat, width: CGFloat, swing: CGFloat, seconds: Double) {
        for (index, x) in xs.enumerated() {
            let leg = picture(width, length) { pill($0, CGRect(x: 0, y: 0, width: width, height: length), width / 2) }
            leg.anchorPoint = CGPoint(x: 0.5, y: 0.9)
            add(leg, to: parent, at: x, hip)
            animate(leg, loop("transform.rotation.z", from: -swing, to: swing, duration: seconds, bounce: true,
                              delay: index % 2 == 0 ? 0 : seconds))
        }
    }

    // MARK: Leader — pulls the text along

    func leader() -> CALayer? {
        switch theme {
        case .classic: return nil
        case .space: return rocket()
        case .race: return raceCar()
        case .capybara: return capybara()
        case .ocean: return whale()
        case .hacker: return prompt()
        case .cat: return catFamily()
        case .snow: return snowman()
        }
    }

    private func rocket() -> CALayer {
        let all = holder(74)
        let flame = picture(26, 10) { c in
            let path = CGMutablePath()
            path.move(to: CGPoint(x: 0, y: 9))
            path.addQuadCurve(to: CGPoint(x: 26, y: 5), control: CGPoint(x: 14, y: 10))
            path.addQuadCurve(to: CGPoint(x: 0, y: 1), control: CGPoint(x: 14, y: 0))
            c.addPath(path); c.fillPath()
        }
        flame.anchorPoint = CGPoint(x: 0, y: 0.5)
        flame.opacity = 0.65
        add(flame, to: all, at: 44, 15)
        animate(flame, loop("transform.scale.x", from: 0.45, to: 1.05, duration: 0.09, bounce: true))

        let body = picture(46, 24) { c in
            let hull = CGMutablePath()
            hull.move(to: CGPoint(x: 1, y: 12))
            hull.addQuadCurve(to: CGPoint(x: 22, y: 18.5), control: CGPoint(x: 9, y: 19))
            hull.addLine(to: CGPoint(x: 40, y: 17))
            hull.addLine(to: CGPoint(x: 40, y: 7))
            hull.addLine(to: CGPoint(x: 22, y: 5.5))
            hull.addQuadCurve(to: CGPoint(x: 1, y: 12), control: CGPoint(x: 9, y: 5))
            c.addPath(hull); c.fillPath()
            polygon(c, [(29, 17), (42, 23.5), (43, 16)])
            polygon(c, [(29, 7), (42, 0.5), (43, 8)])
            pill(c, CGRect(x: 41, y: 8, width: 3.5, height: 8), 1)
            cut(c) { circle(c, 18, 12, 3.6); c.fill(CGRect(x: 30, y: 6, width: 1.2, height: 12)) }
            circle(c, 18, 12, 2)
        }
        add(body, to: all, at: 23, 15)
        animate(all, loop("transform.translation.y", from: -1.5, to: 1.5, duration: 1.1, bounce: true))
        return all
    }

    /// An open-wheel race car seen from the side, with the text on a tow line.
    private func raceCar() -> CALayer {
        let all = holder(104)
        let body = picture(78, 24) { c in
            let shell = CGMutablePath()
            shell.move(to: CGPoint(x: 3, y: 5))
            shell.addQuadCurve(to: CGPoint(x: 29, y: 12), control: CGPoint(x: 18, y: 9))
            shell.addLine(to: CGPoint(x: 37, y: 12))
            shell.addLine(to: CGPoint(x: 42, y: 18.5))
            shell.addLine(to: CGPoint(x: 46, y: 18.5))
            shell.addQuadCurve(to: CGPoint(x: 72, y: 9), control: CGPoint(x: 56, y: 11))
            shell.addLine(to: CGPoint(x: 72, y: 4))
            shell.addLine(to: CGPoint(x: 3, y: 3.5))
            shell.closeSubpath()
            c.addPath(shell); c.fillPath()
            pill(c, CGRect(x: 0, y: 1.5, width: 11, height: 2.2), 1)          // front wing
            pill(c, CGRect(x: 69.5, y: 6, width: 2.5, height: 13), 1)         // rear wing
            pill(c, CGRect(x: 65, y: 17, width: 12, height: 3), 1.2)
            circle(c, 34.5, 14.6, 3)                                          // helmet
            c.setLineWidth(1.4)                                               // halo
            c.move(to: CGPoint(x: 28, y: 12.5)); c.addLine(to: CGPoint(x: 31, y: 18)); c.addLine(to: CGPoint(x: 41, y: 18)); c.strokePath()
            cut(c) { circle(c, 19, 6.5, 7.8); circle(c, 60, 7, 8.3); c.fill(CGRect(x: 32, y: 14.4, width: 2.6, height: 1.1)) }
        }
        add(body, to: all, at: 39, 15)
        for (x, radius) in [(CGFloat(19), CGFloat(6.3)), (60, 6.8)] {
            let wheel = tyre(radius: radius)
            add(wheel, to: all, at: x, 3 + radius)
            spin(wheel, seconds: 0.45)
        }
        let rope = picture(24, 2) { c in
            c.setLineWidth(1.2); c.setLineDash(phase: 0, lengths: [2.5, 3])
            c.move(to: CGPoint(x: 1, y: 1)); c.addLine(to: CGPoint(x: 23, y: 1)); c.strokePath()
        }
        rope.opacity = 0.7
        add(rope, to: all, at: 91, 13)
        animate(body, loop("transform.translation.y", from: -0.4, to: 0.5, duration: 0.07, bounce: true))
        return all
    }

    private func tyre(radius r: CGFloat) -> CALayer {
        picture(r * 2, r * 2) { c in
            circle(c, r, r, r)
            cut(c) { circle(c, r, r, r * 0.62) }
            c.setLineWidth(1.1)
            for step in 0..<3 {
                let angle = CGFloat(step) * .pi / 3
                let dx = cos(angle) * r * 0.65, dy = sin(angle) * r * 0.65
                c.move(to: CGPoint(x: r - dx, y: r - dy)); c.addLine(to: CGPoint(x: r + dx, y: r + dy)); c.strokePath()
            }
        }
    }

    private func capybara() -> CALayer {
        let all = holder(62)
        addLegs(to: all, xs: [21, 27, 42, 48], hip: 8.5, length: 8, width: 4.2, swing: 0.42, seconds: 0.42)
        let upper = holder(62)
        let body = picture(56, 26) { c in
            let back = CGMutablePath()                       // round back, sloping to the neck
            back.move(to: CGPoint(x: 13, y: 8))
            back.addQuadCurve(to: CGPoint(x: 18, y: 5), control: CGPoint(x: 13, y: 5))
            back.addLine(to: CGPoint(x: 48, y: 5))
            back.addQuadCurve(to: CGPoint(x: 55, y: 13), control: CGPoint(x: 55, y: 5))
            back.addQuadCurve(to: CGPoint(x: 40, y: 20.5), control: CGPoint(x: 55, y: 20.5))
            back.addQuadCurve(to: CGPoint(x: 15, y: 20), control: CGPoint(x: 28, y: 20.5))
            back.closeSubpath()
            c.addPath(back); c.fillPath()
            pill(c, CGRect(x: 1, y: 9.5, width: 21, height: 12), 4.2) // long square head with a blunt nose
            pill(c, CGRect(x: 1, y: 9.5, width: 9, height: 10.5), 3.6)
            circle(c, 18.6, 22, 2.2)                          // small ear
            cut(c) {
                pill(c, CGRect(x: 9.6, y: 16.8, width: 3.4, height: 1.5), 0.7) // sleepy eye
                circle(c, 2.9, 16.8, 0.8)
                c.setLineWidth(0.9)
                c.move(to: CGPoint(x: 1, y: 12.3)); c.addLine(to: CGPoint(x: 6.5, y: 12.6)); c.strokePath()
            }
        }
        add(body, to: upper, at: 31, 14)
        let orange = picture(8, 9) { c in
            circle(c, 4, 3.6, 3.3)
            c.setLineWidth(1); c.move(to: CGPoint(x: 4, y: 7)); c.addLine(to: CGPoint(x: 6, y: 8.4)); c.strokePath()
        }
        add(orange, to: upper, at: 14.5, 25.6)
        add(upper, to: all, at: 31, 15)
        animate(upper, loop("transform.translation.y", from: -0.4, to: 0.6, duration: 0.42, bounce: true))
        animate(orange, loop("transform.rotation.z", from: -0.12, to: 0.12, duration: 0.42, bounce: true))
        return all
    }

    /// A mother cat with three kittens trotting along behind her.
    private func catFamily() -> CALayer {
        let all = holder(62 + 3 * 37)
        add(cat(step: 0.24), to: all, at: 32, 15)
        for index in 0..<3 {
            let size = [CGFloat(0.60), 0.52, 0.56][index]
            let kitten = self.kitten(size: size, step: 0.14 + Double(index) * 0.015)
            add(kitten, to: all, at: 80 + CGFloat(index) * 37, 15 * size)
            // Each one skips now and then.
            let hop = frames("transform.translation.y", [0, 0, 7, 0, 0], at: [0, 0.6, 0.66, 0.72, 1], duration: 3.1)
            hop.timeOffset = Double(index) * 1.1
            animate(kitten, hop)
        }
        return all
    }

    private func kitten(size: CGFloat, step: Double, facingRight: Bool = false) -> CALayer {
        let wrapper = CALayer()
        let figure = cat(step: step)
        wrapper.bounds = figure.bounds
        figure.setAffineTransform(CGAffineTransform(scaleX: facingRight ? -size : size, y: size))
        add(figure, to: wrapper, at: wrapper.bounds.midX, wrapper.bounds.midY)
        return wrapper
    }

    private func cat(step: Double) -> CALayer {
        let all = holder(64)
        addLegs(to: all, xs: [19, 24, 39, 43], hip: 9.5, length: 9, width: 3, swing: 0.6, seconds: step)
        let tail = picture(18, 18) { c in
            c.setLineWidth(3)
            c.move(to: CGPoint(x: 2, y: 2))
            c.addCurve(to: CGPoint(x: 15, y: 15), control1: CGPoint(x: 13, y: 1), control2: CGPoint(x: 7, y: 13)); c.strokePath()
        }
        tail.anchorPoint = CGPoint(x: 0.1, y: 0.1)
        add(tail, to: all, at: 43, 13)
        animate(tail, loop("transform.rotation.z", from: -0.3, to: 0.35, duration: 0.7, bounce: true))
        let body = picture(48, 24) { c in
            pill(c, CGRect(x: 13, y: 5, width: 33, height: 9.5), 4.7)
            circle(c, 11, 14, 7)
            polygon(c, [(4.5, 16), (4.8, 23.5), (10.5, 20)])
            polygon(c, [(11.5, 20), (17, 23.5), (17.5, 15.5)])
            cut(c) { circle(c, 7.6, 14.6, 1.2); circle(c, 12.4, 14.6, 1.2); polygon(c, [(9, 12.2), (11, 12.2), (10, 11)]) }
        }
        add(body, to: all, at: 24, 15)
        animate(body, loop("transform.translation.y", from: -0.4, to: 0.8, duration: step, bounce: true))
        return all
    }

    private func whale() -> CALayer {
        let all = holder(72)
        let tail = picture(20, 20) { c in
            polygon(c, [(0, 8), (10, 9), (19, 18), (17, 10), (19.5, 3), (10, 6), (0, 4.5)])
        }
        tail.anchorPoint = CGPoint(x: 0.05, y: 0.35)
        add(tail, to: all, at: 43, 12)
        animate(tail, loop("transform.rotation.z", from: -0.25, to: 0.45, duration: 0.8, bounce: true))
        let body = picture(50, 22) { c in
            let shape = CGMutablePath()
            shape.move(to: CGPoint(x: 1, y: 9))
            shape.addCurve(to: CGPoint(x: 48, y: 11), control1: CGPoint(x: 2, y: 25), control2: CGPoint(x: 34, y: 20))
            shape.addCurve(to: CGPoint(x: 1, y: 9), control1: CGPoint(x: 36, y: 1), control2: CGPoint(x: 6, y: -3))
            c.addPath(shape); c.fillPath()
            cut(c) {
                circle(c, 10, 11, 1.3)
                c.setLineWidth(1)
                c.move(to: CGPoint(x: 1, y: 7.6)); c.addQuadCurve(to: CGPoint(x: 13, y: 7), control: CGPoint(x: 7, y: 5.6)); c.strokePath()
                polygon(c, [(19, 7), (27, 2.2), (27, 6)])
            }
        }
        add(body, to: all, at: 25, 12)
        let spout = picture(14, 9) { c in
            c.setLineWidth(1.6)
            c.move(to: CGPoint(x: 7, y: 0.8)); c.addQuadCurve(to: CGPoint(x: 1.5, y: 5), control: CGPoint(x: 6, y: 9)); c.strokePath()
            c.move(to: CGPoint(x: 7, y: 0.8)); c.addQuadCurve(to: CGPoint(x: 12.5, y: 5), control: CGPoint(x: 8, y: 9)); c.strokePath()
        }
        spout.anchorPoint = CGPoint(x: 0.5, y: 0)
        add(spout, to: all, at: 17, 20)
        animate(spout, frames("transform.scale.y", [0.05, 0.05, 1, 0.8, 0.05, 0.05], at: [0, 0.4, 0.5, 0.65, 0.75, 1], duration: 2.6))
        animate(all, loop("transform.rotation.z", from: -0.05, to: 0.05, duration: 1.4, bounce: true))
        return all
    }

    private func prompt() -> CALayer {
        let all = holder(34)
        let arrow = picture(12, 16) { c in
            c.setLineWidth(2.4)
            c.move(to: CGPoint(x: 2, y: 14)); c.addLine(to: CGPoint(x: 9.5, y: 8)); c.addLine(to: CGPoint(x: 2, y: 2)); c.strokePath()
        }
        add(arrow, to: all, at: 8, 15)
        add(cursor(), to: all, at: 22, 15)
        return all
    }

    /// A blinking block, like the one in a terminal.
    private func cursor() -> CALayer {
        let block = picture(9, 16) { $0.fill(CGRect(x: 0, y: 0, width: 9, height: 16)) }
        animate(block, frames("opacity", [1, 1, 0, 0, 1], at: [0, 0.5, 0.52, 0.98, 1], duration: 1))
        return block
    }

    private func snowman() -> CALayer {
        let all = holder(32)
        let body = picture(30, 29) { c in
            circle(c, 15, 7.5, 7.3)
            circle(c, 15, 17.8, 5.2)
            pill(c, CGRect(x: 8.5, y: 21.6, width: 13, height: 2), 1)
            pill(c, CGRect(x: 11, y: 22, width: 8, height: 6.5), 1.2)
            c.setLineWidth(1.3)
            c.move(to: CGPoint(x: 9, y: 11)); c.addLine(to: CGPoint(x: 2, y: 16)); c.strokePath()
            c.move(to: CGPoint(x: 21, y: 11)); c.addLine(to: CGPoint(x: 28, y: 16)); c.strokePath()
            cut(c) {
                circle(c, 12.8, 18.8, 0.8); circle(c, 16.4, 18.8, 0.8); circle(c, 15, 9.5, 0.9); circle(c, 15, 6, 0.9)
                polygon(c, [(14.6, 17.6), (14.6, 16.2), (10.2, 16.4)])
                c.fill(CGRect(x: 10, y: 12.6, width: 10, height: 0.9))
            }
        }
        body.anchorPoint = CGPoint(x: 0.5, y: 0)
        add(body, to: all, at: 16, 0.5)
        animate(body, loop("transform.rotation.z", from: -0.12, to: 0.12, duration: 0.9, bounce: true))
        return all
    }

    // MARK: Separator — between lines

    func separator() -> CALayer {
        switch theme {
        case .classic:
            let star = symbolLayer("sparkle", size: 11)
            spin(star, seconds: 4)
            return star
        case .space:
            let planet = picture(24, 16) { c in
                c.translateBy(x: 12, y: 8); c.rotate(by: 0.35)
                let ring = CGRect(x: -11, y: -2.6, width: 22, height: 5.2)
                c.setLineWidth(1.4); c.strokeEllipse(in: ring)
                circle(c, 0, 0, 5.6)
                // Only the front half of the ring passes over the planet.
                c.clip(to: CGRect(x: -12, y: -8, width: 24, height: 8))
                cut(c) { c.setLineWidth(3.2); c.strokeEllipse(in: ring) }
                c.setLineWidth(1.4); c.strokeEllipse(in: ring)
            }
            animate(planet, loop("transform.rotation.z", from: -0.25, to: 0.25, duration: 1.8, bounce: true))
            return planet
        case .race:
            let flag = symbolLayer("flag.checkered", size: 14)
            animate(flag, loop("transform.rotation.z", from: -0.16, to: 0.16, duration: 0.35, bounce: true))
            return flag
        case .capybara:
            let slice = citrus(radius: 7)
            spin(slice, seconds: 5)
            return slice
        case .ocean:
            let fish = symbolLayer("fish.fill", size: 13)
            fish.setAffineTransform(CGAffineTransform(scaleX: -1, y: 1))   // swim left, with the text
            animate(fish, loop("transform.translation.y", from: -3, to: 3, duration: 0.9, bounce: true))
            return fish
        case .hacker:
            let slashes = picture(14, 16) { c in
                c.setLineWidth(1.8)
                for x in [CGFloat(2), 8] { c.move(to: CGPoint(x: x, y: 2)); c.addLine(to: CGPoint(x: x + 4, y: 14)); c.strokePath() }
            }
            slashes.opacity = 0.6
            return slashes
        case .cat:
            return yarn(seconds: 2.4)
        case .snow:
            let flake = symbolLayer("snowflake", size: 13)
            spin(flake, seconds: 6)
            return flake
        }
    }

    private func yarn(seconds: Double) -> CALayer {
        let yarn = picture(15, 15) { c in
            circle(c, 7.5, 7.5, 7)
            cut(c) {
                c.setLineWidth(0.9)
                for shift in [CGFloat(-3), 0, 3] {
                    c.move(to: CGPoint(x: 1, y: 5 + shift)); c.addQuadCurve(to: CGPoint(x: 14, y: 10 + shift), control: CGPoint(x: 8, y: 12 + shift)); c.strokePath()
                }
                c.move(to: CGPoint(x: 5, y: 14)); c.addQuadCurve(to: CGPoint(x: 11, y: 1), control: CGPoint(x: 11, y: 8)); c.strokePath()
            }
        }
        spin(yarn, seconds: seconds)
        return yarn
    }

    private func citrus(radius r: CGFloat) -> CALayer {
        picture(r * 2, r * 2) { c in
            circle(c, r, r, r)
            cut(c) { circle(c, r, r, r * 0.82) }
            circle(c, r, r, r * 0.70)
            cut(c) {
                c.setLineWidth(0.9)
                for step in 0..<4 {
                    let angle = CGFloat(step) * .pi / 4
                    c.move(to: CGPoint(x: r - cos(angle) * r * 0.7, y: r - sin(angle) * r * 0.7))
                    c.addLine(to: CGPoint(x: r + cos(angle) * r * 0.7, y: r + sin(angle) * r * 0.7)); c.strokePath()
                }
            }
        }
    }

    // MARK: Corner — the fixed spot on the far left, 46 points wide

    func addCorner(to parent: CALayer, color: NSColor) {
        func bar(_ x: CGFloat, _ width: CGFloat, _ height: CGFloat) -> CALayer {
            let layer = CALayer()
            layer.backgroundColor = color.cgColor
            layer.cornerRadius = width / 2
            layer.bounds = CGRect(x: 0, y: 0, width: width, height: height)
            add(layer, to: parent, at: x, Self.height / 2)
            return layer
        }
        switch theme {
        case .classic:
            for index in 0..<4 {
                animate(bar(15 + CGFloat(index) * 6, 3, 16), loop("transform.scale.y", from: 0.25, to: 1.0,
                        duration: [0.42, 0.58, 0.36, 0.50][index], bounce: true, delay: Double(index) * 0.17))
            }
        case .race:
            // Start lights: they come on one by one, then all go out.
            for index in 0..<5 {
                let x = 10 + CGFloat(index) * 7
                bar(x, 5, 5).backgroundColor = NSColor.white.withAlphaComponent(0.15).cgColor
                let lit = bar(x, 5, 5)
                lit.backgroundColor = NSColor(srgbRed: 1, green: 0.20, blue: 0.16, alpha: 1).cgColor
                let on = 0.08 + Double(index) * 0.12
                animate(lit, frames("opacity", [0, 0, 1, 1, 0, 0], at: [0, NSNumber(value: on), NSNumber(value: on + 0.01), 0.76, 0.77, 1], duration: 6))
            }
        case .space:
            let planet = bar(23, 13, 13)
            planet.opacity = 0.9
            let moon = bar(23, 4, 4)
            let orbit = CAKeyframeAnimation(keyPath: "position")
            orbit.path = CGPath(ellipseIn: CGRect(x: 8, y: 9, width: 30, height: 12), transform: nil)
            orbit.calculationMode = .paced
            orbit.duration = 3.2
            orbit.repeatCount = .infinity
            orbit.isRemovedOnCompletion = false
            animate(moon, orbit)
        case .capybara, .ocean:
            // Water, rolling along.
            for (index, y) in [CGFloat(18), 11].enumerated() {
                let wave = CAShapeLayer()
                let path = CGMutablePath()
                path.move(to: CGPoint(x: 0, y: 0))
                for step in 0..<7 {
                    let x = CGFloat(step) * 10
                    path.addQuadCurve(to: CGPoint(x: x + 10, y: 0), control: CGPoint(x: x + 5, y: step % 2 == 0 ? 6 : -6))
                }
                wave.path = path
                wave.fillColor = nil
                wave.strokeColor = color.withAlphaComponent(index == 0 ? 1 : 0.5).cgColor
                wave.lineWidth = 2
                let window = CALayer()
                window.frame = CGRect(x: 8, y: y - 5, width: 30, height: 10)
                window.masksToBounds = true
                wave.position = CGPoint(x: 0, y: 5)
                window.addSublayer(wave)
                parent.addSublayer(window)
                animate(wave, loop("position.x", from: index == 0 ? 0 : -20, to: index == 0 ? -20 : 0, duration: 1.4 + Double(index) * 0.6))
            }
        case .hacker:
            for index in 0..<4 {
                let digit = text(index % 2 == 0 ? "1" : "0", size: 13, color: color)
                add(digit, to: parent, at: 11 + CGFloat(index) * 8, Self.height / 2)
                animate(digit, frames("opacity", [1, 0.2, 1, 0.5, 1], at: [0, 0.2, 0.45, 0.7, 1], duration: 0.7 + Double(index) * 0.23))
            }
        case .cat:
            // Eyes that blink and look around.
            for x in [CGFloat(15), 31] {
                let eye = bar(x, 12, 14)
                let pupil = CALayer()
                pupil.backgroundColor = NSColor(white: 0.13, alpha: 1).cgColor
                pupil.bounds = CGRect(x: 0, y: 0, width: 4, height: 10)
                pupil.cornerRadius = 2
                add(pupil, to: eye, at: 6, 7)
                animate(pupil, frames("position.x", [6, 6, 3.5, 3.5, 8.5, 8.5, 6], at: [0, 0.3, 0.34, 0.55, 0.6, 0.8, 1], duration: 5))
                animate(eye, frames("transform.scale.y", [1, 1, 0.08, 1, 1], at: [0, 0.90, 0.93, 0.96, 1], duration: 3.4))
            }
        case .snow:
            let flake = symbolLayer("snowflake", size: 19, color: color)
            add(flake, to: parent, at: 23, Self.height / 2)
            spin(flake, seconds: 9)
        }
    }

    // MARK: Backdrop — behind and across the text

    func addBackdrop(behind stage: CALayer, width: CGFloat, color: NSColor) {
        switch theme {
        case .classic:
            drift(16, in: stage, width: width, color: color, seconds: 16...28)
        case .space:
            drift(34, in: stage, width: width, color: color, seconds: 9...30)
        case .race:
            // The track rushing past.
            for index in 0..<14 {
                let onRoad = index < 8
                let streak = dot(0, color)
                streak.cornerRadius = 0.5
                streak.bounds = CGRect(x: 0, y: 0, width: onRoad ? 26 : 70, height: onRoad ? 1.5 : 1)
                streak.position = CGPoint(x: -80, y: onRoad ? 1.5 : [4.5, 6, 25, 26.5, 28][index % 5])
                streak.opacity = onRoad ? 0.5 : 0.16
                stage.addSublayer(streak)
                let seconds = onRoad ? 2.0 : 0.9 + Double(index % 4) * 0.35
                animate(streak, loop("position.x", from: -80, to: width + 80, duration: seconds,
                                     delay: onRoad ? seconds * Double(index) / 8 : Double(index) * 0.31))
            }
        case .capybara:
            rise(14, in: stage, width: width, color: color, sizes: [2, 3], seconds: 5...9, hollow: false)
        case .ocean:
            rise(20, in: stage, width: width, color: color, sizes: [3, 5, 7], seconds: 4...8, hollow: true)
        case .hacker:
            for index in 0..<34 {
                let digit = text(index % 3 == 0 ? "1" : "0", size: 8, color: color)
                digit.position = CGPoint(x: (CGFloat(index) + 0.5) * width / 34, y: 40)
                digit.opacity = 0.28
                stage.addSublayer(digit)
                let seconds = 1.6 + Double((index * 7) % 9) * 0.25
                animate(digit, loop("position.y", from: 38, to: -8, duration: seconds, delay: Double((index * 13) % 17) * 0.2))
            }
        case .cat:
            for index in 0..<12 {
                let paw = symbolLayer("pawprint.fill", size: 8, color: color)
                paw.position = CGPoint(x: (CGFloat(index) + 0.5) * width / 12, y: index % 2 == 0 ? 8 : 20)
                paw.opacity = 0
                paw.setAffineTransform(CGAffineTransform(rotationAngle: .pi / 2))
                stage.addSublayer(paw)
                let on = 0.75 - Double(index) * 0.06   // appear one after another, walking left
                animate(paw, frames("opacity", [0, 0, 0.3, 0, 0], at: [0, NSNumber(value: on), NSNumber(value: on + 0.02), NSNumber(value: on + 0.2), 1], duration: 7))
            }
        case .snow:
            for index in 0..<40 {
                let flake = dot([1.5, 2, 3][index % 3], color)
                let x = (CGFloat((index * 17) % 40) + 0.5) * width / 40
                flake.position = CGPoint(x: x, y: 40)
                flake.opacity = 0.5
                stage.addSublayer(flake)
                let seconds = 3.5 + Double((index * 7) % 11) * 0.35
                animate(flake, loop("position.y", from: 34, to: -4, duration: seconds, delay: Double(index) * 0.37))
                animate(flake, loop("position.x", from: x - 6, to: x + 6, duration: 1.3 + Double(index % 4) * 0.3, bounce: true))
            }
        }
    }

    /// Something that flies past in front of the text now and then.
    func addVisitor(to stage: CALayer, width: CGFloat, color: NSColor) {
        let visitor = CALayer()
        visitor.bounds = CGRect(x: 0, y: 0, width: 130, height: 20)
        visitor.position = CGPoint(x: -140, y: Self.height / 2)
        func trail(_ length: CGFloat) {
            let line = CAGradientLayer()
            line.frame = CGRect(x: 108 - length, y: 9, width: length, height: 2)
            line.startPoint = CGPoint(x: 0, y: 0.5)
            line.endPoint = CGPoint(x: 1, y: 0.5)
            line.colors = [NSColor.clear.cgColor, color.cgColor]
            visitor.addSublayer(line)
        }
        func place(_ symbol: String, turned angle: CGFloat = 0) {
            let layer = symbolLayer(symbol, size: 14, color: color)
            layer.setAffineTransform(CGAffineTransform(rotationAngle: angle))
            add(layer, to: visitor, at: 118, 10)
        }
        var crossing = 0.18
        switch theme {
        case .classic: trail(108); place("paperplane.fill", turned: -.pi / 4)
        case .space: trail(108); add(dot(4, color), to: visitor, at: 109, 10); crossing = 0.07
        case .capybara: place("bird.fill"); crossing = 0.3
        case .ocean: place("fish.fill"); crossing = 0.35
        case .cat:
            // A kitten chasing a ball of yarn along the ground.
            let ball = yarn(seconds: 0.5)
            ball.setAffineTransform(CGAffineTransform(scaleX: 0.8, y: 0.8))
            add(ball, to: visitor, at: 118, 6)
            add(kitten(size: 0.62, step: 0.1, facingRight: true), to: visitor, at: 84, 9.3)
            crossing = 0.34
        case .race, .hacker, .snow: return
        }
        stage.addSublayer(visitor)
        let start = 0.3, end = NSNumber(value: start + crossing)
        animate(visitor, frames("position.x", [-140, -140, width + 140, width + 140], at: [0, NSNumber(value: start), end, 1], duration: 12))
        animate(visitor, frames("position.y", theme == .space ? [26, 26, 6, 6] : theme == .cat ? [10, 10, 10, 10] : [10, 10, 19, 19],
                                at: [0, NSNumber(value: start), end, 1], duration: 12))
    }

    private func drift(_ count: Int, in stage: CALayer, width: CGFloat, color: NSColor, seconds: ClosedRange<Double>) {
        for index in 0..<count {
            let star = dot(index % 3 == 0 ? 2.5 : 1.5, color)
            star.position = CGPoint(x: -10, y: CGFloat(4 + (index * 11) % 23))
            star.opacity = 0.35
            stage.addSublayer(star)
            let time = seconds.lowerBound + (seconds.upperBound - seconds.lowerBound) * Double((index * 7) % 13) / 12
            animate(star, loop("position.x", from: width + 10, to: -10, duration: time, delay: time * Double(index) / Double(count)))
            animate(star, loop("opacity", from: 0.10, to: 0.55, duration: 0.8 + Double(index % 5) * 0.3, bounce: true))
        }
    }

    private func rise(_ count: Int, in stage: CALayer, width: CGFloat, color: NSColor, sizes: [CGFloat], seconds: ClosedRange<Double>, hollow: Bool) {
        for index in 0..<count {
            let bubble = dot(sizes[index % sizes.count], color)
            if hollow {
                bubble.backgroundColor = nil
                bubble.borderColor = color.cgColor
                bubble.borderWidth = 1
            }
            bubble.position = CGPoint(x: (CGFloat((index * 11) % count) + 0.5) * width / CGFloat(count), y: -8)
            bubble.opacity = 0.32
            stage.addSublayer(bubble)
            let time = seconds.lowerBound + (seconds.upperBound - seconds.lowerBound) * Double((index * 5) % 11) / 10
            animate(bubble, loop("position.y", from: -6, to: 36, duration: time, delay: time * Double((index * 3) % count) / Double(count)))
        }
    }

    private func dot(_ size: CGFloat, _ color: NSColor) -> CALayer { dotLayer(size, color: color) }

    private func text(_ string: String, size: CGFloat, color: NSColor) -> CALayer {
        let layer = CATextLayer()
        let styled = NSAttributedString(string: string, attributes: [
            .font: NSFont.monospacedSystemFont(ofSize: size, weight: .bold), .foregroundColor: color,
        ])
        layer.string = styled
        layer.contentsScale = 2
        layer.bounds = CGRect(x: 0, y: 0, width: ceil(styled.size().width) + 2, height: ceil(styled.size().height))
        return layer
    }
}
