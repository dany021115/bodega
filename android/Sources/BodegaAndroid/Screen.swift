import AppKit
import GameController
import ImageIO
import MetalKit
import UniformTypeIdentifiers

/// How Android has turned its picture (Surface.ROTATION_*): the buffer never
/// changes size, so a portrait game is drawn sideways in it, and the window
/// turns it back.
struct Turn: Equatable {
    var quarter = 0
    var isSideways: Bool { quarter % 2 == 1 }

    /// From a point of the upright picture to the buffer's (0...1, y down).
    func buffer(_ x: Double, _ y: Double) -> (x: Double, y: Double) {
        switch quarter {
        case 1: (1 - y, x)
        case 2: (1 - x, 1 - y)
        case 3: (y, 1 - x)
        default: (x, y)
        }
    }
}

/// Android's screen: draws its frames and gives it the mouse and the keyboard.
final class Screen: MTKView, MTKViewDelegate {
    var engine: Engine? { didSet { seen = -1 } }
    var turn = Turn() {
        didSet {
            guard turn != oldValue else { return }
            releaseKeys()
            seen = -1
            player.aspect = turn.isSideways ? 9.0 / 16 : 16.0 / 9
        }
    }

    // The controls (AN6).
    let player = Player()
    private(set) lazy var controls = ControlsView(self)
    /// The shown game's own; without one, there are none.
    var controlsFile: URL? {
        didSet {
            guard controlsFile != oldValue else { return }
            controls.edit(false)
            releaseKeys()
            player.layout = controlsFile.map(ControlLayout.load) ?? ControlLayout()
            controls.reload()
        }
    }
    /// A text field of Android's has the keyboard.
    var writing = false { didSet { if writing, !oldValue { releaseKeys() } } }
    /// The user closed the editor.
    var onEdited: (() -> Void)?
    /// The user asked for it, in the controls' menu.
    var onEdit: (() -> Void)?
    /// The editor's words.
    var words: (String) -> String = { text("controls.\($0)") }

    /// Set, it takes the files dropped on it.
    var onFiles: (([URL]) -> Void)? { didSet { registerForDraggedTypes([.fileURL]) } }
    var onFrame: (() -> Void)?
    private var texture: MTLTexture?
    private var pipeline: MTLRenderPipelineState!
    private var queue: MTLCommandQueue!
    private var seen = -1
    private var wheel: CGFloat = 0

    init() {
        super.init(frame: .zero, device: MTLCreateSystemDefaultDevice())
        delegate = self
        colorPixelFormat = .bgra8Unorm
        preferredFramesPerSecond = 120
        queue = device!.makeCommandQueue()
        let library = try! device!.makeLibrary(source: """
        #include <metal_stdlib>
        using namespace metal;
        struct Vertex { float4 position [[position]]; float2 at; };
        vertex Vertex corner(uint i [[vertex_id]], constant float2 *at [[buffer(0)]]) {
            float2 p = float2(i & 1, i >> 1);
            return { float4(p.x * 2 - 1, 1 - p.y * 2, 0, 1), at[i] };
        }
        fragment float4 color(Vertex v [[stage_in]], texture2d<float> frame [[texture(0)]]) {
            constexpr sampler s(filter::linear);
            return float4(frame.sample(s, v.at).rgb, 1);
        }
        """, options: nil)
        let description = MTLRenderPipelineDescriptor()
        description.vertexFunction = library.makeFunction(name: "corner")
        description.fragmentFunction = library.makeFunction(name: "color")
        description.colorAttachments[0].pixelFormat = colorPixelFormat
        pipeline = try! device!.makeRenderPipelineState(descriptor: description)
        setAccessibilityElement(true)
        setAccessibilityRole(.image)
        setAccessibilityLabel(text("screen"))
        player.onChange = { [weak self] in self?.touch() }
        player.pointer = { [weak self] in
            guard let self, let window else { return nil }
            return point(convert(window.mouseLocationOutsideOfEventStream, from: nil))
        }
        addSubview(controls)
    }

