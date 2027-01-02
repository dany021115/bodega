import Foundation

/// One control over a game (AN6): where it touches, and what presses it.
struct Control: Codable, Equatable {
    enum Kind: String, Codable {
        case button
        /// Held keys push a touch away from its centre, as a finger on a stick.
        case stick
        /// Each key press is one swipe from its centre.
        case swipe
        /// The mouse drags a touch in it.
        case look
        /// Each key press is one pinch, out or in.
        case zoom
        /// The held key drags a touch from its centre to where the pointer is
        /// from the picture's, and letting go casts.
        case skill
        var isRound: Bool { self != .button }
        var keyCount: Int { self == .stick || self == .swipe ? 4 : self == .zoom ? 2 : 1 }
        /// What of a controller presses it.
        var pads: [String] {
            switch self {
            case .button: Control.padButtons
            case .stick, .swipe: Control.padSticks
            case .look: ["leftStick", "rightStick"]
            case .zoom, .skill: []
            }
        }
    }

    var kind: Kind
    /// The centre, 0...1 of the upright picture, y down.
    var x = 0.5, y = 0.5
    /// The radius, in the picture's shorter sides.
    var size = 0.16
    /// macOS key codes, or `leftClick` and `rightClick`. A stick's and a
    /// swipe's are up, left, down and right; a look's takes and leaves the mouse;
    /// a zoom's are in and out.
    var keys: [Int?]
    /// A button, or a stick's `leftStick`, `rightStick` or `dpad`.
    var pad: String?
    /// A button's: how many taps each press gives; one, held, when missing.
    var taps: Int?

    /// While the mouse looks, its buttons press controls.
    static let leftClick = 1000, rightClick = 1001
    static let padButtons = ["a", "b", "x", "y", "lb", "rb", "lt", "rt", "up", "down", "left", "right", "ls", "rs", "menu", "options"]
    static let padSticks = ["leftStick", "rightStick", "dpad"]

    static func new(_ kind: Kind) -> Control {
        switch kind {
        case .button: Control(kind: .button, keys: [nil])
        case .stick: Control(kind: .stick, x: 0.18, y: 0.72, keys: [13, 0, 1, 2], pad: "leftStick")
        case .swipe: Control(kind: .swipe, size: 0.2, keys: [126, 123, 125, 124], pad: "dpad")
        case .look: Control(kind: .look, x: 0.7, y: 0.45, size: 0.25, keys: [48], pad: "rightStick")
        case .zoom: Control(kind: .zoom, keys: [24, 27])
        case .skill: Control(kind: .skill, x: 0.8, y: 0.7, size: 0.14, keys: [12])
        }
    }
}

/// Touches the user made, to be made again as they were.
struct Macro: Codable, Equatable {
    struct Finger: Codable, Equatable { var id: Int; var x, y: Double }
    struct Step: Codable, Equatable { var at: Double; var fingers: [Finger] }
    var name: String
    var key: Int?
    var steps: [Step]
}

/// A game's controls: `<home>/controls/<package>.json`.
struct ControlLayout: Codable, Equatable {
    /// Over the game while playing.
    var shown = true
    var controls: [Control] = []
    /// What came later is missing in older files.
    var opacity: Double?
    var off: Bool?
    var macros: [Macro]?

    /// A game with none yet starts with some; what the user leaves, even nothing, stays.
    static func load(_ file: URL) -> ControlLayout {
        guard let data = try? Data(contentsOf: file) else { return defaults(file.deletingPathExtension().lastPathComponent) }
        return (try? read(data)) ?? ControlLayout()
    }

    /// A file of the user's or of another's: what it lacks or exceeds does no harm.
    static func read(_ data: Data) throws -> ControlLayout {
        var found = try JSONDecoder().decode(ControlLayout.self, from: data)
        let part = { (value: Double) in max(0, min(1, value)) }
        found.controls.removeAll { $0.keys.count != $0.kind.keyCount }
        for i in found.controls.indices {
            found.controls[i].x = part(found.controls[i].x)
            found.controls[i].y = part(found.controls[i].y)
            found.controls[i].size = max(0.05, min(0.5, found.controls[i].size))
            found.controls[i].taps = found.controls[i].taps.map { max(1, min(10, $0)) }
        }
        found.opacity = found.opacity.map(part)
        return found
    }

