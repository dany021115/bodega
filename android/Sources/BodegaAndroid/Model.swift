import AppKit
import AvoKit
import Observation

/// The interface's own settings, which are not Avo's: `<home>/window.json`.
struct Saved: Codable {
    var played: [String: Date] = [:]
    var height = 900

    static func url(_ home: URL) -> URL { home.appending(path: "window.json") }
    static func load(_ home: URL) -> Saved { (try? JSONDecoder().decode(Saved.self, from: Data(contentsOf: url(home)))) ?? Saved() }
    func save(_ home: URL) { try? JSONEncoder().encode(self).write(to: Self.url(home), options: .atomic) }
}

@MainActor @Observable final class Model {
    @ObservationIgnored let android: Android
    private(set) var tabs = Tabs()
    private(set) var state = VMState.stopped
    private(set) var detail: String?
    private(set) var apps: [AppRecord] = []
    private(set) var google = false
    private(set) var turn = Turn()
    /// Android's keyboard is up: what is typed is text (AN6).
    private(set) var writing = false
    /// The game whose controls are being placed.
    var editing: String?
    private(set) var saved: Saved
    var search = ""
    var showsSettings = false
    /// The first picture of this start came.
    var drawn = false
    @ObservationIgnored private var icons: [String: NSImage] = [:]
    @ObservationIgnored private var washes: [String: [CGColor]] = [:]
    @ObservationIgnored private var watching: Task<Void, Never>?
    /// The window's: a failure said in a sheet.
    @ObservationIgnored var onFailure: ((String, any Error) -> Void)?

    static let store = "com.android.vending"

    init(_ android: Android) {
        self.android = android
        saved = .load(android.home)
        android.onApps = { [weak self] apps in Task { @MainActor in self?.take(apps) } }
    }

    private func take(_ all: [AppRecord]) {
        icons = [:]
        washes = [:]
        google = all.contains { $0.package == Self.store }
        known = Set(all.filter(\.launchable).map(\.package))
        labels = Dictionary(uniqueKeysWithValues: all.map { ($0.package, $0.displayName) })
        // Android's own ones are in the whole Android.
        apps = all.filter { $0.launchable && !$0.systemApp }
    }

    @ObservationIgnored private var known: Set<String> = []
    @ObservationIgnored private var labels: [String: String] = [:]

    func label(_ package: String) -> String { labels[package] ?? package }

    func icon(_ package: String) -> NSImage? {
        if let icon = icons[package] { return icon }
        let icon = NSImage(contentsOf: android.paths.icon(for: package))
        icons[package] = icon
        return icon
    }

