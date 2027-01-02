// The tabs' rules (AN16), with no Android:
//   swiftc -parse-as-library -o /tmp/check Sources/BodegaAndroid/Tabs.swift Tests/check.swift && /tmp/check
import Foundation

@main struct Check {
    static func main() {
        func tasks(_ list: (String, Bool)...) -> Tasks {
            Tasks(list.enumerated().map { "  taskId=\($0): \($1.0)/\($1.0).Main bounds=[0,0][1600,900] userId=0 visible=\($1.1) topActivity=ComponentInfo{x}" }.joined(separator: "\n"))
        }
        let known: Set = ["a.game", "b.game", "com.android.settings"], launcher = "com.android.launcher3"
        let t0 = Date(timeIntervalSince1970: 0)
        func at(_ seconds: Double) -> Date { t0.addingTimeInterval(seconds) }

        let real = Tasks("RootTask id=4 bounds=[0,0]\n  taskId=0: unknown bounds=[0,0][1600,900] userId=0 visible=false\n  taskId=9: a.game/a.game.Main bounds=[0,0][1600,900] userId=0 visible=true topActivity=ComponentInfo{a.game/a.game.Main}")
        precondition(real.open == ["a.game"] && real.front == "a.game")

        var tabs = Tabs()
        tabs.follow(tasks((launcher, true), ("a.game", false)), known: known, now: at(0))
        precondition(tabs == Tabs(), "the home stays, and an old task takes no tab")

        tabs.ask("a.game", now: at(0))
        tabs.follow(tasks((launcher, true)), known: known, now: at(5))
        precondition(tabs.place == .app("a.game") && tabs.apps == ["a.game"], "waits for an app on its way")
        tabs.follow(tasks(("a.game", true), (launcher, false)), known: known, now: at(6))
        precondition(tabs.coming.isEmpty && tabs.place == .app("a.game"))

        tabs.ask("b.game", now: at(7))
        tabs.follow(tasks(("b.game", true), ("a.game", false)), known: known, now: at(8))
        tabs.ask("a.game", now: at(9))
        tabs.follow(tasks(("b.game", true), ("a.game", false)), known: known, now: at(10))
        precondition(tabs.place == .app("a.game"), "no jump back to the one still in front")
        tabs.follow(tasks(("b.game", true), ("a.game", false)), known: known, now: at(13))
        precondition(tabs.place == .app("b.game"), "but it does not wait for ever")

        tabs.follow(tasks(("a.game", true)), known: known, now: at(14))
        precondition(tabs.apps == ["a.game"] && tabs.place == .home, "the one in front closed by itself: \(tabs)")

        tabs.goHome(now: at(20))
        tabs.follow(tasks(("a.game", true)), known: known, now: at(21))
        precondition(tabs.place == .android)
        tabs.follow(tasks((launcher, true), ("a.game", false)), known: known, now: at(23))
        precondition(tabs.place == .android && tabs.apps == ["a.game"])
        tabs.follow(tasks(("com.android.settings", true), ("a.game", false)), known: known, now: at(24))
        precondition(tabs.place == .app("com.android.settings"), "opened from the whole Android")

        tabs.ask("b.game", now: at(30))
        tabs.follow(tasks(("com.android.settings", true), ("a.game", false)), known: known, now: at(51))
        precondition(!tabs.apps.contains("b.game") && tabs.place == .home, "never came")
        tabs.close("a.game")
        precondition(tabs.apps == ["com.android.settings"])
        print("tabs: passed")
    }
}