    /// Made by hand for how each game is played.
    static func defaults(_ package: String) -> ControlLayout {
        var swipe = Control.new(.swipe), tap = Control.new(.button)
        tap.keys = [49]
        switch package {
        case "com.kiloo.subwaysurf":
            // Swipes, and a double tap for the board.
            swipe.y = 0.8
            (tap.x, tap.y, tap.pad, tap.taps) = (0.16, 0.62, "a", 2)
            return ControlLayout(controls: [swipe, tap])
        default:
            // The controller is left to the game, which may know it.
            var stick = Control.new(.stick)
            (stick.pad, swipe.pad) = (nil, nil)
            (tap.x, tap.y) = (0.86, 0.74)
            return ControlLayout(controls: [stick, swipe, tap])
        }
    }

    func save(_ file: URL) throws {
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(self).write(to: file, options: .atomic)
    }
}

/// A controller's whole state; y points down.
struct Pad: Equatable {
    var buttons: Set<String> = []
    var leftStick = SIMD2<Double>(), rightStick = SIMD2<Double>()

    func stick(_ name: String?) -> SIMD2<Double> {
        let on = { (button: String) in buttons.contains(button) ? 1.0 : 0 }
        let found = switch name {
        case "leftStick": leftStick
        case "rightStick": rightStick
        case "dpad": SIMD2(on("right") - on("left"), on("down") - on("up"))
        default: SIMD2<Double>()
        }
        // A worn stick does not rest at its centre.
        return (found * found).sum() < 0.04 ? SIMD2() : found
    }

    /// For games that know controllers (engine/hvf/vmm/src/control.rs).
    var line: String {
        let bits = ["a": 0, "b": 1, "x": 2, "y": 3, "lb": 4, "rb": 5, "ls": 12, "rs": 13, "menu": 14, "options": 15]
        let mask = buttons.reduce(0) { $0 | (bits[$1].map { 1 << $0 } ?? 0) }
        let axis = { (value: Double) in Int(max(-1, min(1, value)) * 32767) }
        let hat = stick("dpad")
        return "gamepad \(mask) \(axis(leftStick.x)) \(axis(leftStick.y)) \(axis(rightStick.x)) \(axis(rightStick.y)) "
            + "\(buttons.contains("lt") ? 1023 : 0) \(buttons.contains("rt") ? 1023 : 0) \(Int(hat.x)) \(Int(hat.y))"
    }
}

/// Turns keys, mouse and controller into the touches of a layout. One input is
/// one touch: nothing repeats, aims or plays by itself.
final class Player {
    var layout = ControlLayout() { didSet {
            // How they look changes nothing that is held.
            if layout.controls != oldValue.controls || layout.off != oldValue.off || layout.macros != oldValue.macros { release() }
        } }
    /// The upright picture's width over its height.
    var aspect = 16.0 / 9
    /// Every finger down, by its number: 0 is the mouse's, and a control's is 10 and its place.
    private(set) var fingers: [Int: SIMD2<Double>] = [:]
    var onChange: () -> Void = {}
    var after: (Double, @escaping () -> Void) -> Void = { DispatchQueue.main.asyncAfter(deadline: .now() + $0, execute: $1) }
    private var down: Set<Int> = []
    private var pad = Pad()
    private var swipes: [Int: Int] = [:]
    private var swipeCount = 0

    private var active: [Control] { layout.off == true ? [] : layout.controls }
    var usesPad: Bool { active.contains { $0.pad != nil } }
    var looker: Control? { active.first { $0.kind == .look } }
    var zooms: Bool { active.contains { $0.kind == .zoom } }
    /// Where the pointer is on the upright picture.
    var pointer: () -> SIMD2<Double>? = { nil }

    /// The mouse as a finger.
    func mouse(_ at: SIMD2<Double>?) { put(0, at) }

    /// Whether a control takes that key.
    func key(_ code: Int, down pressed: Bool) -> Bool {
        if pressed, layout.off != true, let macro = layout.macros?.first(where: { $0.key == code }) {
            if down.insert(code).inserted { playing == nil ? play(macro) : stopMacro() }
            return true
        }
        if pressed {
            guard active.contains(where: { $0.kind != .look && $0.keys.contains(code) }) else { return false }
            guard down.insert(code).inserted else { return true }
        } else if down.remove(code) == nil {
            return false
        }
        update { control in control.keys.firstIndex(of: code).flatMap { pressed ? $0 : nil } }
        return true
    }

