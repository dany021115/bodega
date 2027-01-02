import AppKit
import AvoKit

// BodegaAndroid --home <folder> [--headless | --background] [--open <package>]
// BodegaAndroid --home <folder> --import <image.zip>
// BodegaAndroid --home <folder> --image-url <build> <file>
//
// --background: the window waits for `open`, and Android for what needs it.
var arguments = Array(CommandLine.arguments.dropFirst())
func option(_ name: String) -> String? {
    guard let at = arguments.firstIndex(of: name), at + 1 < arguments.count else { return nil }
    return arguments[at + 1]
}

guard let folder = option("--home"), folder.hasPrefix("/") else {
    FileHandle.standardError.write(Data("usage: BodegaAndroid --home <folder> [--headless] [--open <package>] [--import <image.zip>]\n".utf8))
    exit(64)
}
let home = URL(filePath: folder, directoryHint: .isDirectory)
signal(SIGPIPE, SIG_IGN)
umask(0o077)

func fail(_ error: any Error) -> Never {
    FileHandle.standardError.write(Data((error.localizedDescription + "\n").utf8))
    exit(1)
}

if let build = option("--image-url"), let file = arguments.last {
    Task {
        do { print(try await Android.imageURL(build: build, file: file)); exit(0) } catch { fail(error) }
    }
    dispatchMain()
}

if let zip = option("--import") {
    Task {
        do {
            try await Android.importImage(zip, home: home) { print(String(format: "%.3f", $0)); fflush(stdout) }
            exit(0)
        } catch { fail(error) }
    }
    dispatchMain()
}

@MainActor final class App: NSObject, NSApplicationDelegate {
    private let headless = arguments.contains("--headless")
    private let background = arguments.contains("--background")
    private var android: Android!
    private var window: MainWindow?
    private var server: Server?
    private var terminate: (any DispatchSourceSignal)?
    private var state: URL { home.appending(path: "state.json") }
    /// `stop` or `keep`: what closing the window does to Android, once asked.
    private var choice: URL { home.appending(path: "on-close") }

    func applicationDidFinishLaunching(_ notification: Notification) {
        do { try start() } catch { fail(error) }
    }

