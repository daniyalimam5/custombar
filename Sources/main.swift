// Touch Bar Ticker: your name and titles scrolling across the MacBook Pro Touch Bar.

import Cocoa
import ServiceManagement

private let exitID = NSTouchBarItem.Identifier("touchbar-ticker.exit")
private let tickerID = NSTouchBarItem.Identifier("touchbar-ticker.ticker")

final class AppDelegate: NSObject, NSApplicationDelegate, NSTouchBarDelegate, NSMenuDelegate {
    private let bar = NSTouchBar()
    private lazy var host = TickerHost()
    private lazy var settingsWindow = SettingsWindow { [weak self] in
        self?.host.reload()
        self?.showTicker()
    }
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let loginItem = NSMenuItem(title: "Start at Login", action: #selector(toggleLogin), keyEquivalent: "")

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard TouchBarPresenter.macHasTouchBar else {
            let alert = NSAlert()
            alert.messageText = "This Mac doesn't have a Touch Bar"
            alert.informativeText = "Touch Bar Ticker only works on MacBook Pro models with a Touch Bar."
            NSApp.activate(ignoringOtherApps: true)
            alert.runModal()
            NSApp.terminate(nil)
            return
        }
        bar.delegate = self
        bar.defaultItemIdentifiers = [exitID, tickerID]
        buildMenus()
        TouchBarPresenter.installTrayButton(target: self, action: #selector(showTicker))

        // Lets scripts and Shortcuts control the ticker. See the README.
        let center = DistributedNotificationCenter.default()
        center.addObserver(self, selector: #selector(showTicker), name: Signal.show, object: nil)
        center.addObserver(self, selector: #selector(hideTicker), name: Signal.hide, object: nil)

        showTicker()
        if !TickerSettings.isSetUp { settingsWindow.present() }
    }

    /// Opening the app again brings the ticker back and opens Settings.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showTicker()
        settingsWindow.present()
        return false
    }

    // MARK: Menus

    private func buildMenus() {
        statusItem.button?.image = NSImage(systemSymbolName: "person.text.rectangle", accessibilityDescription: "Touch Bar Ticker")
        let menu = NSMenu()
        menu.delegate = self
        menu.addItem(withTitle: "Show Ticker", action: #selector(showTicker), keyEquivalent: "")
        menu.addItem(withTitle: "Hide Ticker", action: #selector(hideTicker), keyEquivalent: "")
        menu.addItem(.separator())
        menu.addItem(withTitle: "Settings…", action: #selector(openSettings), keyEquivalent: ",")
        menu.addItem(loginItem)
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit Touch Bar Ticker", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        statusItem.menu = menu

        // Without an Edit menu, copy and paste don't work in the settings window.
        let main = NSMenu()
        let editItem = NSMenuItem()
        let edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editItem.submenu = edit
        main.addItem(editItem)
        NSApp.mainMenu = main
    }

    func menuWillOpen(_ menu: NSMenu) {
        loginItem.state = SMAppService.mainApp.status == .enabled ? .on : .off
    }

    @objc private func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled { try SMAppService.mainApp.unregister() }
            else { try SMAppService.mainApp.register() }
        } catch {
            NSApp.activate(ignoringOtherApps: true)
            NSAlert(error: error).runModal()
        }
    }

    @objc private func openSettings() { settingsWindow.present() }

    // MARK: Touch Bar

    @objc private func showTicker() { TouchBarPresenter.show(bar) }
    @objc private func hideTicker() { TouchBarPresenter.hide(bar) }

    func touchBar(_ touchBar: NSTouchBar, makeItemForIdentifier identifier: NSTouchBarItem.Identifier) -> NSTouchBarItem? {
        let item = NSCustomTouchBarItem(identifier: identifier)
        switch identifier {
        case exitID:
            let icon = NSImage(systemSymbolName: "xmark.circle.fill", accessibilityDescription: "Exit")!
            let button = NSButton(title: "Exit", image: icon, target: self, action: #selector(hideTicker))
            button.imagePosition = .imageLeading
            button.widthAnchor.constraint(equalToConstant: 76).isActive = true
            item.view = button
        case tickerID:
            item.view = host
        default:
            return nil
        }
        return item
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory) // menu bar only, no Dock icon
app.run()