    func take(_ new: Pad) {
        guard new != pad else { return }
        let old = pad
        pad = new
        update { [self] control in
            if control.kind == .button { return control.pad.map { new.buttons.contains($0) && !old.buttons.contains($0) } == true ? 0 : nil }
            let now = direction(new.stick(control.pad))
            return now != direction(old.stick(control.pad)) ? now : nil
        }
    }

    /// Up, left, down or right, as in a control's keys.
    private func direction(_ v: SIMD2<Double>) -> Int? {
        guard max(abs(v.x), abs(v.y)) > 0.5 else { return nil }
        return abs(v.x) > abs(v.y) ? (v.x < 0 ? 1 : 3) : (v.y < 0 ? 0 : 2)
    }

    private func update(_ pressed: (Control) -> Int?) {
        for (index, control) in active.enumerated() {
            let finger = 10 + index
            let held = control.keys.map { $0.map(down.contains) ?? false }
            switch control.kind {
            case .button where control.taps ?? 1 > 1:
                if pressed(control) != nil { tap(finger, control, control.taps!) }
            case .button:
                put(finger, held[0] || control.pad.map(pad.buttons.contains) ?? false ? SIMD2(control.x, control.y) : nil)
            case .stick:
                let on = held.map { $0 ? 1.0 : 0 }
                var v = SIMD2(on[3] - on[1], on[2] - on[0]) + pad.stick(control.pad)
                let length = (v * v).sum().squareRoot()
                if length == 0 { put(finger, nil); continue }
                if length > 1 { v /= length }
                // A game measures a stick from where the finger lands.
                if fingers[finger] == nil { put(finger, SIMD2(control.x, control.y)) }
                put(finger, place(control, v))
            case .swipe:
                if let way = pressed(control) { swipe(finger, control, [SIMD2(0, -1), SIMD2(-1, 0), SIMD2(0, 1), SIMD2(1, 0)][way]) }
            case .zoom:
                if let way = pressed(control) { pinch(finger, control, out: way == 0) }
            case .skill:
                if held[0], fingers[finger] == nil { put(finger, SIMD2(control.x, control.y)) }
                if !held[0] { put(finger, nil) }
                aim()
            case .look: break
            }
        }
    }

    private func place(_ control: Control, _ v: SIMD2<Double>) -> SIMD2<Double> {
        let wide = max(aspect, 1), tall = max(1 / aspect, 1)
        return SIMD2(control.x + v.x * control.size / wide, control.y + v.y * control.size / tall)
    }

    private func swipe(_ finger: Int, _ control: Control, _ way: SIMD2<Double>) {
        put(finger, nil)
        swipeCount += 1
        let mine = swipeCount, steps = 5
        swipes[finger] = mine
        put(finger, place(control, SIMD2()))
        for step in 1...steps + 1 {
            after(Double(step) * 0.012) { [weak self] in
                guard let self, swipes[finger] == mine else { return }
                put(finger, step > steps ? nil : place(control, way * Double(step) / Double(steps)))
            }
        }
    }

    /// The held skills follow the pointer; asked at each frame.
    func aim() {
        for (index, control) in active.enumerated() where control.kind == .skill && fingers[10 + index] != nil {
            guard let at = pointer() else { continue }
            var v = (at - SIMD2(0.5, 0.5)) * SIMD2(max(aspect, 1), max(1 / aspect, 1)) / 0.4
            let length = (v * v).sum().squareRoot()
            if length > 1 { v /= length }
            put(10 + index, place(control, v))
        }
    }

    func zoom(out: Bool) {
        if let index = active.firstIndex(where: { $0.kind == .zoom }) { pinch(10 + index, active[index], out: out) }
    }