    required init(coder: NSCoder) { fatalError() }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) { seen = -1 }

    func draw(in view: MTKView) {
        readPad()
        player.aim()
        guard let engine, engine.frames != seen else { return }
        let frames = engine.frames
        let took: Bool? = engine.newest { pixels, stride in
            let format: MTLPixelFormat = engine.rgba ? .rgba8Unorm : .bgra8Unorm
            if texture?.width != engine.width || texture?.height != engine.height || texture?.pixelFormat != format {
                texture = device!.makeTexture(descriptor: .texture2DDescriptor(pixelFormat: format, width: engine.width, height: engine.height, mipmapped: false))
            }
            texture?.replace(region: MTLRegionMake2D(0, 0, engine.width, engine.height), mipmapLevel: 0, withBytes: pixels, bytesPerRow: stride)
            return true
        }
        guard took == true, let texture, let pass = currentRenderPassDescriptor, let drawable = currentDrawable,
              let buffer = queue.makeCommandBuffer(), let encoder = buffer.makeRenderCommandEncoder(descriptor: pass) else { return }
        seen = frames
        var corners = [(0.0, 0.0), (1.0, 0.0), (0.0, 1.0), (1.0, 1.0)].map { let p = turn.buffer($0.0, $0.1); return SIMD2<Float>(Float(p.x), Float(p.y)) }
        encoder.setRenderPipelineState(pipeline)
        encoder.setVertexBytes(&corners, length: MemoryLayout<SIMD2<Float>>.stride * 4, index: 0)
        encoder.setFragmentTexture(texture, index: 0)
        encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
        encoder.endEncoding()
        buffer.present(drawable)
        buffer.commit()
        onFrame?()
        onFrame = nil
    }

    /// The upright picture.
    func png() -> Data? {
        guard let engine, let image: CGImage = engine.newest({ pixels, stride -> CGImage? in
            let info = engine.rgba ? CGImageAlphaInfo.noneSkipLast.rawValue
                : CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
            return CGImage(width: engine.width, height: engine.height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: stride,
                           space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGBitmapInfo(rawValue: info),
                           provider: CGDataProvider(data: Data(bytes: pixels, count: stride * engine.height) as CFData)!,
                           decode: nil, shouldInterpolate: false, intent: .defaultIntent)
        }) ?? nil else { return nil }
        let data = NSMutableData()
        guard let out = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil) else { return nil }
        // EXIF orientations that turn the picture back.
        CGImageDestinationAddImage(out, image, [kCGImagePropertyOrientation: [1, 8, 3, 6][turn.quarter]] as CFDictionary)
        return CGImageDestinationFinalize(out) ? data as Data : nil
    }

    // MARK: Mouse

    override var acceptsFirstResponder: Bool { true }

    override func resignFirstResponder() -> Bool {
        releaseKeys()
        return super.resignFirstResponder()
    }

    private func point(_ event: NSEvent) -> SIMD2<Double> {
        point(convert(event.locationInWindow, from: nil))
    }

    private func point(_ p: NSPoint) -> SIMD2<Double> {
        let clamp = { (v: CGFloat) in Double(max(0, min(1, v))) }
        return SIMD2(clamp(p.x / max(bounds.width, 1)), clamp(1 - p.y / max(bounds.height, 1)))
    }

    /// Every finger that is down, the mouse's and the controls'.
    private func touch() {
        let all = player.fingers.sorted { $0.key < $1.key }.map { finger, at in
            let p = turn.buffer(at.x, at.y)
            return " \(finger):\(Int(p.x * 32767)):\(Int(p.y * 32767))"
        }
        engine?.send("touch 0" + all.joined())
    }

    override func mouseDown(with event: NSEvent) { looking ? _ = player.key(Control.leftClick, down: true) : player.mouse(point(event)) }
    override func mouseDragged(with event: NSEvent) { looking ? look(event) : player.mouse(point(event)) }
    override func mouseUp(with event: NSEvent) { if !player.key(Control.leftClick, down: false) { player.mouse(nil) } }
    override func rightMouseDown(with event: NSEvent) { if looking { _ = player.key(Control.rightClick, down: true) } }
    override func rightMouseUp(with event: NSEvent) { _ = player.key(Control.rightClick, down: false) }
    override func rightMouseDragged(with event: NSEvent) { if looking { look(event) } }
    override func mouseMoved(with event: NSEvent) { looking ? look(event) : super.mouseMoved(with: event) }

    /// The mouse is taken: it moves a finger, and its pointer is hidden.
    private(set) var looking = false {
        didSet {
            guard looking != oldValue else { return }
            CGAssociateMouseAndMouseCursorPosition(looking ? 0 : 1)
            if looking {
                // Over the picture, so that its clicks come here.
                if let window, let main = NSScreen.screens.first {
                    let at = window.convertPoint(toScreen: convert(NSPoint(x: bounds.midX, y: bounds.midY), to: nil))
                    CGWarpMouseCursorPosition(CGPoint(x: at.x, y: main.frame.maxY - at.y))
                }
                movedBefore = window?.acceptsMouseMovedEvents ?? false
                window?.acceptsMouseMovedEvents = true
                NSCursor.hide()
            } else {
                window?.acceptsMouseMovedEvents = movedBefore
                NSCursor.unhide()
                player.stopLooking()
                for click in [Control.leftClick, Control.rightClick] { _ = player.key(click, down: false) }
            }
        }
    }
    private var movedBefore = false

    private func look(_ event: NSEvent) {
        let short = Double(max(min(bounds.width, bounds.height), 1))
        player.look(by: SIMD2(event.deltaX, event.deltaY) / short)
    }

    // MARK: Controller

    private var lastPad = Pad()
    private var padTime = CACurrentMediaTime()

    /// Asked at each frame of the Mac's display, while the picture has the keyboard.
    private func readPad() {
        let now = CACurrentMediaTime()
        defer { padTime = now }
        guard window?.isKeyWindow == true, window?.firstResponder === self, let from = GCController.current?.extendedGamepad else {
            if lastPad != Pad() { give(Pad()) }
            return
        }
        var pad = Pad()
        let buttons: [(String, GCControllerButtonInput?)] = [
            ("a", from.buttonA), ("b", from.buttonB), ("x", from.buttonX), ("y", from.buttonY), ("lb", from.leftShoulder), ("rb", from.rightShoulder),
            ("lt", from.leftTrigger), ("rt", from.rightTrigger), ("up", from.dpad.up), ("down", from.dpad.down), ("left", from.dpad.left), ("right", from.dpad.right),
            ("ls", from.leftThumbstickButton), ("rs", from.rightThumbstickButton), ("menu", from.buttonMenu), ("options", from.buttonOptions),
        ]
        for (name, button) in buttons where button?.isPressed == true { pad.buttons.insert(name) }
        let stick = { (one: GCControllerDirectionPad) in SIMD2(Double(one.xAxis.value), -Double(one.yAxis.value)) }
        (pad.leftStick, pad.rightStick) = (stick(from.leftThumbstick), stick(from.rightThumbstick))
        if pad != lastPad { give(pad) }
        player.lookWithPad(min(now - padTime, 0.05))
    }

    /// To the controls when any is on it, and otherwise to the game, which may know controllers.
    private func give(_ pad: Pad) {
        lastPad = pad
        if player.usesPad { player.take(pad) } else { engine?.send(pad.line) }
    }

    /// A short swipe for each 40 points of wheel.
    override func scrollWheel(with event: NSEvent) {
        guard let engine, player.fingers.isEmpty else { return }
        wheel += event.scrollingDeltaY * (event.hasPreciseScrollingDeltas ? 1 : 12)
        guard abs(wheel) > 40 else { return }
        if player.zooms {
            player.zoom(out: wheel > 0)
            wheel = 0
            return
        }
        let p = convert(event.locationInWindow, from: nil)
        let x = p.x / max(bounds.width, 1), y = 1 - p.y / max(bounds.height, 1)
        let to = max(0.02, min(0.98, y + wheel * 3 / max(bounds.height, 1)))
        let a = turn.buffer(x, y), b = turn.buffer(x, to)
        let w = Double(engine.width), h = Double(engine.height)
        engine.send("swipe \(Int(a.x * w)) \(Int(a.y * h)) \(Int(b.x * w)) \(Int(b.y * h)) 120")
        wheel = 0
    }

    // MARK: Keyboard

    /// macOS key codes to Linux's; Escape is Android's back.
    static let keys: [UInt16: Int] = [
        0: 30, 1: 31, 2: 32, 3: 33, 4: 35, 5: 34, 6: 44, 7: 45, 8: 46, 9: 47, 11: 48, 12: 16, 13: 17, 14: 18, 15: 19, 16: 21, 17: 20,
        18: 2, 19: 3, 20: 4, 21: 5, 22: 7, 23: 6, 24: 13, 25: 10, 26: 8, 27: 12, 28: 9, 29: 11, 30: 27, 31: 24, 32: 22, 33: 26, 34: 23,
        35: 25, 36: 28, 37: 38, 38: 36, 39: 40, 40: 37, 41: 39, 42: 43, 43: 51, 44: 53, 45: 49, 46: 50, 47: 52, 48: 15, 49: 57, 50: 41,
        51: 14, 53: 158, 76: 28, 117: 111, 123: 105, 124: 106, 125: 108, 126: 103,
    ]
    private var held: Set<Int> = []

    private func key(_ code: Int, down: Bool) {
        if down { held.insert(code) } else if held.remove(code) == nil { return }
        engine?.send("key \(code) \(down ? 1 : 0)")
    }

    /// Escape is Android's back, so in full screen it is held to leave.
    private var leaving: DispatchWorkItem?

    private func escape(down: Bool) {
        if down {
            let leave = DispatchWorkItem { [weak self] in
                self?.leaving = nil
                self?.window?.toggleFullScreen(nil)
            }
            leaving = leave
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.7, execute: leave)
        } else if let leave = leaving {
            // Let go before: it was a back.
            leave.cancel()
            leaving = nil
            key(158, down: true)
            key(158, down: false)
        }
    }

    /// How to leave full screen, said for some seconds on entering it.
    var hint = ""
    private weak var hintView: NSView?

    func showHint() {
        guard !hint.isEmpty, hintView == nil else { return }
        let label = NSTextField(labelWithString: hint)
        label.font = .systemFont(ofSize: 15, weight: .medium)
        label.textColor = .white
        let box = NSView()
        box.wantsLayer = true
        box.layer?.backgroundColor = NSColor.black.withAlphaComponent(0.75).cgColor
        box.layer?.cornerRadius = 10
        box.addSubview(label)
        addSubview(box)
        for view in [label, box] as [NSView] { view.translatesAutoresizingMaskIntoConstraints = false }
        NSLayoutConstraint.activate([
            label.centerXAnchor.constraint(equalTo: box.centerXAnchor), label.centerYAnchor.constraint(equalTo: box.centerYAnchor),
            box.widthAnchor.constraint(equalTo: label.widthAnchor, constant: 36), box.heightAnchor.constraint(equalToConstant: 42),
            box.centerXAnchor.constraint(equalTo: centerXAnchor), box.topAnchor.constraint(equalTo: topAnchor, constant: 48),
        ])
        hintView = box
        NSAccessibility.post(element: self, notification: .announcementRequested,
                             userInfo: [.announcement: hint, .priority: NSAccessibilityPriorityLevel.high.rawValue])
        DispatchQueue.main.asyncAfter(deadline: .now() + 4) { [weak box] in box?.removeFromSuperview() }
    }

    /// Whether a control took that key of macOS's.
    private func controlled(_ code: Int, down: Bool) -> Bool {
        guard down else { return player.key(code, down: false) }
        guard !writing, !controls.isEditing else { return false }
        if player.looker?.keys.first == code { looking.toggle(); return true }
        return player.key(code, down: true)
    }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53, looking {
            looking = false
            return
        }
        if event.keyCode == 53, window?.styleMask.contains(.fullScreen) == true {
            if !event.isARepeat { escape(down: true) }
            return
        }
        // As in BlueStacks for the Mac.
        if event.keyCode == 48, event.modifierFlags.contains(.shift), controlsFile != nil, !writing {
            if !event.isARepeat { controls.toggleShown() }
            return
        }
        if event.isARepeat || event.modifierFlags.contains(.command) || controlled(Int(event.keyCode), down: true) { return }
        if let code = Self.keys[event.keyCode] { key(code, down: true) }
    }

    override func keyUp(with event: NSEvent) {
        if event.keyCode == 53 { escape(down: false) }
        if controlled(Int(event.keyCode), down: false) { return }
        if let code = Self.keys[event.keyCode] { key(code, down: false) }
    }

    /// Shift, Option or Control, of either side, as the left one's key code.
    static func modifier(_ event: NSEvent) -> (key: Int, down: Bool)? {
        let known: [UInt16: (Int, NSEvent.ModifierFlags)] = [56: (56, .shift), 60: (56, .shift), 58: (58, .option), 61: (58, .option), 59: (59, .control), 62: (59, .control)]
        return known[event.keyCode].map { ($0.0, event.modifierFlags.contains($0.1)) }
    }

    override func flagsChanged(with event: NSEvent) {
        if let one = Self.modifier(event), controlled(one.key, down: one.down) { return }
        for (flag, code) in [(NSEvent.ModifierFlags.shift, 42), (.option, 100), (.control, 29)] where event.modifierFlags.contains(flag) != held.contains(code) {
            key(code, down: event.modifierFlags.contains(flag))
        }
    }

    /// The window is no longer in front: no key stays pressed in Android.
    func releaseKeys() {
        leaving?.cancel()
        leaving = nil
        looking = false
        player.release()
        if lastPad != Pad() { give(Pad()) }
        for code in held { key(code, down: false) }
    }

    // MARK: Files

    override func draggingEntered(_ sender: any NSDraggingInfo) -> NSDragOperation { droppedPackages(sender).isEmpty ? [] : .copy }

    override func performDragOperation(_ sender: any NSDraggingInfo) -> Bool {
        onFiles?(droppedPackages(sender))
        return true
    }
}

let packageExtensions = ["apk", "xapk", "apkm", "apks"]

@MainActor func droppedPackages(_ sender: any NSDraggingInfo) -> [URL] {
    let urls = sender.draggingPasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL] ?? []
    return urls.filter { packageExtensions.contains($0.pathExtension.lowercased()) }
}

func text(_ key: String) -> String { Bundle.main.localizedString(forKey: key, value: nil, table: nil) }
