// The settings window: three lines of text with icons, what to show, and the speed.

import Cocoa

final class SettingsWindow: NSWindowController {
    private(set) var textFields: [NSTextField] = []
    private var iconMenus: [NSPopUpButton] = []
    private let clock = NSButton(checkboxWithTitle: "Date and time", target: nil, action: nil)
    private let battery = NSButton(checkboxWithTitle: "Battery level", target: nil, action: nil)
    private let extras = NSButton(checkboxWithTitle: "Stars and paper plane", target: nil, action: nil)
    private let speed = NSSlider(value: 70, minValue: TickerSettings.speedRange.lowerBound,
                                 maxValue: TickerSettings.speedRange.upperBound, target: nil, action: nil)
    private(set) var saveButton = NSButton()
    private let onSave: () -> Void

    init(onSave: @escaping () -> Void) {
        self.onSave = onSave
        let window = NSWindow(contentRect: .zero, styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.title = "Touch Bar Ticker"
        window.isReleasedWhenClosed = false
        super.init(window: window)
        build()
        fill()
    }

    required init?(coder: NSCoder) { nil }

    func present() {
        fill()
        window?.center()
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    private func build() {
        let grid = NSGridView()
        grid.rowSpacing = 10
        grid.columnSpacing = 10

        let hints = ["Your name", "Your job or title", "Anything else (optional)"]
        for index in 0..<TickerSettings.lineCount {
            let menu = NSPopUpButton()
            for icon in TickerSettings.icons {
                menu.addItem(withTitle: icon.name)
                menu.lastItem?.image = NSImage(systemSymbolName: icon.symbol, accessibilityDescription: nil)
            }
            menu.widthAnchor.constraint(equalToConstant: 130).isActive = true
            menu.setAccessibilityLabel("Icon for line \(index + 1)")
            let field = NSTextField()
            field.placeholderString = hints[index]
            field.setAccessibilityLabel("Text for line \(index + 1)")
            field.widthAnchor.constraint(equalToConstant: 260).isActive = true
            iconMenus.append(menu)
            textFields.append(field)
            let row = NSStackView(views: [menu, field])
            grid.addRow(with: [NSTextField(labelWithString: "Line \(index + 1):"), row])
        }
        let shows = NSStackView(views: [clock, battery, extras])
        shows.orientation = .vertical
        shows.alignment = .leading
        shows.spacing = 6
        grid.addRow(with: [NSTextField(labelWithString: "Show:"), shows])

        speed.setAccessibilityLabel("Scrolling speed")
        speed.widthAnchor.constraint(equalToConstant: 200).isActive = true
        grid.addRow(with: [NSTextField(labelWithString: "Speed:"),
                           NSStackView(views: [NSTextField(labelWithString: "Slow"), speed, NSTextField(labelWithString: "Fast")])])
        grid.column(at: 0).xPlacement = .trailing
        grid.rowAlignment = .firstBaseline

        saveButton = NSButton(title: "Save", target: self, action: #selector(save))
        saveButton.keyEquivalent = "\r"

        let content = NSStackView(views: [grid, saveButton])
        content.orientation = .vertical
        content.alignment = .trailing
        content.spacing = 18
        content.translatesAutoresizingMaskIntoConstraints = false
        let margins = NSView()
        margins.addSubview(content)
        NSLayoutConstraint.activate([
            content.topAnchor.constraint(equalTo: margins.topAnchor, constant: 20),
            content.bottomAnchor.constraint(equalTo: margins.bottomAnchor, constant: -20),
            content.leadingAnchor.constraint(equalTo: margins.leadingAnchor, constant: 24),
            content.trailingAnchor.constraint(equalTo: margins.trailingAnchor, constant: -24),
        ])
        window?.contentView = margins
        window?.setContentSize(margins.fittingSize)
    }

    private func fill() {
        let settings = TickerSettings.load()
        for (index, line) in settings.lines.enumerated() {
            textFields[index].stringValue = line.text
            iconMenus[index].selectItem(at: TickerSettings.icons.firstIndex { $0.symbol == line.icon } ?? 0)
        }
        clock.state = settings.showClock ? .on : .off
        battery.state = settings.showBattery ? .on : .off
        extras.state = settings.showExtras ? .on : .off
        speed.doubleValue = settings.speed
    }

    @objc private func save() {
        TickerSettings(
            lines: zip(iconMenus, textFields).map {
                TickerLine(icon: TickerSettings.icons[max(0, $0.indexOfSelectedItem)].symbol, text: $1.stringValue)
            },
            showClock: clock.state == .on,
            showBattery: battery.state == .on,
            showExtras: extras.state == .on,
            speed: speed.doubleValue).save()
        close()
        onSave()
    }
}
