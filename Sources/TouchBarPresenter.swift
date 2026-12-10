// Shows a Touch Bar from any app, all the time. Apple has no public way to do this, so it
// uses the same undocumented DFRFoundation functions as other Touch Bar tools. A future
// macOS update could change them.

import Cocoa

enum TouchBarPresenter {
    static let trayID = NSTouchBarItem.Identifier("touchbar-ticker.tray")

    private static let framework = dlopen("/System/Library/PrivateFrameworks/DFRFoundation.framework/DFRFoundation", RTLD_NOW)
    private typealias ShowCloseBox = @convention(c) (Bool) -> Void
    private typealias SetControlStripPresence = @convention(c) (NSString, Bool) -> Void
    private typealias PresentWithPlacement = @convention(c) (AnyObject, Selector, NSTouchBar, Int64, NSString) -> Void

    private static func function<T>(_ name: String, as type: T.Type) -> T? {
        guard let framework, let symbol = dlsym(framework, name) else { return nil }
        return unsafeBitCast(symbol, to: type)
    }

    /// Adds the small button to the Control Strip that brings the ticker back after Exit.
    static func installTrayButton(target: AnyObject, action: Selector) {
        function("DFRSystemModalShowsCloseBoxWhenFrontMost", as: ShowCloseBox.self)?(false)
        let item = NSCustomTouchBarItem(identifier: trayID)
        let icon = NSImage(systemSymbolName: "person.crop.circle.fill", accessibilityDescription: "Show ticker")!
        item.view = NSButton(image: icon, target: target, action: action)
        let add = NSSelectorFromString("addSystemTrayItem:")
        let itemClass = NSTouchBarItem.self as AnyObject
        if itemClass.responds(to: add) { _ = itemClass.perform(add, with: item) }
        pinTrayButton()
    }

    private static func pinTrayButton() {
        function("DFRElementSetControlStripPresenceForIdentifier", as: SetControlStripPresence.self)?(trayID.rawValue as NSString, true)
    }

    static func show(_ bar: NSTouchBar) {
        // Placement 1 uses the full width and hides the Control Strip while the ticker shows.
        let withPlacement = NSSelectorFromString("presentSystemModalTouchBar:placement:systemTrayItemIdentifier:")
        if let method = class_getClassMethod(NSTouchBar.self, withPlacement) {
            unsafeBitCast(method_getImplementation(method), to: PresentWithPlacement.self)(
                NSTouchBar.self, withPlacement, bar, 1, trayID.rawValue as NSString)
            return
        }
        let plain = NSSelectorFromString("presentSystemModalTouchBar:systemTrayItemIdentifier:")
        let barClass = NSTouchBar.self as AnyObject
        if barClass.responds(to: plain) { _ = barClass.perform(plain, with: bar, with: trayID.rawValue) }
    }

    static func hide(_ bar: NSTouchBar) {
        let minimize = NSSelectorFromString("minimizeSystemModalTouchBar:")
        let barClass = NSTouchBar.self as AnyObject
        if barClass.responds(to: minimize) { _ = barClass.perform(minimize, with: bar) }
        // The button has to be pinned again once the bar has collapsed.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { pinTrayButton() }
    }

    /// Every Mac that shipped with a Touch Bar.
    static var macHasTouchBar: Bool {
        var size = 0
        sysctlbyname("hw.model", nil, &size, nil, 0)
        var bytes = [CChar](repeating: 0, count: max(size, 1))
        sysctlbyname("hw.model", &bytes, &size, nil, 0)
        return ["MacBookPro13,2", "MacBookPro13,3", "MacBookPro14,2", "MacBookPro14,3",
                "MacBookPro15,1", "MacBookPro15,2", "MacBookPro15,3", "MacBookPro15,4",
                "MacBookPro16,1", "MacBookPro16,2", "MacBookPro16,3", "MacBookPro16,4",
                "MacBookPro17,1", "Mac14,7"].contains(String(cString: bytes))
    }
}
