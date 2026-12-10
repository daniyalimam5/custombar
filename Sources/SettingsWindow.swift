// The app's window: a live preview on top, then your lines, the theme and a few options.
// Every change is saved and shown on the Touch Bar straight away.

import SwiftUI

// MARK: - Window

final class SettingsWindow: NSWindowController {
    let model: SettingsModel

    init(onChange: @escaping () -> Void) {
        model = SettingsModel(onChange: onChange)
        let window = NSWindow(contentRect: .zero, styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView],
                              backing: .buffered, defer: false)
        window.title = "CustomBar"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: .darkAqua)
        super.init(window: window)
        let root = NSHostingView(rootView: SettingsView(model: model) { [weak window] in window?.close() })
        if #available(macOS 13.3, *) { root.safeAreaRegions = [] }   // draw under the title bar
        window.backgroundColor = NSColor(white: 0.09, alpha: 1)
        window.contentView = root
        window.setContentSize(root.fittingSize)
        window.center()
    }

    required init?(coder: NSCoder) { nil }

    func present() {
        model.startsAtLogin = LoginItem.isOn
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }
}

// MARK: - Model

final class SettingsModel: ObservableObject {
    @Published var settings = TickerSettings.load() {
        didSet { if settings != oldValue { changed(from: oldValue) } }
    }
    @Published var showsWelcome = !TickerSettings.isSetUp
    @Published var startsAtLogin = LoginItem.isOn
    /// The row whose icon picker is open. The Exit button comes after the lines.
    @Published var pickingLine: Int?
    /// What the preview shows. Follows `settings` after a short pause in typing.
    @Published private(set) var preview = Preview(settings: .load(), line: 0)

    struct Preview: Equatable {
        var settings: TickerSettings
        var line: Int
    }

    private let onChange: () -> Void
    private var pending: DispatchWorkItem?

    init(onChange: @escaping () -> Void) { self.onChange = onChange }

    private func changed(from old: TickerSettings) {
        settings.save()
        // Scroll the preview to the line being edited. Empty lines aren't in the ticker, so skip them.
        var line = 0
        if let edited = settings.lines.indices.first(where: { settings.lines[$0] != old.lines[$0] }) {
            line = settings.lines[..<edited].filter { !$0.text.trimmingCharacters(in: .whitespaces).isEmpty }.count
        }
        pending?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.preview = Preview(settings: self.settings, line: line)
            self.onChange()
        }
        pending = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25, execute: work)
    }

    func isPicking(_ row: Int) -> Binding<Bool> {
        Binding(get: { self.pickingLine == row }, set: { self.pickingLine = $0 ? row : nil })
    }

    func choose(_ theme: TickerTheme) {
        var next = settings
        next.theme = theme
        next.speed = theme.speed
        settings = next
    }

    func finishWelcome() {
        TickerSettings.isSetUp = true
        withAnimation(.easeInOut(duration: 0.3)) { showsWelcome = false }
    }

    func setLogin(_ on: Bool) {
        LoginItem.set(on)
        startsAtLogin = LoginItem.isOn
    }
}

// MARK: - Look

private extension Color {
    static let card = Color.white.opacity(0.06)
    static let edge = Color.white.opacity(0.10)
    static let quiet = Color.white.opacity(0.60)
}

private struct Card: ViewModifier {
    var selected = false
    func body(content: Content) -> some View {
        content
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(selected ? Color.white.opacity(0.14) : .card))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(selected ? Color.white.opacity(0.75) : .edge))
    }
}

private struct PillButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .semibold))
            .foregroundColor(.black)
            .padding(.horizontal, 22)
            .padding(.vertical, 8)
            .background(Capsule().fill(Color.white.opacity(configuration.isPressed ? 0.75 : 1)))
            .contentShape(Capsule())
    }
}

private struct SectionTitle: View {
    let text: String
    var body: some View {
        Text(text).font(.system(size: 13, weight: .semibold)).foregroundColor(.quiet)
    }
}

// MARK: - Live preview

/// The real bar, running inside the window. Everything on it works except Exit.
private struct BarPreview: NSViewRepresentable {
    let preview: SettingsModel.Preview
    let width: CGFloat
    let pick: (TickerTheme) -> Void

