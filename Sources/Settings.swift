// What the ticker says and how it moves. Saved in the app's own preferences on this Mac.

import Cocoa

/// Who made the app. Shown in the window and the menu.
enum Credit {
    static let name = "Daniyal Imam"
    static let link = URL(string: "https://www.linkedin.com/in/daniyalimam/")!
}

enum Signal {
    static let show = Notification.Name("custombar.show")
    static let hide = Notification.Name("custombar.hide")
    static let boost = Notification.Name("custombar.boost")
    static let themes = Notification.Name("custombar.themes")
}

struct TickerLine: Equatable {
    var icon: String   // SF Symbol name
    var text: String
}

struct TickerSettings: Equatable {
    var lines: [TickerLine]
    var showClock: Bool
    var showBattery: Bool
    var theme: TickerTheme
    var effects: Bool      // everything that moves apart from the scrolling
    var usesColor: Bool
    var speed: Double      // points per second
    var exitTitle: String  // empty means icon only
    var exitIcon: String   // SF Symbol name
    var exitOnRight: Bool
    var showThemeButton: Bool

    static let speedRange = 30.0...150.0
    static let lineCount = 3

    static let icons: [(name: String, symbol: String)] = [
        ("Person", "person.fill"), ("Brain", "brain.head.profile"), ("Bolt", "bolt.fill"),
        ("Code", "chevron.left.forwardslash.chevron.right"), ("Briefcase", "briefcase.fill"),
        ("Graduate", "graduationcap.fill"), ("Star", "star.fill"), ("Heart", "heart.fill"),
        ("Crown", "crown.fill"), ("Flame", "flame.fill"), ("Paintbrush", "paintbrush.fill"),
        ("Music", "music.note"), ("Camera", "camera.fill"), ("Game", "gamecontroller.fill"),
        ("Book", "book.fill"), ("Globe", "globe"), ("Megaphone", "megaphone.fill"),
        ("Tools", "wrench.and.screwdriver.fill"), ("Building", "building.2.fill"), ("Health", "cross.case.fill"),
        ("Plane", "airplane"), ("Coffee", "cup.and.saucer.fill"), ("Leaf", "leaf.fill"), ("Moon", "moon.fill"),
    ]

    static let exitIcons: [(name: String, symbol: String)] = [
        ("Cross", "xmark.circle.fill"), ("Plain cross", "xmark"), ("Back", "chevron.left"),
        ("Return", "arrow.uturn.backward"), ("Leave", "rectangle.portrait.and.arrow.right"), ("Power", "power"),
        ("Hide", "eye.slash.fill"), ("Stop", "stop.fill"), ("Wave", "hand.wave.fill"),
        ("Home", "house.fill"), ("Keyboard", "keyboard.fill"), ("Moon", "moon.fill"),
        ("Paw", "pawprint.fill"), ("Heart", "heart.fill"), ("Star", "star.fill"),
        ("Flame", "flame.fill"), ("Bolt", "bolt.fill"), ("Flag", "flag.checkered"),
    ]
    static let exitTitleLimit = 14

    private static let defaults = UserDefaults.standard

    static var isSetUp: Bool {
        get { defaults.bool(forKey: "isSetUp") }
        set { defaults.set(newValue, forKey: "isSetUp") }
    }

    static func load() -> TickerSettings {
        defaults.register(defaults: [
            "line1Text": NSFullUserName(), "line1Icon": "person.fill",
            "line2Text": "", "line2Icon": "briefcase.fill",
            "line3Text": "", "line3Icon": "bolt.fill",
            "showClock": true, "showBattery": true, "theme": TickerTheme.classic.rawValue,
            "effects": true, "usesColor": false, "speed": TickerTheme.classic.speed,
            "exitTitle": "Exit", "exitIcon": "xmark.circle.fill", "exitOnRight": false, "showThemeButton": true,
        ])
        return TickerSettings(
            lines: (1...lineCount).map {
                TickerLine(icon: defaults.string(forKey: "line\($0)Icon") ?? "star.fill",
                           text: defaults.string(forKey: "line\($0)Text") ?? "")
            },
            showClock: defaults.bool(forKey: "showClock"),
            showBattery: defaults.bool(forKey: "showBattery"),
            theme: TickerTheme(rawValue: defaults.string(forKey: "theme") ?? "") ?? .classic,
            effects: defaults.bool(forKey: "effects"),
            usesColor: defaults.bool(forKey: "usesColor"),
            speed: min(max(defaults.double(forKey: "speed"), speedRange.lowerBound), speedRange.upperBound),
            exitTitle: String((defaults.string(forKey: "exitTitle") ?? "Exit").prefix(exitTitleLimit))
                .trimmingCharacters(in: .whitespacesAndNewlines),
            exitIcon: defaults.string(forKey: "exitIcon") ?? "xmark.circle.fill",
            exitOnRight: defaults.bool(forKey: "exitOnRight"),
            showThemeButton: defaults.bool(forKey: "showThemeButton"))
    }

    func save() {
        let defaults = Self.defaults
        for (index, line) in lines.enumerated() {
            defaults.set(line.text, forKey: "line\(index + 1)Text")
            defaults.set(line.icon, forKey: "line\(index + 1)Icon")
        }
        defaults.set(showClock, forKey: "showClock")
        defaults.set(showBattery, forKey: "showBattery")
        defaults.set(theme.rawValue, forKey: "theme")
        defaults.set(effects, forKey: "effects")
        defaults.set(usesColor, forKey: "usesColor")
        defaults.set(speed, forKey: "speed")
        defaults.set(exitTitle, forKey: "exitTitle")
        defaults.set(exitIcon, forKey: "exitIcon")
        defaults.set(exitOnRight, forKey: "exitOnRight")
        defaults.set(showThemeButton, forKey: "showThemeButton")
    }

    /// Lines with something in them. Never empty, so the ticker always has something to scroll.
    var visibleLines: [TickerLine] {
        let filled = lines
            .map { TickerLine(icon: $0.icon, text: $0.text.trimmingCharacters(in: .whitespacesAndNewlines)) }
            .filter { !$0.text.isEmpty }
        return filled.isEmpty ? [TickerLine(icon: "person.fill", text: "Your name goes here")] : filled
    }
}
