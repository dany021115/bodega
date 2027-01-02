import Foundation

/// What the window shows: Bodega's home, Android's own screen, or an app (AN15, AN16).
enum Place: Hashable {
    case home, android, app(String)
}

/// What Android has open, from `am stack list`.
struct Tasks: Equatable {
    var open: Set<String> = []
    var front: String?

    init(_ list: String) {
        for match in list.matches(of: #/taskId=\d+: ([A-Za-z0-9_.]+)\/\S+ .*?visible=(true|false)/#) {
            open.insert(String(match.1))
            if match.2 == "true", front == nil { front = String(match.1) }
        }
    }
}

/// Which tabs there are and which one shows. Android decides what is in front
/// but while an app that was just asked for is on its way.
struct Tabs: Equatable {
    var place = Place.home
    var apps: [String] = []
    /// Asked for and not in front yet, and until when to wait for it; "" is
    /// Android's own home.
    var coming: [String: Date] = [:]

    mutating func ask(_ package: String, now: Date = .now) {
        if !apps.contains(package) { apps.append(package) }
        coming = [package: now.addingTimeInterval(20)]
        place = .app(package)
    }

    mutating func goHome(now: Date = .now) {
        coming = ["": now.addingTimeInterval(2)]
        place = .android
    }

    mutating func close(_ package: String) {
        apps.removeAll { $0 == package }
        coming[package] = nil
        if place == .app(package) { place = .home }
    }

    /// `known`: the packages that may have a tab.
    mutating func follow(_ tasks: Tasks, known: Set<String>, now: Date = .now) {
        // One that is open but behind another comes to the front soon or not at all.
        for package in coming.keys where tasks.open.contains(package) { coming[package] = min(coming[package]!, now.addingTimeInterval(2)) }
        coming = coming.filter { $0.value > now && tasks.front != $0.key }
        for gone in apps where !tasks.open.contains(gone) && coming[gone] == nil { close(gone) }
        // Bodega's home stays until the user leaves it.
        guard place != .home, coming.isEmpty, let front = tasks.front else { return }
        guard known.contains(front) else { return place = .android }
        if !apps.contains(front) { apps.append(front) }
        place = .app(front)
    }
}
