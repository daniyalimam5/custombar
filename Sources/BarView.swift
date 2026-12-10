// Everything on the Touch Bar: the Exit button, the theme button and the ticker.
// The theme button swaps all of it for a row of themes to pick from.
// The settings window shows this same view as its live preview.

import Cocoa

let touchBarWidth: CGFloat = 996

final class BarView: NSView {
    private let settings: TickerSettings
    private let width: CGFloat
    private let onExit: () -> Void
    private let onPick: (TickerTheme) -> Void
    private let main = NSView()
    private var picker: NSView?
    private var closing: DispatchWorkItem?
    private static let gap: CGFloat = 8

    init(settings: TickerSettings, width: CGFloat = touchBarWidth, startLine: Int? = nil,
         onExit: @escaping () -> Void, onPick: @escaping (TickerTheme) -> Void) {
        self.settings = settings
        self.width = width
        self.onExit = onExit
        self.onPick = onPick
        super.init(frame: NSRect(x: 0, y: 0, width: width, height: 30))
        main.frame = bounds
        addSubview(main)

        var buttons = [exitButton()]
        if settings.showThemeButton { buttons.append(themeButton()) }
        let taken = buttons.reduce(0) { $0 + $1.frame.width + Self.gap }
        let ticker = TickerView(settings: settings, width: width - taken, startLine: startLine)
        if settings.exitOnRight { buttons.reverse() }   // Exit always sits at the very edge

        var x: CGFloat = settings.exitOnRight ? width - taken + Self.gap : 0
        for button in buttons {
            button.setFrameOrigin(NSPoint(x: x, y: 0))
            main.addSubview(button)
            x += button.frame.width + Self.gap
        }
        ticker.frame = NSRect(x: settings.exitOnRight ? 0 : taken, y: 0, width: width - taken, height: 30)
        main.addSubview(ticker)
    }

    required init?(coder: NSCoder) { nil }

    // MARK: Buttons

    private func button(_ title: String, symbol: String, label: String, action: Selector) -> NSButton {
        let button = NSButton(title: title, target: self, action: action)
        button.image = NSImage(systemSymbolName: symbol, accessibilityDescription: label)
        button.imagePosition = title.isEmpty ? .imageOnly : .imageLeading
        button.setAccessibilityLabel(label)
        return button
    }

    private func exitButton() -> NSButton {
        let title = settings.exitTitle
        let exit = button(title, symbol: settings.exitIcon, label: title.isEmpty ? "Exit" : title, action: #selector(tapExit))
        exit.lineBreakMode = .byTruncatingTail
        let fitted = title.isEmpty ? 44 : min(max(exit.intrinsicContentSize.width + 12, 60), 180)
        exit.frame = NSRect(x: 0, y: 0, width: fitted, height: 30)
        return exit
    }

    private func themeButton() -> NSButton {
        let theme = button("", symbol: settings.theme.symbol, label: "Change theme", action: #selector(togglePicker))
        theme.frame = NSRect(x: 0, y: 0, width: 44, height: 30)
        return theme
    }

    @objc private func tapExit() { onExit() }

    // MARK: Theme picker

    @objc func togglePicker() { picker == nil ? openPicker() : closePicker() }

    private func openPicker() {
        let row = NSView(frame: bounds)
        let back = button("", symbol: "chevron.left", label: "Back", action: #selector(togglePicker))
        back.frame = NSRect(x: 0, y: 0, width: 44, height: 30)
        row.addSubview(back)

        let themes = TickerTheme.allCases
        let left = back.frame.width + Self.gap
        let each = (width - left - Self.gap * CGFloat(themes.count - 1)) / CGFloat(themes.count)
        for (index, theme) in themes.enumerated() {
            // The preview in the window is too narrow for names, so it shows icons only.
            let choice = button(each > 95 ? theme.title : "", symbol: theme.symbol, label: theme.title, action: #selector(pick))
            choice.tag = index
            choice.font = .systemFont(ofSize: 13, weight: .medium)
            if theme == settings.theme { choice.bezelColor = NSColor(white: 0.5, alpha: 1) }
            choice.frame = NSRect(x: left + CGFloat(index) * (each + Self.gap), y: 0, width: each, height: 30)
            row.addSubview(choice)
        }
        picker = row
        main.isHidden = true
        addSubview(row)

        // Goes back to the ticker by itself if nothing is picked.
        let work = DispatchWorkItem { [weak self] in self?.closePicker() }
        closing = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 10, execute: work)
    }

    private func closePicker() {
        closing?.cancel()
        picker?.removeFromSuperview()
        picker = nil
        main.isHidden = false
    }

    @objc private func pick(_ sender: NSButton) {
        let theme = TickerTheme.allCases[sender.tag]
        closePicker()
        if theme != settings.theme { onPick(theme) }
    }
}

/// Holds the bar inside the Touch Bar so it can be swapped when settings change.
final class BarHost: NSView {
    private let onExit: () -> Void
    private let onPick: (TickerTheme) -> Void
    private var bar: BarView?

    init(onExit: @escaping () -> Void, onPick: @escaping (TickerTheme) -> Void) {
        self.onExit = onExit
        self.onPick = onPick
        super.init(frame: NSRect(x: 0, y: 0, width: touchBarWidth, height: 30))
        widthAnchor.constraint(equalToConstant: touchBarWidth).isActive = true
        reload()
    }

    required init?(coder: NSCoder) { nil }

    func reload() {
        bar?.removeFromSuperview()
        let new = BarView(settings: .load(), onExit: onExit, onPick: onPick)
        addSubview(new)
        bar = new
    }

    func togglePicker() { bar?.togglePicker() }
}