    private func start() throws {
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
        // Never a second Android on the same folder (AN3): the first shows its window.
        let lock = Darwin.open(home.appending(path: ".lock").path, O_CREAT | O_RDWR | O_CLOEXEC, 0o600)
        guard lock >= 0, flock(lock, LOCK_EX | LOCK_NB) == 0 else {
            let running = (try? Data(contentsOf: state)).flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }
            var request: [String: Any] = ["cmd": "open"]
            if let package = option("--open") { request["package"] = package }
            let answer = (running?["socket"] as? String).flatMap { Server.ask($0, request) }
            exit(answer?["done"] == nil ? 1 : 0)
        }
        let android = try Android(home: home)
        self.android = android
        server = try Server(android.paths.runtime.appending(path: "bodega.sock").path) { [weak self] request, reply in
            guard let self else { throw Failure("closing") }
            return try await self.answer(request, reply)
        }
        let info: [String: Any] = ["pid": ProcessInfo.processInfo.processIdentifier, "socket": server!.path]
        try JSONSerialization.data(withJSONObject: info).write(to: state, options: .atomic)
        watchTermination()
        if !headless {
            let window = MainWindow(android)
            window.onClose = { [weak self] in self?.close() }
            self.window = window
            buildMenu()
            if !background { window.show() }
        }
        Task {
            await android.connect()
            Task { for await status in await android.core.statusChanges() { self.window?.statusChanged(status) } }
            if !background { try? await self.open(option("--open")) }
        }
    }

    private func open(_ package: String?) async throws {
        window?.show()
        guard let package else { return try await android.start() }
        if let window { return try await window.open(package) }
        try await android.start()
        try await android.open(package)
    }

    private func answer(_ request: [String: Any], _ reply: @escaping Server.Reply) async throws -> [String: Any] {
        let package = request["package"] as? String
        if let pid = request["owner"] as? Int32 { follow(pid) }
        switch request["cmd"] as? String {
        case "status":
            let status = await android.core.status()
            return ["state": status.state.rawValue, "detail": status.detail ?? "", "window": window?.isVisible ?? false,
                    "renderer": status.renderer.map { "\($0)" } ?? ""]
        case "start":
            try await android.start()
        // Bodega's own window (AN19): these never show ours.
        case "ui":
            return try model.summary.merging(["window": window?.isVisible ?? false]) { $1 }
        case "choose":
            let place = request["place"] as? String ?? "home"
            try await model.go(place == "home" ? .home : place == "android" ? .android : .app(place))
        case "leave":
            if window?.isVisible != true { try await model.leave() }
        case "back":
            try await model.comeBack()
        case "recent":
            try await android.showRecent()
        case "rotate":
            try await android.rotate(from: model.turn)
        case "trim":
            try await android.trim()
        case "folder":
            try await android.showFolder()
        case "hide":
            window?.hide()
            NSApp.setActivationPolicy(.accessory)
        case "settings":
            return try await model.settings()
        case "configure":
            try await model.configure(request)
            return try await model.settings()
        case "restart":
            try model.restart()
        case "open":
            try await open(package)
        case "install":
            guard let path = request["path"] as? String else { throw Failure("no path") }
            try await android.install(path) { reply(["phase": $0.phase.rawValue, "fraction": $0.fraction ?? NSNull(), "package": $0.package ?? ""]) }
        case "uninstall":
            try await android.start()
            try await android.uninstall(package ?? "")
        case "google-status":
            return ["installed": await android.googleAppsInstalled()]
        case "google-install":
            try await android.installGoogleApps(request["path"] as? String) { reply(["phase": $0.phase.rawValue, "fraction": $0.overall ?? NSNull()]) }
        case "google-cancel":
            try await android.cancelGoogleApps()
        case "google-remove":
            try await android.removeGoogleApps { reply(["phase": $0.phase.rawValue, "fraction": $0.overall ?? NSNull()]) }
        case "close":
            try await android.close(package ?? "")
        case "screenshot":
            guard let window else { throw Failure("no window") }
            return ["path": try window.saveScreenshot().path]
        case "stop":
            try await android.stop()
        case "quit":
            Task { try? await Task.sleep(for: .milliseconds(200)); await end(); exit(0) }
        case let other:
            throw Failure("unknown command: \(other ?? "")")
        }
        return [:]
    }

    private var model: Model {
        get throws {
            guard let window else { throw Failure("no window") }
            return window.model
        }
    }

    // MARK: Closing (AN8)

    private var owner: (pid: Int32, watch: any DispatchSourceProcess)?

    /// Bodega shows Android in its own window: when Bodega ends, however it
    /// ends, nothing would be left to see or stop it by.
    private func follow(_ pid: Int32) {
        guard owner?.pid != pid, pid > 0 else { return }
        owner?.watch.cancel()
        let watch = DispatchSource.makeProcessSource(identifier: pid, eventMask: .exit, queue: .main)
        watch.setEventHandler { Task { @MainActor [weak self] in
            guard let self, window?.isVisible != true, (try? String(contentsOf: choice, encoding: .utf8)) != "keep" else { return }
            await end()
            exit(0)
        } }
        watch.activate()
        owner = (pid, watch)
    }

    private func close() {
        Task {
            var stops = (try? String(contentsOf: choice, encoding: .utf8)).map { $0 == "stop" }
            if stops == nil {
                stops = await window?.askOnClose()
                try? (stops == true ? "stop" : "keep").write(to: choice, atomically: true, encoding: .utf8)
            }
            window?.hide()
            if stops == true { await end(); exit(0) } else { NSApp.setActivationPolicy(.accessory) }
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        window?.show()
        return false
    }

    private var ending: Task<Void, Never>?

    /// Android writes what it has and powers off first. Our own ways out call
    /// this and exit: `terminate` from a task would wait for the main queue
    /// that the task itself holds.
    private func end() async {
        if ending == nil {
            window?.hide()
            ending = Task {
                await android.core.powerOffForExit(within: .seconds(15))
                try? FileManager.default.removeItem(at: state)
            }
        }
        await ending?.value
    }

    /// Quit in the menu, and the Mac's own logout.
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        Task { await end(); NSApp.reply(toApplicationShouldTerminate: true) }
        return .terminateLater
    }

    private func buildMenu() {
        let main = NSMenu()
        let app = NSMenu(), view = NSMenu(title: text("view"))
        app.addItem(withTitle: text("quit"), action: #selector(NSApplication.terminate), keyEquivalent: "q")
        view.addItem(withTitle: text("closeWindow"), action: #selector(NSWindow.performClose), keyEquivalent: "w")
        view.addItem(withTitle: text("fullScreen"), action: #selector(NSWindow.toggleFullScreen), keyEquivalent: "f").keyEquivalentModifierMask = [.command, .control]
        for menu in [app, view] {
            let item = main.addItem(withTitle: menu.title, action: nil, keyEquivalent: "")
            item.submenu = menu
        }
        NSApp.mainMenu = main
    }

    private func watchTermination() {
        signal(SIGTERM, SIG_IGN)
        let source = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
        source.setEventHandler { Task { @MainActor [weak self] in await self?.end(); exit(0) } }
        source.resume()
        terminate = source
    }
}

let app = NSApplication.shared
let delegate = MainActor.assumeIsolated { App() }
app.delegate = delegate
app.setActivationPolicy(arguments.contains("--headless") ? .prohibited : arguments.contains("--background") ? .accessory : .regular)
app.run()
