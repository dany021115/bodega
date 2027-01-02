// The controls' rules (AN6), with no Android:
//   swiftc -parse-as-library -o /tmp/check Sources/BodegaAndroid/Controls.swift Tests/check_controls.swift && /tmp/check
import Foundation

@main struct Check {
    static func main() throws {
        let player = Player()
        var seen: [[Int: SIMD2<Double>]] = [], later: [() -> Void] = []
        player.onChange = { seen.append(player.fingers) }
        player.after = { later.append($1) }
        func run() { while !later.isEmpty { later.removeFirst()() } }
        func near(_ a: SIMD2<Double>?, _ x: Double, _ y: Double) -> Bool { a.map { abs($0.x - x) < 1e-6 && abs($0.y - y) < 1e-6 } ?? false }

        var fire = Control.new(.button)
        (fire.x, fire.y, fire.keys, fire.pad) = (0.8, 0.6, [49], "a")
        var stick = Control.new(.stick)
        (stick.x, stick.y, stick.size) = (0.2, 0.5, 0.18)
        player.layout.controls = [fire, stick]

        // Two fingers at once, and a key of nobody's is not taken.
        precondition(!player.key(12, down: true) && !player.key(12, down: false))
        precondition(player.key(49, down: true) && player.key(49, down: true) && player.key(13, down: true))
        precondition(near(player.fingers[10], 0.8, 0.6))
        // The stick lands at its centre and then goes up, by its size in shorter sides.
        precondition(near(seen[1][11], 0.2, 0.5) && near(player.fingers[11], 0.2, 0.32) && seen.count == 3)
        _ = player.key(2, down: true)
        let slant = 0.18 / 2.0.squareRoot()
        precondition(near(player.fingers[11], 0.2 + slant * 9 / 16, 0.5 - slant), "no faster aslant")
        _ = player.key(13, down: false)
        _ = player.key(2, down: false)
        precondition(player.fingers[11] == nil && player.fingers[10] != nil)
        player.mouse(SIMD2(1.4, 0.5))
        precondition(near(player.fingers[0], 1, 0.5) && player.fingers.count == 2)
        player.layout.shown.toggle()
        precondition(player.fingers.count == 2, "hiding the keys lets nothing go")
        player.release()
        precondition(player.fingers.isEmpty && !player.key(49, down: false))

        // The controller: a resting stick is not a push, and a button is the key's finger.
        player.take(Pad(buttons: ["a"], leftStick: SIMD2(0.1, 0.1)))
        precondition(player.fingers.keys.sorted() == [10])
        player.take(Pad(leftStick: SIMD2(1, 0)))
        precondition(near(player.fingers[11], 0.2 + 0.18 * 9 / 16, 0.5) && player.fingers.count == 1)
        player.take(Pad())
        precondition(player.fingers.isEmpty)

        // One press, one swipe, held or not; the next one cuts it.
        player.layout.controls = [.new(.swipe)]
        seen = []
        _ = player.key(123, down: true)
        _ = player.key(123, down: true)
        run()
        precondition(player.fingers.isEmpty && seen.count == 7 && near(seen[0][10], 0.5, 0.5) && near(seen[5][10], 0.5 - 0.2 * 9 / 16, 0.5))
        _ = player.key(123, down: false)
        run()
        precondition(seen.count == 7, "letting go swipes nothing")
        _ = player.key(126, down: true)
        _ = player.key(124, down: true)
        run()
        precondition(player.fingers.isEmpty && near(seen[seen.count - 2][10], 0.5 + 0.2 * 9 / 16, 0.5))
        player.release()
        seen = []
        player.take(Pad(buttons: ["up"]))
        run()
        precondition(seen.count == 7 && near(seen[5][10], 0.5, 0.3))

        // A double tap, held or not.
        var twice = fire
        twice.taps = 2
        player.layout.controls = [twice]
        seen = []
        _ = player.key(49, down: true)
        run()
        precondition(player.key(49, down: true) && later.isEmpty && seen.map(\.count) == [1, 0, 1, 0])
        _ = player.key(49, down: false)
        player.take(Pad(buttons: ["a"]))
        run()
        precondition(seen.count == 8 && player.fingers.isEmpty)
        player.take(Pad())
        player.layout.controls = [.new(.swipe)]

        // Upright, the shorter side is the width.
        player.aspect = 9.0 / 16
        player.take(Pad())
        player.take(Pad(buttons: ["right"]))
        run()
        precondition(near(seen[seen.count - 2][10], 0.7, 0.5))
        player.aspect = 16.0 / 9

        // Looking: the finger follows, and starts again from the centre at the edge.
        var look = Control.new(.look)
        (look.x, look.y, look.size) = (0.5, 0.5, 0.2)
        player.layout.controls = [look]
        precondition(!player.key(48, down: true), "its key is the view's")
        player.look(by: SIMD2(0.1, 0))
        precondition(near(player.fingers[10], 0.5 + 0.1 * 9 / 16, 0.5))
        seen = []
        player.look(by: SIMD2(0.15, 0))
        precondition(near(player.fingers[10], 0.5, 0.5) && seen.count == 2 && seen[0].isEmpty)
        player.stopLooking()
        player.take(Pad(rightStick: SIMD2(0, 1)))
        player.lookWithPad(0.1)
        precondition(near(player.fingers[10], 0.5, 0.59))
        player.take(Pad())
        player.lookWithPad(0.1)
        precondition(player.fingers.isEmpty)

        precondition(Pad(buttons: ["a", "menu", "rt", "left"], leftStick: SIMD2(-1, 1)).line == "gamepad 16385 -32767 32767 0 0 0 1023 -1 0")

        // The file.
        let file = FileManager.default.temporaryDirectory.appending(path: "controls-\(getpid())/a.b.json")
        defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }
        precondition(ControlLayout.load(file).controls.map(\.kind) == [.stick, .swipe, .button], "some to start from")
        precondition(!ControlLayout.load(file).controls.contains { $0.pad != nil })
        precondition(ControlLayout.defaults("com.kiloo.subwaysurf").controls.last?.taps == 2)
        let layout = ControlLayout(shown: false, controls: [fire, .new(.button), .new(.swipe)])
        try layout.save(file)
        precondition(ControlLayout.load(file) == layout)
        try Data(#"{"shown":true,"controls":[{"kind":"stick","x":0,"y":0,"size":1,"keys":[1]}]}"#.utf8).write(to: file)
        precondition(ControlLayout.load(file).controls.isEmpty, "a stick needs its four keys")
        try Data(#"{"shown":true,"controls":[{"kind":"button","x":9,"y":-1,"size":7,"keys":[1],"taps":900}]}"#.utf8).write(to: file)
        let tamed = ControlLayout.load(file).controls[0]
        precondition((tamed.x, tamed.y, tamed.size, tamed.taps!) == (1, 0, 0.5, 10))

        // Zoom: two fingers part, and meet.
        var zoom = Control.new(.zoom)
        zoom.size = 0.2
        player.layout = ControlLayout(controls: [zoom])
        seen = []
        _ = player.key(24, down: true)
        run()
        let wide = seen.filter { $0.count == 2 }.map { $0[1010]!.x - $0[10]!.x }
        precondition(player.fingers.isEmpty && wide.first! < 0.1 && near(SIMD2(wide.last!, 0), 0.4 * 9 / 16, 0))
        seen = []
        player.zoom(out: false)
        run()
        let close = seen.filter { $0.count == 2 }.map { $0[1010]!.x - $0[10]!.x }
        precondition(close.first! > close.last! && player.fingers.isEmpty)

        // A skill goes to where the pointer is, and is cast on letting go.
        var skill = Control.new(.skill)
        (skill.x, skill.y, skill.size) = (0.8, 0.7, 0.1)
        player.layout = ControlLayout(controls: [skill])
        player.pointer = { SIMD2(0.5, 0) }
        _ = player.key(12, down: true)
        precondition(near(player.fingers[10], 0.8, 0.6))
        player.pointer = { SIMD2(0.5, 0.7) }
        player.aim()
        precondition(near(player.fingers[10], 0.8, 0.75))
        _ = player.key(12, down: false)
        player.aim()
        precondition(player.fingers.isEmpty)

        // Off, keys and controller are the game's.
        player.layout.off = true
        precondition(!player.key(12, down: true) && !player.usesPad && player.looker == nil)

        // A macro makes the same touches, once; its key again stops it.
        var time = 5.0
        player.clock = { time }
        player.layout = ControlLayout(controls: [fire])
        player.startRecording()
        time = 7
        _ = player.key(49, down: true)
        time = 7.5
        _ = player.key(49, down: false)
        time = 8
        player.mouse(SIMD2(0.1, 0.1))
        let steps = player.stopRecording()
        precondition(steps.map(\.at) == [0, 0.5, 1, 1] && steps.map(\.fingers.count) == [1, 0, 1, 0] && !player.isRecording)
        player.layout.macros = [Macro(name: "m", key: 5, steps: steps)]
        seen = []
        precondition(player.key(5, down: true) && player.key(5, down: true))
        run()
        precondition(seen.map(\.count) == [1, 0, 1, 0] && near(seen[0][5010], 0.8, 0.6))
        _ = player.key(5, down: false)
        _ = player.key(5, down: true)
        later.removeFirst()()
        _ = player.key(5, down: false)
        _ = player.key(5, down: true)
        run()
        precondition(player.fingers.isEmpty)
        try player.layout.save(file)
        precondition(ControlLayout.load(file) == player.layout)
        print("controls: passed")
    }
}