    /// Two fingers that part (`out`) or meet.
    private func pinch(_ finger: Int, _ control: Control, out: Bool) {
        swipeCount += 1
        let mine = swipeCount, steps = 8
        swipes[finger] = mine
        let show = { [self] (reach: Double?) in
            put(finger, reach.map { place(control, SIMD2(-$0, 0)) })
            put(finger + 1000, reach.map { place(control, SIMD2($0, 0)) })
        }
        let reach = { (step: Int) in 0.25 + 0.75 * Double(out ? step : steps - step) / Double(steps) }
        show(nil)
        show(reach(0))
        for step in 1...steps + 1 {
            after(Double(step) * 0.012) { [weak self] in
                guard let self, swipes[finger] == mine else { return }
                show(step > steps ? nil : reach(step))
            }
        }
    }

    // MARK: Macros

    var clock: () -> Double = { ProcessInfo.processInfo.systemUptime }
    private var playing: Int?
    private var record: (from: Double, steps: [Macro.Step])?
    var isRecording: Bool { record != nil }

    /// From the first touch.
    func startRecording() {
        release()
        record = (0, [])
    }

    func stopRecording() -> [Macro.Step] {
        release()
        defer { record = nil }
        return record?.steps ?? []
    }

    private func changed() {
        if var now = record {
            if now.steps.isEmpty { now.from = clock() }
            now.steps.append(.init(at: clock() - now.from, fingers: fingers.sorted { $0.key < $1.key }.map { .init(id: $0.key, x: $0.value.x, y: $0.value.y) }))
            record = now
        }
        onChange()
    }

    /// Once; its fingers are 5000 and theirs.
    func play(_ macro: Macro) {
        guard record == nil else { return }
        stopMacro()
        swipeCount += 1
        let mine = swipeCount
        playing = mine
        for (index, step) in macro.steps.enumerated() {
            after(step.at) { [weak self] in
                guard let self, playing == mine else { return }
                var next = fingers.filter { $0.key < 5000 }
                for one in step.fingers { next[5000 + one.id] = SIMD2(one.x, one.y) }
                if next != fingers { fingers = next; changed() }
                if index == macro.steps.count - 1 { stopMacro() }
            }
        }
    }

    func stopMacro() {
        playing = nil
        let rest = fingers.filter { $0.key < 5000 }
        if rest != fingers { fingers = rest; changed() }
    }

    private func tap(_ finger: Int, _ control: Control, _ times: Int) {
        swipeCount += 1
        let mine = swipeCount
        swipes[finger] = mine
        put(finger, nil)
        put(finger, SIMD2(control.x, control.y))
        for step in 1...times * 2 - 1 {
            after(Double(step) * 0.05) { [weak self] in
                guard let self, swipes[finger] == mine else { return }
                put(finger, step % 2 == 0 ? SIMD2(control.x, control.y) : nil)
            }
        }
    }

    /// The mouse moved by that much, in the picture's shorter sides.
    func look(by delta: SIMD2<Double>) {
        guard let index = active.firstIndex(where: { $0.kind == .look }) else { return }
        let control = layout.controls[index], finger = 10 + index
        let wide = max(aspect, 1), tall = max(1 / aspect, 1)
        let centre = SIMD2(control.x, control.y)
        let next = (fingers[finger] ?? centre) + delta / SIMD2(wide, tall)
        let away = (next - centre) * SIMD2(wide, tall)
        if fingers[finger] == nil { put(finger, centre) }
        guard (away * away).sum() > control.size * control.size else { return put(finger, next) }
        // At its edge, the finger is lifted and lands at the centre again.
        put(finger, nil)
        put(finger, centre)
    }

    /// A controller's stick looks while it is pushed.
    func lookWithPad(_ seconds: Double) {
        guard let name = looker?.pad else { return }
        let v = pad.stick(name)
        if v != SIMD2() { looksWithPad = true; look(by: v * seconds * 0.9) } else if looksWithPad { stopLooking() }
    }
    private var looksWithPad = false

    func stopLooking() {
        looksWithPad = false
        if let index = active.firstIndex(where: { $0.kind == .look }) { put(10 + index, nil) }
    }

    /// No key, button or finger stays down.
    func release() {
        down = []
        pad = Pad()
        swipes = [:]
        looksWithPad = false
        playing = nil
        guard !fingers.isEmpty else { return }
        fingers = [:]
        changed()
    }

    private func put(_ finger: Int, _ at: SIMD2<Double>?) {
        let at = at.map { SIMD2(max(0, min(1, $0.x)), max(0, min(1, $0.y))) }
        guard fingers[finger] != at else { return }
        fingers[finger] = at
        changed()
    }
}
