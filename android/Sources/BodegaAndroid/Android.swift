import AppKit
import AvoADB
import AvoDaemonCore
import AvoKit
import AvoPackages

/// Android, run by Avo's core inside this process. Everything it writes is
/// under `home`, but its sockets, whose paths must be short.
final class Android: NSObject, AvoClientXPC, @unchecked Sendable {
    /// Android's screen for a height: the same size of things in all of them.
    static func screen(height: Int) -> DisplayRequest {
        DisplayRequest(width: UInt32(height * 16 / 9), height: UInt32(height), dpi: UInt32(height * 240 / 900))
    }

    /// For the next start.
    static func setScreen(height: Int) { VMConfig.fixedAndroidScreen = screen(height: height) }

    /// The project whose Google apps package fits the pinned Android (AN12).
    static let googleApps = "https://github.com/MindTheGapps/17.0.0-arm64/releases/latest"

    let home: URL
    let paths: AvoPaths
    let core: DaemonCore
    private let vmm: VMMEngine
    private let id = UUID()
    private let lock = NSLock()
    private var listeners: [UUID: (DaemonEvent) -> Void] = [:]
    /// The screen Android started with, to know what waits for a restart.
    private var booted: DisplayRequest?
    /// The installed apps, at the start and when they change.
    var onApps: (([AppRecord]) -> Void)?

    var controlSocket: String { paths.runtime.appending(path: "control.sock").path }

    init(home: URL) throws {
        self.home = home
        // Short, private to the user, and one per Bodega folder.
        let tag = String(home.path.utf8.reduce(UInt64(5381)) { $0 &* 33 ^ UInt64($1) } & 0xffffff, radix: 16)
        paths = AvoPaths(home: home, temporaryDirectory: FileManager.default.temporaryDirectory.appending(path: "bda-\(tag)"))
        try paths.createDirectories()
        try paths.validateSocketPaths()
        setenv("AVO_GPU_CACHE_DIR", home.appending(path: "Library/Caches/Avo/gpu-cache").path, 1)
        Self.setScreen(height: Saved.load(home).height)
        try Self.closedConfig(home: home, paths: paths).save(to: paths.config)

        let key = try ADBKey.loadOrCreate(at: paths.adbKey)
        let paths = self.paths
        vmm = VMMEngine(executable: Bundle.main.bundleURL.appending(path: "Contents/MacOS/avo-vmm"), images: paths.images, adbKey: key,
                        avoVersion: "1.1.2")
        core = DaemonCore(.init(paths: paths, engine: vmm, adbKey: key, profiles: DeviceProfileCatalog(profiles: [.avo]),
                                host: .current(), shortcuts: ShortcutManager(builder: nil, paths: paths), softwareVersion: "1.1.2",
                                loadImage: { try CuttlefishImage.prepareStart(paths: paths, override: nil) }))
        super.init()
    }

    /// What Bodega does not offer yet stays off (AN11), and Android is not
    /// paused for having no window of Avo's.
    private static func closedConfig(home: URL, paths: AvoPaths) throws -> VMConfig {
        var config = (try? VMConfig.load(from: paths.config)) ?? .recommended(for: .current())
        let shared = home.appending(path: "shared", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: shared, withIntermediateDirectories: true)
        config.shareFolder = true
        config.sharedFolderPath = shared.path
        config.camerasEnabled = false
        config.microphoneEnabled = false
        config.shareLocation = false
        config.bluetoothEnabled = false
        config.shareMacBluetooth = false
        config.shareClipboard = false
        config.adbEnabled = false
        config.emulateHardware = false
        config.rooted = false
        config.createDesktopAlias = false
        config.addToDock = false
        config.translationAtStartup = false
        config.autoPauseMinutes = 0
        config.balloonWhenIdle = false
        return config
    }

    func connect() async {
        await core.start()
        _ = await core.register(id, role: .controlPanel, proxy: ClientProxy(self))
        let core = self.core, vmm = self.vmm
        Task { [weak self] in
            var running = false
            for await status in await core.statusChanges() {
                if status.state == .starting { self?.booted = VMConfig.fixedAndroidScreen }
                if status.state == .running, !running { await self?.quiet() }
                running = status.state == .running
            }
        }
        await appsChanged()
        Task { for await renderer in vmm.renderer { await core.vm.setRenderer(renderer) } }
        // Avo's queue holds what nobody takes; the window reads the engine itself (Engine.swift).
        Task { for await _ in vmm.frames {} }
        // Past Avo's policy: web, mail, telephone and map links only.
        Task { for await url in vmm.links { await MainActor.run { _ = NSWorkspace.shared.open(url) } } }
        // The Mac's clock, languages and appearance, once a minute while Android runs.
        Task {
            while true {
                if await core.status().state == .running { await vmm.setMacState(await Self.macState()) }
                try? await Task.sleep(for: .seconds(60))
            }
        }
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { _ in
            Task { await core.macWoke() }
        }
    }

