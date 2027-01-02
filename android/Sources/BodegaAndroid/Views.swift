import AvoKit
import SwiftUI

private extension Color {
    static let ground = Color(red: 0x1E / 255, green: 0x1E / 255, blue: 0x1E / 255)
    static let chrome = Color(red: 0x2A / 255, green: 0x2A / 255, blue: 0x2C / 255)
    static let surface = Color(red: 0x2C / 255, green: 0x2C / 255, blue: 0x2E / 255)
    static let surface2 = Color(red: 0x3A / 255, green: 0x3A / 255, blue: 0x3C / 255)
    static let line = Color(red: 0x48 / 255, green: 0x48 / 255, blue: 0x4A / 255)
    static let soft = Color(red: 0xAE / 255, green: 0xAE / 255, blue: 0xB2 / 255)
    static let accent = Color(red: 0x0A / 255, green: 0x84 / 255, blue: 1)
}

private struct Icon: View {
    let model: Model
    let package: String
    let size: CGFloat

    var body: some View {
        Group {
            if let icon = model.icon(package) {
                Image(nsImage: icon).resizable().interpolation(.high).scaledToFill()
            } else {
                Image(systemName: "app.fill").resizable().scaledToFit().padding(size * 0.2).foregroundStyle(Color.soft).background(Color.surface2)
            }
        }
        .frame(width: size, height: size)
        .clipShape(.rect(cornerRadius: size * 0.23, style: .continuous))
        .accessibilityHidden(true)
    }
}

/// A round button of the home, as in Bodega.
private struct Pill: ButtonStyle {
    var color = Color.surface2

    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(size: 13, weight: .semibold)).padding(.horizontal, 15).frame(height: 34)
            .background(color.opacity(configuration.isPressed ? 0.7 : 1), in: .capsule).contentShape(.capsule)
    }
}

// MARK: Tabs (AN16)

struct TabStrip: View {
    let model: Model

    var body: some View {
        HStack(spacing: 6) {
            tab(.home, text("bodegaHome")) { Image(systemName: "square.grid.2x2") }
            if model.tabs.place == .android { tab(.android, "Android") { Image(systemName: "iphone") } }
            // Many open games shrink their tabs, not the window.
            ForEach(model.tabs.apps, id: \.self) { package in
                tab(.app(package), model.label(package), close: package) { Icon(model: model, package: package, size: 20) }
            }
            Spacer(minLength: 0)
            state
        }
        .padding(.leading, 84).padding(.trailing, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.chrome)
        .overlay(alignment: .bottom) { Rectangle().fill(.black.opacity(0.5)).frame(height: 1) }
        .foregroundStyle(.white)
    }