    final class Holder: NSView {
        var shown: SettingsModel.Preview?
        override var mouseDownCanMoveWindow: Bool { false }
    }

    func makeNSView(context: Context) -> Holder { Holder() }

    func updateNSView(_ holder: Holder, context: Context) {
        guard holder.shown != preview else { return }
        holder.shown = preview
        holder.subviews.forEach { $0.removeFromSuperview() }
        holder.addSubview(BarView(settings: preview.settings, width: width, startLine: preview.line, onExit: {}, onPick: pick))
    }
}

private struct TouchBarMock: View {
    @ObservedObject var model: SettingsModel

    var body: some View {
        BarPreview(preview: model.preview, width: 616) { model.choose($0) }
            .frame(width: 616, height: 30)
            .accessibilityLabel("Live preview")
            .padding(8)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.black))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Color.edge))
            .shadow(color: .black.opacity(0.5), radius: 14, y: 8)
    }
}

// MARK: - Window content

struct SettingsView: View {
    @ObservedObject var model: SettingsModel
    let close: () -> Void

    var body: some View {
        VStack(spacing: 22) {
            TouchBarMock(model: model)
            ZStack {
                if model.showsWelcome {
                    WelcomeView(model: model).transition(.opacity)
                } else {
                    EditorView(model: model, close: close).transition(.opacity)
                }
            }
            .frame(width: 632, height: 506)
        }
        .padding(.top, 46)
        .padding(.horizontal, 32)
        .padding(.bottom, 24)
        .background(LinearGradient(colors: [Color(white: 0.15), Color(white: 0.09)], startPoint: .top, endPoint: .bottom))
        .foregroundColor(.white)
        .ignoresSafeArea()
        .fixedSize()
    }
}

private struct EditorView: View {
    @ObservedObject var model: SettingsModel
    let close: () -> Void
    private let hints = ["Your name", "Your job or title", "Anything else (optional)"]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(text: "Your text")
            VStack(spacing: 8) {
                ForEach(0..<TickerSettings.lineCount, id: \.self) { index in
                    TextRow(text: $model.settings.lines[index].text, icon: $model.settings.lines[index].icon,
                            icons: TickerSettings.icons, hint: hints[index], isPicking: model.isPicking(index))
                }
            }
            SectionTitle(text: "Buttons on the Touch Bar").padding(.top, 8)
            HStack(spacing: 18) {
                TextRow(text: $model.settings.exitTitle, icon: $model.settings.exitIcon, icons: TickerSettings.exitIcons,
                        hint: "Icon only", isPicking: model.isPicking(TickerSettings.lineCount), limit: TickerSettings.exitTitleLimit)
                    .frame(width: 220)
                    .accessibilityElement(children: .contain)
                    .accessibilityLabel("Exit button")
                Picker("Exit button side", selection: $model.settings.exitOnRight) {
                    Text("Left").tag(false)
                    Text("Right").tag(true)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 130)
                Spacer()
                Toggle("Show theme button", isOn: $model.settings.showThemeButton)
                    .toggleStyle(.checkbox)
                    .font(.system(size: 13))
                    .tint(Color(white: 0.75))
            }
            SectionTitle(text: "Theme").padding(.top, 8)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4), spacing: 10) {
                ForEach(TickerTheme.allCases, id: \.self) { theme in
                    ThemeCard(theme: theme, selected: model.settings.theme == theme) { model.choose(theme) }
                }
            }
            HStack(spacing: 18) {
                Toggle("Date and time", isOn: $model.settings.showClock)
                Toggle("Battery", isOn: $model.settings.showBattery)
                Toggle("Effects", isOn: $model.settings.effects)
                Toggle("Colour", isOn: $model.settings.usesColor)
                Spacer()
                Text("Speed").foregroundColor(.quiet)
                Slider(value: $model.settings.speed, in: TickerSettings.speedRange)
                    .frame(width: 130)
                    .accessibilityLabel("Scrolling speed")
            }
            .toggleStyle(.checkbox)
            .font(.system(size: 13))
            .tint(Color(white: 0.75))
            .padding(.top, 8)
            Spacer(minLength: 0)
            HStack(spacing: 18) {
                Toggle("Start at login", isOn: Binding(get: { model.startsAtLogin }, set: { model.setLogin($0) }))
                    .toggleStyle(.checkbox)
                    .tint(Color(white: 0.75))
                Button("How it works") { withAnimation(.easeInOut(duration: 0.3)) { model.showsWelcome = true } }
                    .buttonStyle(.plain)
                    .foregroundColor(.quiet)
                Spacer()
                Link("Made by \(Credit.name) · LinkedIn", destination: Credit.link)
                    .foregroundColor(.quiet)
                    .help(Credit.link.absoluteString)
                Button("Done", action: close).buttonStyle(PillButton()).keyboardShortcut(.defaultAction)
            }
            .font(.system(size: 13))
        }
    }
}

