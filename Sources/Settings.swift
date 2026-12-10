// What the ticker says and how it moves. Saved in the app's own preferences on this Mac.

import Cocoa

enum Signal {
    static let show = Notification.Name("touchbar-ticker.show")
    static let hide = Notification.Name("touchbar-ticker.hide")
    static let boost = Notification.Name("touchbar-ticker.boost")
}

struct TickerLine {
    var icon: String   // SF Symbol name
    var text: String
}

struct TickerSettings {
    var lines: [TickerLine]
    var showClock: Bool
    var showBattery: Bool
    var showExtras: Bool   // stars and paper plane
    var speed: Double      // points per second

    static let speedRange = 30.0...150.0
    static let lineCount = 3

    static let icons: [(name: String, symbol: String)] = [
        ("Person", "person.fill"), ("Brain", "brain.head.profile"), ("Bolt", "bolt.fill"),
        ("Code", "chevron.left.forwardslash.chevron.right"), ("Briefcase", "briefcase.fill"),
        ("Graduate", "graduationcap.fill"), ("Star", "star.fill"), ("Heart", "heart.fill"),
        ("Paintbrush", "paintbrush.fill"), ("Music", "music.note"), ("Camera", "camera.fill"),
        ("Game", "gamecontroller.fill"), ("Globe", "globe"), ("Megaphone", "megaphone.fill"),
    ]

    private static let defaults = UserDefaults.standard

    static var isSetUp: Bool { defaults.bool(forKey: "isSetUp") }

    static func load() -> TickerSettings {
        defaults.register(defaults: [
            "line1Text": NSFullUserName(), "line1Icon": "person.fill",
            "line2Text": "", "line2Icon": "briefcase.fill",
            "line3Text": "", "line3Icon": "bolt.fill",
            "showClock": true, "showBattery": true, "showExtras": true, "speed": 70.0,
        ])
        return TickerSettings(
            lines: (1...lineCount).map {
                TickerLine(icon: defaults.string(forKey: "line\($0)Icon") ?? "star.fill",
                           text: defaults.string(forKey: "line\($0)Text") ?? "")
            },
            showClock: defaults.bool(forKey: "showClock"),
            showBattery: defaults.bool(forKey: "showBattery"),
            showExtras: defaults.bool(forKey: "showExtras"),
            speed: min(max(defaults.double(forKey: "speed"), speedRange.lowerBound), speedRange.upperBound))
    }

    func save() {
        let defaults = Self.defaults
        for (index, line) in lines.enumerated() {
            defaults.set(line.text, forKey: "line\(index + 1)Text")
            defaults.set(line.icon, forKey: "line\(index + 1)Icon")
        }
        defaults.set(showClock, forKey: "showClock")
        defaults.set(showBattery, forKey: "showBattery")
        defaults.set(showExtras, forKey: "showExtras")
        defaults.set(speed, forKey: "speed")
        defaults.set(true, forKey: "isSetUp")
    }

    /// Lines with something in them. Never empty, so the ticker always has something to scroll.
    var visibleLines: [TickerLine] {
        let filled = lines
            .map { TickerLine(icon: $0.icon, text: $0.text.trimmingCharacters(in: .whitespacesAndNewlines)) }
            .filter { !$0.text.isEmpty }
        return filled.isEmpty ? [TickerLine(icon: "person.fill", text: "Add your name in Settings")] : filled
    }
}