    private func tab(_ place: Place, _ name: String, close: String? = nil, @ViewBuilder icon: () -> some View) -> some View {
        let on = model.tabs.place == place
        return HStack(spacing: 8) {
            Button { model.choose(place) } label: {
                HStack(spacing: 8) { icon(); Text(name).lineLimit(1) }.frame(maxHeight: .infinity).contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(on ? .isSelected : [])
            if let close {
                Button { model.close(close) } label: { Image(systemName: "xmark").font(.system(size: 10, weight: .bold)).frame(width: 18, height: 18).contentShape(.rect) }
                    .buttonStyle(.plain).foregroundStyle(Color.soft).help("\(text("closeApp")) \(name)").accessibilityLabel("\(text("closeApp")) \(name)")
            }
        }
        .font(.system(size: 13)).padding(.horizontal, 11).frame(height: 32)
        .foregroundStyle(on ? .white : Color.soft)
        .background(on ? Color.line : .clear, in: .rect(cornerRadius: 9))
        .help(name)
    }

    private var state: some View {
        HStack(spacing: 7) {
            Circle().fill(model.isReady ? .green : model.state == .starting ? .orange : Color.soft).frame(width: 8, height: 8)
            Text(text(model.isReady ? "stateRunning" : model.state == .starting ? "stateStarting" : "stateStopped")).lineLimit(1)
        }
        .font(.system(size: 12)).foregroundStyle(Color.soft).fixedSize().accessibilityElement(children: .combine)
    }
}

// MARK: Home (AN15)

struct Home: View {
    @Bindable var model: Model
    let install: () -> Void
    @State private var leaving: AppRecord?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                header
                if model.apps.isEmpty { empty } else { games }
                whole
            }
            .padding(EdgeInsets(top: 26, leading: 34, bottom: 34, trailing: 34))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.ground).foregroundStyle(.white)
        .confirmationDialog("\(text("uninstallTitle")) \(leaving?.displayName ?? "")", isPresented: Binding { leaving != nil } set: { if !$0 { leaving = nil } }, presenting: leaving) { app in
            Button(text("uninstall"), role: .destructive) { model.uninstall(app.package) }
        } message: { _ in Text(text("uninstallText")) }
    }

    private var header: some View {
        HStack(spacing: 10) {
            Text(text("yourGames")).font(.system(size: 27, weight: .bold)).lineLimit(1).accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            HStack(spacing: 7) {
                Image(systemName: "magnifyingglass").foregroundStyle(Color.soft).accessibilityHidden(true)
                TextField(text("search"), text: $model.search).textFieldStyle(.plain)
            }
            .font(.system(size: 13)).padding(.horizontal, 13).frame(minWidth: 100, maxWidth: 220).frame(height: 34).background(Color.surface2, in: .capsule)
            if model.google {
                Button { model.choose(.app(Model.store)) } label: { Label("Google Play", systemImage: "bag") }.buttonStyle(Pill()).fixedSize()
            }
            Button(action: install) { Label(text("installAPK"), systemImage: "square.and.arrow.down") }.buttonStyle(Pill()).fixedSize()
        }
    }

    private var empty: some View {
        VStack(spacing: 12) {
            Image(systemName: "gamecontroller").font(.system(size: 42)).foregroundStyle(Color.soft).accessibilityHidden(true)
            Text(text("noGames")).font(.system(size: 17, weight: .semibold))
            Text(text(model.google ? "noGamesGoogle" : "noGamesText")).foregroundStyle(Color.soft).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 60)
    }

    @ViewBuilder private var games: some View {
        if model.search.isEmpty, !model.recent.isEmpty {
            HStack(spacing: 14) { ForEach(model.recent, id: \.package) { card($0) } }.frame(height: 190)
        }
        VStack(alignment: .leading, spacing: 14) {
            if model.search.isEmpty, !model.recent.isEmpty { Text(text("all")).font(.system(size: 17, weight: .semibold)).accessibilityAddTraits(.isHeader) }
            if model.found.isEmpty { Text(text("notFound")).foregroundStyle(Color.soft) }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 108), spacing: 10, alignment: .top)], alignment: .leading, spacing: 20) {
                ForEach(model.found, id: \.package) { app in
                    Button { model.choose(.app(app.package)) } label: {
                        VStack(spacing: 9) {
                            Icon(model: model, package: app.package, size: 80)
                            Text(app.displayName).font(.system(size: 12)).lineLimit(2).multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity).contentShape(.rect)
                    }
                    .buttonStyle(.plain).help(app.displayName).contextMenu { menu(app) }
                }
            }
        }
    }

    private func card(_ app: AppRecord) -> some View {
        Button { model.choose(.app(app.package)) } label: {
            ZStack(alignment: .bottomLeading) {
                Color.surface
                LinearGradient(colors: model.colors(app.package).map { Color(cgColor: $0) }, startPoint: .topLeading, endPoint: .bottomTrailing)
                LinearGradient(colors: [.clear, .black.opacity(0.55)], startPoint: .top, endPoint: .bottom)
                HStack(spacing: 13) {
                    Icon(model: model, package: app.package, size: 58)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(app.displayName).font(.system(size: 17, weight: .bold)).lineLimit(1)
                        Text(when(app)).font(.system(size: 12)).foregroundStyle(.white.opacity(0.85)).lineLimit(1)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "play.fill").font(.system(size: 15)).foregroundStyle(.black).frame(width: 40, height: 40).background(.white, in: .circle)
                        .accessibilityHidden(true)
                }
                .padding(16)
            }
            .clipShape(.rect(cornerRadius: 16)).contentShape(.rect(cornerRadius: 16))
        }
        .buttonStyle(.plain).contextMenu { menu(app) }
    }

    private func when(_ app: AppRecord) -> String {
        if model.tabs.apps.contains(app.package) { return text("openNow") }
        let words = DateFormatter()
        words.dateStyle = .medium
        words.doesRelativeDateFormatting = true
        let day = words.string(from: model.saved.played[app.package] ?? .now)
        return day.prefix(1).uppercased() + day.dropFirst()
    }

    @ViewBuilder private func menu(_ app: AppRecord) -> some View {
        Button(text("open")) { model.choose(.app(app.package)) }
        if model.tabs.apps.contains(app.package) { Button(text("closeApp")) { model.close(app.package) } }
        Button(text("controls")) {
            model.editing = app.package
            model.choose(.app(app.package))
        }
        Divider()
        Button(text("uninstall"), role: .destructive) { leaving = app }
    }

    private var whole: some View {
        HStack(spacing: 14) {
            Image(systemName: "iphone").font(.system(size: 22)).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(text("whole")).font(.system(size: 14, weight: .semibold))
                Text(text("wholeText")).font(.system(size: 13)).foregroundStyle(Color.soft)
            }
            Spacer(minLength: 0)
            Button(text("open")) { model.choose(.android) }.buttonStyle(Pill())
        }
        .padding(.horizontal, 18).padding(.vertical, 13).background(Color.surface, in: .rect(cornerRadius: 14))
    }
}