    /// The UWB radio this machine lacks, whose failure takes a heavy bug report
    /// at each boot, and the notice over the first full screen game.
    private func quiet() async {
        _ = try? await shell("su 0 cmd uwb disable-uwb; settings put secure immersive_mode_confirmations confirmed")
    }

    @MainActor private static func macState() -> MacState {
        NSTimeZone.resetSystemTimeZone()
        let cycle = Locale.autoupdatingCurrent.hourCycle
        return MacState(dark: NSApp.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua, timeZone: TimeZone.current.identifier,
                        uses24HourClock: cycle == .zeroToTwentyThree || cycle == .oneToTwentyFour,
                        languages: Locale.preferredLanguages, battery: nil)
    }

    // MARK: Apps and settings

    private func appsChanged() async {
        onApps?(await core.apps())
        await saveApps()
    }

    /// `<home>/apps.json`, for Bodega while this app is closed: the apps with
    /// their name, icon file, whether it is a game, and when it was last played.
    func saveApps() async {
        let played = Saved.load(home).played
        let list: [[String: Any]] = await core.apps().filter { $0.launchable && !$0.systemApp }.map { app in
            let icon = paths.icon(for: app.package).path
            var entry: [String: Any] = ["package": app.package, "label": app.displayName, "game": app.isGame == true]
            if FileManager.default.fileExists(atPath: icon) { entry["icon"] = String(icon.dropFirst(home.path.count + 1)) }
            if let date = played[app.package] { entry["played"] = Int(date.timeIntervalSince1970) }
            return entry
        }
        guard let data = try? JSONSerialization.data(withJSONObject: list) else { return }
        try? data.write(to: home.appending(path: "apps.json"), options: .atomic)
    }

    func configure(_ config: VMConfig) async throws {
        let result = try await core.updateConfiguration(config, client: id)
        let errors = result.issues.filter { $0.severity == .error }
        if !errors.isEmpty { throw Failure(errors.map(\.message).joined(separator: "\n")) }
    }

    func needsRestart() async -> Bool {
        let status = await core.status()
        guard status.state != .stopped, status.state != .failed else { return false }
        return await core.configurationSnapshot().pendingRestart || booted != VMConfig.fixedAndroidScreen
    }

    func restart() async throws { try await core.restartVMFromMenuBar() }

    // MARK: What it does

    func start() async throws { try await core.startVMFromMenuBar() }
    func stop() async throws { try await core.stopVMFromMenuBar() }