/// An icon you can change next to some text you can edit.
private struct TextRow: View {
    @Binding var text: String
    @Binding var icon: String
    let icons: [(name: String, symbol: String)]
    let hint: String
    @Binding var isPicking: Bool
    var limit: Int?

    var body: some View {
        HStack(spacing: 12) {
            Button { isPicking = true } label: {
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .semibold))
                    .frame(width: 34, height: 28)
                    .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color.white.opacity(0.12)))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Choose icon")
            .help("Choose icon")
            .popover(isPresented: $isPicking, arrowEdge: .bottom) {
                IconGrid(icons: icons, selected: icon) {
                    icon = $0
                    isPicking = false
                }
            }
            TextField(hint, text: Binding(get: { text }, set: { text = String($0.prefix(limit ?? 200)) }))
                .textFieldStyle(.plain)
                .font(.system(size: 15))
                .accessibilityLabel(hint)
        }
        .padding(.horizontal, 8)
        .frame(height: 44)
        .modifier(Card())
    }
}

private struct IconGrid: View {
    let icons: [(name: String, symbol: String)]
    let selected: String
    let choose: (String) -> Void

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.fixed(38), spacing: 6), count: 6), spacing: 6) {
            ForEach(icons, id: \.symbol) { icon in
                Button { choose(icon.symbol) } label: {
                    Image(systemName: icon.symbol)
                        .font(.system(size: 15, weight: .semibold))
                        .frame(width: 38, height: 34)
                        .background(RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(Color.white.opacity(icon.symbol == selected ? 0.25 : 0.06)))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(icon.name)
                .help(icon.name)
            }
        }
        .padding(14)
        .frame(width: 286)
    }
}

private struct ThemeCard: View {
    let theme: TickerTheme
    let selected: Bool
    let choose: () -> Void

    var body: some View {
        Button(action: choose) {
            HStack(spacing: 10) {
                Image(systemName: theme.symbol).font(.system(size: 16, weight: .semibold)).frame(width: 24)
                Text(theme.title).font(.system(size: 14, weight: .semibold))
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity)
            .frame(height: 46)
            .modifier(Card(selected: selected))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

private struct WelcomeView: View {
    @ObservedObject var model: SettingsModel

    var body: some View {
        VStack(spacing: 26) {
            VStack(spacing: 8) {
                Text("Your name, live on your Touch Bar").font(.system(size: 26, weight: .bold))
                Text("It's already running. Look down at your keyboard.").font(.system(size: 14)).foregroundColor(.quiet)
            }
            VStack(alignment: .leading, spacing: 18) {
                tip("xmark.circle.fill", "Tap Exit", "Brings back your normal Touch Bar.")
                tip("sparkles", "Tap the theme button", "Switch themes right on the Touch Bar.")
                tip("person.crop.circle.fill", "Tap the person button", "Brings the ticker back. It's on the right of the Touch Bar.")
                tip("person.text.rectangle", "Use the menu bar icon", "Change your text, hide the ticker or quit.")
            }
            Button("Make it yours") { model.finishWelcome() }.buttonStyle(PillButton()).keyboardShortcut(.defaultAction)
        }
        .frame(maxHeight: .infinity)
    }

    private func tip(_ symbol: String, _ title: String, _ detail: String) -> some View {
        HStack(spacing: 16) {
            Image(systemName: symbol).font(.system(size: 20)).frame(width: 44, height: 44).modifier(Card())
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.system(size: 14, weight: .semibold))
                Text(detail).font(.system(size: 13)).foregroundColor(.quiet)
            }
        }
    }
}