/// Over Android's screen until its first picture.
struct Waiting: View {
    let model: Model

    var body: some View {
        if !model.isReady || !model.drawn {
            let working = model.isReady || model.state == .starting
            VStack(spacing: 14) {
                if working { ProgressView().controlSize(.large) }
                Text(working ? text("starting") : model.state == .failed ? [text("failed"), model.detail].compactMap { $0 }.joined(separator: "\n\n") : text("stopped"))
                    .font(.system(size: 15)).multilineTextAlignment(.center).frame(maxWidth: 520)
                if !working { Button(text("retry")) { model.attempt("failed") { try await $0.start() } }.buttonStyle(Pill(color: .accent)) }
            }
            .foregroundStyle(.white).padding(24).frame(maxWidth: .infinity, maxHeight: .infinity).background(.black)
        }
    }
}

// MARK: Bar (AN4)

struct Bar: View {
    enum Action: String, CaseIterable {
        case back, home, recent, controls, rotate, shake, louder, quieter, mute, screenshot, folder, fullScreen, install, trim, settings

        var icon: String {
            switch self {
            case .back: "chevron.backward"
            case .home: "house"
            case .recent: "square.on.square"
            case .controls: "gamecontroller"
            case .rotate: "rotate.right"
            case .louder: "speaker.wave.3"
            case .quieter: "speaker.wave.1"
            case .shake: "iphone.radiowaves.left.and.right"
            case .mute: "speaker.slash"
            case .folder: "folder"
            case .trim: "memorychip"
            case .screenshot: "camera.viewfinder"
            case .fullScreen: "arrow.up.left.and.arrow.down.right"
            case .install: "square.and.arrow.down"
            case .settings: "slider.horizontal.3"
            }
        }

        /// Those that act on what Android shows.
        var needsScreen: Bool { [.back, .recent, .rotate, .shake, .screenshot].contains(self) }
    }

    let model: Model
    let run: (Action) -> Void

    var body: some View {
        // Scrolls in a window too short for it.
        ViewThatFits(in: .vertical) { buttons; ScrollView(showsIndicators: false) { buttons } }
            .frame(width: 56).frame(maxHeight: .infinity).background(Color.chrome)
            .overlay(alignment: .leading) { Rectangle().fill(.black.opacity(0.5)).frame(width: 1) }
    }