    /// A shell command as Android's shell user.
    @discardableResult func shell(_ command: String) async throws -> String {
        let stream = try await core.vm.adbConnection().open("exec:" + command)
        return String(decoding: try await stream.readAll(), as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func isPackage(_ name: String) -> Bool { name.wholeMatch(of: #/[A-Za-z0-9_]+(\.[A-Za-z0-9_]+)+/#) != nil }

    func open(_ package: String) async throws {
        guard Self.isPackage(package) else { throw Failure("not a package: \(package)") }
        let main = "-a android.intent.action.MAIN -c android.intent.category.LAUNCHER"
        let answer = try await shell("a=$(cmd package resolve-activity --brief \(main) \(package) | tail -n 1); case \"$a\" in */*) am start \(main) -n \"$a\" 2>&1;; *) echo Error: no activity;; esac")
        if answer.contains("Error") { throw Failure(answer) }
    }

    func close(_ package: String) async throws { try await core.forceStop(package, client: id) }

    /// Android's own home, which pauses the app in front.
    func goHome() async throws { try await shell("input keyevent KEYCODE_HOME") }

    /// The engine's keyboard has no key for it.
    func showRecent() async throws { try await shell("input keyevent KEYCODE_APP_SWITCH") }
    /// Frees the memory of the apps in the background; the one that shows stays.
    func trim() async throws { try await shell("am kill-all") }

    /// Its screenshots and what it shares with the Mac.
    @MainActor func showFolder() throws {
        let shots = home.appending(path: "shared/Screenshots", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: shots, withIntermediateDirectories: true)
        NSWorkspace.shared.open(shots)
    }

    func rotate(from turn: Turn) async throws { try await shell("cmd window user-rotation lock \(turn.isSideways ? 0 : 1)") }

    func install(_ path: String, progress: @escaping (InstallProgress) -> Void) async throws {
        let request = InstallRequest(path: path)
        let fd = Darwin.open(path, O_RDONLY)
        guard fd >= 0 else { throw Failure(String(cString: strerror(errno))) }
        let listener = listen { if case .installProgress(let p) = $0, p.id == request.id { progress(p) } }
        defer { unlisten(listener) }
        do {
            try await core.install(request, file: OwnedDescriptor(fd), client: id)
        } catch {
            throw InstallFailure(problem: InstallFailure.Problem(URL(filePath: path), error), errorDescription: error.localizedDescription)
        }
    }

    func uninstall(_ package: String) async throws {
        guard Self.isPackage(package) else { throw Failure("not a package: \(package)") }
        try await core.uninstall(package, client: id)
    }

    func googleAppsInstalled() async -> Bool { (try? await core.googleAppsStatus(client: id))?.installed == true }

    /// From the project's latest release, checked against its digest, or from
    /// the package at `path`, which the caller has checked.
    func installGoogleApps(_ path: String?, progress: @escaping (GoogleAppsProgress) -> Void) async throws {
        var source = GoogleAppsInstallRequest.Source.github(url: Self.googleApps)
        if let path {
            // Avo takes packages from its own cache only.
            let copy = paths.googleAppsCache.appending(path: "local.zip")
            try FileManager.default.createDirectory(at: paths.googleAppsCache, withIntermediateDirectories: true)
            try? FileManager.default.removeItem(at: copy)
            try FileManager.default.copyItem(at: URL(filePath: path), to: copy)
            source = .local(path: copy.path)
        }
        try await googleApps(progress) { [source] in try await $0.installGoogleApps(GoogleAppsInstallRequest(id: $1, source: source), client: $2) }
    }

    func removeGoogleApps(progress: @escaping (GoogleAppsProgress) -> Void) async throws {
        try await googleApps(progress) { try await $0.removeGoogleApps($1, client: $2) }
    }

    func cancelGoogleApps() async throws { try await core.cancelGoogleApps(client: id) }

    private func googleApps(_ progress: @escaping (GoogleAppsProgress) -> Void, _ work: (DaemonCore, UUID, UUID) async throws -> Void) async throws {
        let run = UUID()
        let listener = listen { if case .googleAppsProgress(let p) = $0, p.id == run { progress(p) } }
        defer { unlisten(listener) }
        try await work(core, run, id)
    }

    /// Where the build server has the image's zip, for some minutes.
    static func imageURL(build: String, file: String) async throws -> URL {
        try await AndroidBuildClient(source: .standard).signedURL(file, build: build)
    }

    /// Unpacks the image Bodega downloaded and checked, for the next start.
    static func importImage(_ zip: String, home: URL, progress: @escaping @Sendable (Double) -> Void) async throws {
        let paths = AvoPaths(home: home)
        let store = AndroidImageStore(paths: paths)
        let installer = AndroidImageInstaller(store: store, client: AndroidBuildClient(source: .standard))
        let image = try await installer.importImage(try installer.inspect(URL(filePath: zip))) {
            if case .unpacking(let fraction) = $0 { progress(fraction) }
        }
        try store.select(image)
    }

    // MARK: Avo's events

    private func listen(_ body: @escaping (DaemonEvent) -> Void) -> UUID {
        let key = UUID()
        lock.withLock { listeners[key] = body }
        return key
    }

    private func unlisten(_ key: UUID) { lock.withLock { listeners[key] = nil } }

    func handleEvent(_ event: Data) {
        guard let event = try? AvoXPC.decode(DaemonEvent.self, from: event) else { return }
        for body in lock.withLock({ Array(listeners.values) }) { body(event) }
        switch event {
        case .appInstalled, .appRemoved: Task { await appsChanged() }
        default: break
        }
    }

    func setSurfaces(_ displayID: UInt32, surfaces: [IOSurface]) {}
    func present(_ displayID: UInt32, surfaceIndex: Int, sequence: UInt64) {}
}

struct Failure: LocalizedError {
    let errorDescription: String?
    init(_ text: String) { errorDescription = text }
}

/// Why a package was not installed, as a code Bodega and the window word (AN5).
struct InstallFailure: LocalizedError {
    enum Problem: String {
        case damaged, encrypted, only32, onlyX86, newerAndroid, noSpace, other

        init(_ file: URL, _ error: any Error) {
            do {
                let abis = try PackageArchive(url: file).summary.compatibility.map { issue -> Problem in
                    switch issue {
                    case .noArm64Code(let abis): abis.contains { $0.hasPrefix("armeabi") } ? .only32 : .onlyX86
                    case .requiresNewerAndroid: .newerAndroid
                    }
                }
                let said = "\(error) \(error.localizedDescription)"
                self = abis.first ?? (said.contains("INSUFFICIENT_STORAGE") || said.contains("out of storage") ? .noSpace : .other)
            } catch PackageError.encrypted {
                self = .encrypted
            } catch is PackageError {
                self = .damaged
            } catch {
                self = .other
            }
        }
    }

    let problem: Problem
    let errorDescription: String?
}