    /// The mean colours of the icon's top left and bottom right halves, for its card.
    func colors(_ package: String) -> [CGColor] {
        if let known = washes[package] { return known }
        let side = 32
        guard let icon = icon(package)?.cgImage(forProposedRect: nil, context: nil, hints: nil),
              let small = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return [] }
        small.draw(icon, in: CGRect(x: 0, y: 0, width: side, height: side))
        guard let pixels = small.data?.assumingMemoryBound(to: UInt8.self) else { return [] }
        var sums = [SIMD4<Double>](repeating: .zero, count: 2)
        for y in 0..<side {
            for x in 0..<side {
                let p = pixels + (y * side + x) * 4
                sums[x + y < side ? 0 : 1] += SIMD4(Double(p[0]), Double(p[1]), Double(p[2]), Double(p[3]))
            }
        }
        // Premultiplied: over the sum of alphas, what is transparent does not count.
        let found = sums.map { let c = $0 / max($0.w, 1); return CGColor(srgbRed: c.x, green: c.y, blue: c.z, alpha: 1) }
        washes[package] = found
        return found
    }

    var recent: [AppRecord] {
        Array(apps.filter { saved.played[$0.package] != nil }.sorted { saved.played[$0.package]! > saved.played[$1.package]! }.prefix(3))
    }

    var found: [AppRecord] { search.isEmpty ? apps : apps.filter { $0.displayName.localizedStandardContains(search) } }

    var isReady: Bool { state == .running || state == .suspended || state == .suspending }

    // MARK: Android's state

    func statusChanged(_ status: VMStatus) {
        state = status.state
        detail = status.detail
        if isReady {
            watch()
        } else {
            watching?.cancel()
            watching = nil
            drawn = false
            if state != .starting { tabs = Tabs() }
        }
    }

    private func watch() {
        guard watching == nil else { return }
        watching = Task { [weak self, android] in
            // ponytail: asks once a second; a listener inside Android if it ever shows in the CPU.
            while !Task.isCancelled {
                if let answer = try? await android.shell("dumpsys window displays | grep -m1 -o 'mCurrentRotation=ROTATION_[0-9]*'; dumpsys input_method | grep -m1 -o 'mInputShown=[a-z]*'; am stack list"), !Task.isCancelled {
                    self?.look(answer)
                }
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    private func look(_ answer: String) {
        if let turned = answer.firstMatch(of: #/ROTATION_(\d+)/#), let degrees = Int(turned.1) {
            let new = Turn(quarter: degrees / 90 % 4)
            if new != turn { turn = new }
        }
        let writes = answer.contains("mInputShown=true")
        if writes != writing { writing = writes }
        var next = tabs
        next.follow(Tasks(answer), known: known)
        if next != tabs { tabs = next }
        if case .app(let package) = tabs.place, package != Self.store { played(package) }
    }

    /// The time of play, to the minute: it orders the home.
    private func played(_ package: String) {
        guard Date.now.timeIntervalSince(saved.played[package] ?? .distantPast) > 60 else { return }
        saved.played[package] = .now
        saved.save(android.home)
        Task { await android.saveApps() }
    }

    /// Where the shown game's controls are kept (AN6).
    var controlsFile: URL? {
        guard case .app(let package) = tabs.place, Android.isPackage(package), !package.hasPrefix("com.android."), !package.hasPrefix("com.google.") else { return nil }
        return android.home.appending(path: "controls/\(package).json")
    }

    // MARK: Going to places

    /// Starts Android if needed.
    func open(_ package: String) async throws {
        tabs.ask(package)
        do {
            try await android.start()
            try await android.open(package)
        } catch {
            tabs.close(package)
            throw error
        }
    }

    func go(_ place: Place) async throws {
        away = nil
        switch place {
        case .home:
            tabs.place = .home
            // As on a phone: what is not seen is paused.
            if isReady { try await android.goHome() }
        case .android:
            tabs.goHome()
            try await android.start()
            try await android.goHome()
        case .app(let package):
            try await open(package)
        }
    }

    func choose(_ place: Place) {
        guard place != tabs.place else { return }
        Task { do { try await go(place) } catch { onFailure?(text(place == .home || place == .android ? "failed" : "openFailed"), error) } }
    }

    /// What showed when the user went to another section of Bodega (AN19).
    @ObservationIgnored private var away: Place?

    func leave() async throws {
        let place = tabs.place
        guard place != .home else { return }
        try await go(.home)
        away = place
    }

    func comeBack() async throws {
        guard let place = away, isReady else { return }
        if case .app(let package) = place, !tabs.apps.contains(package) { return }
        try await go(place)
    }

    func close(_ package: String) {
        tabs.close(package)
        attempt("closeFailed") { try await $0.close(package) }
    }

    func uninstall(_ package: String) {
        tabs.close(package)
        attempt("uninstallFailed") { try await $0.uninstall(package) }
    }

    func attempt(_ words: String, _ work: @escaping @Sendable (Android) async throws -> Void) {
        Task { [android] in do { try await work(android) } catch { onFailure?(text(words), error) } }
    }

    // MARK: Settings (AN17)

    static let heights = [720, 900, 1080, 1440]

    func apply(_ config: VMConfig, height: Int) async throws {
        try await android.configure(config)
        if height != saved.height {
            saved.height = height
            saved.save(android.home)
            Android.setScreen(height: height)
        }
    }

    /// The settings and what each may be, for Bodega; `restart` when one waits for it.
    func settings() async -> [String: Any] {
        let config = await android.core.configurationSnapshot().config, host = HostInfo.current()
        // The value in use is always among them.
        let with = { (all: [Int], value: Int) in Set(all + [value]).sorted() }
        return ["height": saved.height, "fps": config.fpsLimit, "memory": config.memoryMiB, "cores": config.cpuCount,
                "heights": with(Self.heights, saved.height), "fpsChoices": with(VMConfig.fpsChoices, config.fpsLimit),
                "memories": with([2, 3, 4, 6, 8, 12, 16].map { $0 * 1024 }.filter { $0 <= host.maxGuestMemoryMiB }, config.memoryMiB),
                "coreChoices": with(Array(2...max(2, host.totalCores)), config.cpuCount), "restart": await android.needsRestart()]
    }

    func configure(_ request: [String: Any]) async throws {
        var config = await android.core.configurationSnapshot().config
        config.fpsLimit = request["fps"] as? Int ?? config.fpsLimit
        config.memoryMiB = request["memory"] as? Int ?? config.memoryMiB
        config.cpuCount = request["cores"] as? Int ?? config.cpuCount
        let height = request["height"] as? Int ?? saved.height
        guard Self.heights.contains(height) || height == saved.height else { throw Failure("no such height: \(height)") }
        try await apply(config, height: height)
    }

    /// What Bodega's own window shows of it (AN19).
    var summary: [String: Any] {
        let place = switch tabs.place { case .home: "home"; case .android: "android"; case .app(let package): package }
        return ["state": state.rawValue, "detail": detail ?? "", "place": place, "turn": turn.quarter, "google": google,
                "tabs": tabs.apps.map { ["package": $0, "label": label($0), "icon": android.paths.icon(for: $0).path] },
                "screen": isReady ? android.controlSocket : "", "writing": writing]
    }

    func restart() {
        tabs = Tabs()
        attempt("failed") { try await $0.restart() }
    }
}