    private var buttons: some View {
        VStack(spacing: 3) {
            group([.back, .home, .recent])
            divider
            group([.controls, .rotate, .shake])
            divider
            group([.louder, .quieter, .mute])
            divider
            group([.screenshot, .folder, .fullScreen, .install])
            Spacer(minLength: 8)
            group([.trim, .settings])
        }
        .padding(.vertical, 10)
    }

    private var divider: some View { Rectangle().fill(Color.line).frame(width: 24, height: 1).padding(.vertical, 6) }

    private func group(_ actions: [Action]) -> some View {
        ForEach(actions, id: \.self) { action in
            Button { run(action) } label: {
                Image(systemName: action.icon).font(.system(size: 15)).frame(width: 38, height: 36).contentShape(.rect(cornerRadius: 9))
            }
            .buttonStyle(.plain).foregroundStyle(.white)
            .disabled(action.needsScreen && (model.tabs.place == .home || !model.isReady) || action == .controls && (model.controlsFile == nil || !model.isReady))
            .help(text(action.rawValue)).accessibilityLabel(text(action.rawValue))
        }
    }
}

// MARK: Settings (AN17)

struct Settings: View {
    let model: Model
    @Environment(\.dismiss) private var dismiss
    @State private var config: VMConfig?
    @State private var height = 900
    @State private var waiting = false
    @State private var problem: String?
    private let host = HostInfo.current()

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(text("settings")).font(.system(size: 17, weight: .semibold)).accessibilityAddTraits(.isHeader)
            if config != nil {
                Form {
                    Picker(text("resolution"), selection: $height) { ForEach(Model.heights, id: \.self) { Text(verbatim: "\($0 * 16 / 9) × \($0)").tag($0) } }
                    Picker(text("fps"), selection: binding(\.fpsLimit)) { ForEach(options(VMConfig.fpsChoices, \.fpsLimit), id: \.self) { Text(verbatim: "\($0)").tag($0) } }
                    Picker(text("memory"), selection: binding(\.memoryMiB)) {
                        ForEach(options([2, 3, 4, 6, 8, 12, 16].map { $0 * 1024 }.filter { $0 <= host.maxGuestMemoryMiB }, \.memoryMiB), id: \.self) {
                            Text(Measurement(value: Double($0) / 1024, unit: UnitInformationStorage.gigabytes), format: .measurement(width: .abbreviated)).tag($0)
                        }
                    }
                    Picker(text("cores"), selection: binding(\.cpuCount)) { ForEach(options(Array(2...max(2, host.totalCores)), \.cpuCount), id: \.self) { Text(verbatim: "\($0)").tag($0) } }
                }
            }
            Text(problem ?? text(waiting ? "restartText" : "settingsText")).font(.system(size: 12)).foregroundStyle(problem == nil ? Color.soft : .red).fixedSize(horizontal: false, vertical: true)
            HStack {
                Spacer()
                if waiting {
                    Button(text("later")) { dismiss() }
                    Button(text("restart")) { dismiss(); model.restart() }.keyboardShortcut(.defaultAction)
                } else {
                    Button(text("cancel")) { dismiss() }.keyboardShortcut(.cancelAction)
                    Button(text("save")) { Task { await save() } }.keyboardShortcut(.defaultAction).disabled(config == nil)
                }
            }
        }
        .padding(22).frame(width: 400)
        .task { height = model.saved.height; config = await model.android.core.configurationSnapshot().config }
    }

    private func binding(_ path: WritableKeyPath<VMConfig, Int>) -> Binding<Int> { Binding { config![keyPath: path] } set: { config![keyPath: path] = $0 } }

    /// The value in use is always among them, or its picker would show nothing.
    private func options(_ all: [Int], _ path: KeyPath<VMConfig, Int>) -> [Int] { Set(all + [config![keyPath: path]]).sorted() }

    private func save() async {
        guard let config else { return }
        do {
            try await model.apply(config, height: height)
            waiting = await model.android.needsRestart()
            if !waiting { dismiss() }
        } catch { problem = error.localizedDescription }
    }
}
