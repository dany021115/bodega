import AppKit
import AvoKit
import Observation
import SwiftUI
import UniformTypeIdentifiers

/// The one window: Android's screen and its bar (AN3, AN4).
@MainActor final class MainWindow: NSObject, NSWindowDelegate {
    private let android: Android
    private let window: NSWindow
    let model: Model
    private let screen = Screen()
    private let area = NSView()
    private var home: NSView!, strip: NSView!, bar: NSView!
    private var aspect: NSLayoutConstraint?
    private var stripHeight: NSLayoutConstraint!, barWidth: NSLayoutConstraint!
    private var installing = false
    /// What the close button asks the app to do.
    var onClose: (() -> Void)?

    var isVisible: Bool { window.isVisible }

    init(_ android: Android) {
        self.android = android
        model = Model(android)
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1180, height: 700),
                          styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView], backing: .buffered, defer: false)
        super.init()
        window.title = text("title")
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        // An empty one makes the title bar as tall as the tabs.
        window.toolbar = NSToolbar()
        window.toolbarStyle = .unified
        window.titlebarSeparatorStyle = .none
        window.appearance = NSAppearance(named: .darkAqua)
        window.isReleasedWhenClosed = false
        window.collectionBehavior = .fullScreenPrimary
        window.contentMinSize = NSSize(width: 760, height: 480)
        window.backgroundColor = .black
        window.delegate = self
        build()
        window.center()
        screen.hint = text("leaveFullScreen")
        screen.onEdit = { [model] in if case .app(let package) = model.tabs.place { model.editing = package } }
        screen.onEdited = { [model] in model.editing = nil }
        screen.onFiles = { [weak self] in self?.install($0) }
        model.onFailure = { [weak self] in self?.tell($0, $1) }
        follow()
    }

    // MARK: Layout

    private func build() {
        strip = NSHostingView(rootView: TabStrip(model: model))
        bar = NSHostingView(rootView: Bar(model: model) { [weak self] in self?.run($0) }
            .sheet(isPresented: Binding { [model] in model.showsSettings } set: { [model] in model.showsSettings = $0 }) { [model] in Settings(model: model) })
        let home = FileHost(rootView: Home(model: model) { [weak self] in self?.chooseFiles() })
        home.onFiles = { [weak self] in self?.install($0) }
        self.home = home
        let waiting = NSHostingView(rootView: Waiting(model: model))
        let content = NSView()
        for host in [strip, bar, home, waiting] as [NSView] { (host as? any Sizeless)?.neverSizes() }
        for view in [area, strip, bar, home, screen, waiting] as [NSView] { view.translatesAutoresizingMaskIntoConstraints = false }
        for view in [screen, waiting, home] { area.addSubview(view) }
        for view in [area, bar, strip] as [NSView] { content.addSubview(view) }
        window.contentView = content
        let fillWidth = screen.widthAnchor.constraint(equalTo: area.widthAnchor), fillHeight = screen.heightAnchor.constraint(equalTo: area.heightAnchor)
        // Weaker than the window's own size, which a turned picture must not change.
        fillWidth.priority = .init(490)
        fillHeight.priority = .init(490)
        stripHeight = strip.heightAnchor.constraint(equalToConstant: 52)
        barWidth = bar.widthAnchor.constraint(equalToConstant: 56)
        var constraints = [
            strip.topAnchor.constraint(equalTo: content.topAnchor), strip.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            strip.trailingAnchor.constraint(equalTo: content.trailingAnchor), stripHeight!,
            area.leadingAnchor.constraint(equalTo: content.leadingAnchor), area.topAnchor.constraint(equalTo: strip.bottomAnchor),
            area.bottomAnchor.constraint(equalTo: content.bottomAnchor), area.trailingAnchor.constraint(equalTo: bar.leadingAnchor),
            bar.trailingAnchor.constraint(equalTo: content.trailingAnchor), bar.topAnchor.constraint(equalTo: strip.bottomAnchor),
            bar.bottomAnchor.constraint(equalTo: content.bottomAnchor), barWidth!,
            screen.centerXAnchor.constraint(equalTo: area.centerXAnchor), screen.centerYAnchor.constraint(equalTo: area.centerYAnchor),
            screen.widthAnchor.constraint(lessThanOrEqualTo: area.widthAnchor), screen.heightAnchor.constraint(lessThanOrEqualTo: area.heightAnchor),
            fillWidth, fillHeight,
        ]
        for view in [home, waiting] as [NSView] {
            constraints += [view.leadingAnchor.constraint(equalTo: area.leadingAnchor), view.trailingAnchor.constraint(equalTo: area.trailingAnchor),
                            view.topAnchor.constraint(equalTo: area.topAnchor), view.bottomAnchor.constraint(equalTo: area.bottomAnchor)]
        }
        self.waiting = waiting
        NSLayoutConstraint.activate(constraints)
    }

    private var waiting: NSView!
    private var shown: (place: Place, ready: Bool, turn: Turn)?

    /// Keeps the views by the model, and asks to be told of its next change.
    private func follow() {
        let now = withObservationTracking {
            (place: model.tabs.place, ready: model.isReady, turn: model.turn, drawn: model.drawn, writing: model.writing, editing: model.editing)
        } onChange: { [weak self] in
            Task { @MainActor in self?.follow() }
        }
        home.isHidden = now.place != .home
        waiting.isHidden = now.ready && now.drawn
        screen.isHidden = now.place == .home || !now.ready
        if shown?.ready != now.ready { if now.ready { attach() } else { screen.engine = nil } }
        if shown?.turn != now.turn {
            screen.turn = now.turn
            fit()
        }
        if shown?.place != now.place {
            screen.releaseKeys()
            window.makeFirstResponder(now.place == .home ? nil : screen)
            fitFullScreen()
        }
        shown = (now.place, now.ready, now.turn)
        screen.controlsFile = model.controlsFile
        screen.writing = now.writing
        screen.controls.edit(now.editing != nil && now.place == .app(now.editing!) && now.ready)
    }

    /// The picture keeps its shape, whatever the window's.
    private func fit() {
        aspect?.isActive = false
        aspect = screen.widthAnchor.constraint(equalTo: screen.heightAnchor, multiplier: model.turn.isSideways ? 9.0 / 16 : 16.0 / 9)
        aspect?.isActive = true
    }

    /// In full screen, a game has it all; Bodega's home keeps the tabs and the bar.
    private func fitFullScreen() {
        let full = window.styleMask.contains(.fullScreen)
        let alone = full && model.tabs.place != .home
        window.toolbar?.isVisible = !full
        strip.isHidden = alone
        bar.isHidden = alone
        stripHeight.constant = alone ? 0 : 52
        barWidth.constant = alone ? 0 : 56
        if alone { screen.showHint() }
    }

    func windowDidEnterFullScreen(_ notification: Notification) { fitFullScreen() }
    func windowWillExitFullScreen(_ notification: Notification) { window.toolbar?.isVisible = true }
    func windowDidExitFullScreen(_ notification: Notification) { fitFullScreen() }

    // MARK: State

    func show() {
        NSApp.setActivationPolicy(.regular)
        window.makeKeyAndOrderFront(nil)
        if model.tabs.place != .home { window.makeFirstResponder(screen) }
        NSApp.activate()
    }

    func hide() { window.orderOut(nil) }

    func statusChanged(_ status: VMStatus) { model.statusChanged(status) }

    /// Shows an app in its tab, starting Android if needed.
    func open(_ package: String) async throws { try await model.open(package) }

    private func attach() {
        screen.onFrame = { [model] in model.drawn = true }
        screen.engine = Engine(android.controlSocket)
        if screen.engine == nil { tell(text("failed"), Failure(android.controlSocket)) }
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool { onClose?(); return false }
    func windowDidResignKey(_ notification: Notification) { screen.releaseKeys() }

    // MARK: The bar

    private func press(_ code: Int) { screen.engine?.send("key \(code) 1"); screen.engine?.send("key \(code) 0") }

    private func run(_ action: Bar.Action) {
        switch action {
        case .back: press(158)
        case .home: model.choose(.android)
        case .recent: model.attempt("failed") { try await $0.showRecent() }
        case .controls:
            if model.editing != nil { model.editing = nil } else { DispatchQueue.main.async { [screen] in screen.controls.popMenu() } }
        case .rotate: model.attempt("failed") { [turn = model.turn] in try await $0.rotate(from: turn) }
        case .louder: press(115)
        case .quieter: press(114)
        case .mute: press(113)
        case .shake: screen.engine?.send("shake")
        case .folder: do { try android.showFolder() } catch { tell(text("failed"), error) }
        case .trim: model.attempt("failed") { try await $0.trim() }
        case .screenshot:
            do { NSWorkspace.shared.activateFileViewerSelecting([try saveScreenshot()]) } catch { tell(text("screenshotFailed"), error) }
        case .fullScreen: window.toggleFullScreen(nil)
        case .install: chooseFiles()
        case .settings: model.showsSettings = true
        }
    }

    func saveScreenshot() throws -> URL {
        guard let png = screen.png() else { throw Failure(text("stopped")) }
        let folder = android.home.appending(path: "shared/Screenshots", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let name = DateFormatter()
        name.locale = Locale(identifier: "en_US_POSIX")
        name.dateFormat = "yyyyMMdd-HHmmss"
        let file = folder.appending(path: "Android-\(name.string(from: .now)).png")
        try png.write(to: file)
        return file
    }

    private func chooseFiles() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = packageExtensions.compactMap { UTType(filenameExtension: $0) }
        panel.allowsMultipleSelection = true
        panel.beginSheetModal(for: window) { [weak self] in if $0 == .OK { self?.install(panel.urls) } }
    }

    private func install(_ files: [URL]) {
        guard !installing, !files.isEmpty else { return }
        installing = true
        Task {
            for file in files {
                window.title = "\(text("installing")) \(file.lastPathComponent)"
                do { try await android.install(file.path) { _ in } } catch { tell("\(text("installFailed")) \(file.lastPathComponent)", error) }
            }
            window.title = text("title")
            installing = false
        }
    }

    private func tell(_ title: String, _ error: any Error) {
        let alert = NSAlert()
        alert.messageText = title
        if let problem = (error as? InstallFailure)?.problem, problem != .other {
            alert.informativeText = text("problem.\(problem.rawValue)")
        } else {
            alert.informativeText = error.localizedDescription
        }
        alert.beginSheetModal(for: window)
    }

    /// Asked once: whether Android stops with the window (AN8).
    func askOnClose() async -> Bool {
        let alert = NSAlert()
        alert.messageText = text("closeTitle")
        alert.informativeText = text("closeText")
        alert.addButton(withTitle: text("closeStop"))
        alert.addButton(withTitle: text("closeKeep"))
        return await alert.beginSheetModal(for: window) == .alertFirstButtonReturn
    }
}

/// SwiftUI views fill what the window gives them, under its title bar too,
/// and never size it.
@MainActor private protocol Sizeless { func neverSizes() }
extension NSHostingView: Sizeless {
    fileprivate func neverSizes() {
        sizingOptions = []
        safeAreaRegions = []
    }
}

/// The home also takes the files dropped on it.
private final class FileHost<Content: View>: NSHostingView<Content> {
    var onFiles: (([URL]) -> Void)?

    required init(rootView: Content) {
        super.init(rootView: rootView)
        registerForDraggedTypes([.fileURL])
    }

    required init?(coder: NSCoder) { fatalError() }

    override func draggingEntered(_ sender: any NSDraggingInfo) -> NSDragOperation { droppedPackages(sender).isEmpty ? [] : .copy }
    override func draggingUpdated(_ sender: any NSDraggingInfo) -> NSDragOperation { draggingEntered(sender) }

    override func performDragOperation(_ sender: any NSDraggingInfo) -> Bool {
        onFiles?(droppedPackages(sender))
        return true
    }
}
