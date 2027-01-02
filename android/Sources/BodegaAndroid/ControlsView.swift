import AppKit
import UniformTypeIdentifiers

/// The controls over the picture (AN6): what presses them while playing, and
/// their editor. The colours are the design's (.sdd/android-support).
final class ControlsView: NSView {
    private unowned let screen: Screen
    private var marks: [ControlMark] = []
    private var tools: NSView?
    private var titled: [NSButton] = []
    private weak var tip: NSView?
    /// As it was when the editor opened.
    private var before = ControlLayout()
    private var panel: NSPopover?
    private(set) var isEditing = false

    init(_ screen: Screen) {
        self.screen = screen
        super.init(frame: screen.bounds)
        autoresizingMask = [.width, .height]
    }

    required init?(coder: NSCoder) { fatalError() }
    override var isFlipped: Bool { true }
    /// While playing, clicks are the game's.
    override func hitTest(_ point: NSPoint) -> NSView? {
        let hit = super.hitTest(point)
        return isEditing || recorder.map { hit?.isDescendant(of: $0) == true } == true ? hit : nil
    }
    override func mouseDown(with event: NSEvent) { panel?.close() }
    override func scrollWheel(with event: NSEvent) {}
    override func rightMouseDown(with event: NSEvent) {}

    /// Of the keys while playing, unless the user chose another.
    static let opacity = 0.55

    var plan: ControlLayout { screen.player.layout }

    func word(_ key: String) -> String { screen.words(key) }

    // MARK: Showing

    func reload() {
        for mark in marks { mark.removeFromSuperview() }
        marks = isEditing || plan.shown && plan.off != true ? plan.controls.enumerated().map { ControlMark(self, $0.offset, $0.element) } : []
        for mark in marks { addSubview(mark, positioned: .below, relativeTo: tools) }
        tip?.isHidden = !plan.controls.isEmpty
        needsLayout = true
    }

    override func layout() {
        super.layout()
        for mark in marks { mark.place() }
        if let recorder {
            let size = recorder.fittingSize
            recorder.frame = NSRect(x: ((bounds.width - size.width) / 2).rounded(), y: 12, width: size.width, height: size.height)
        }
        guard let tools else { return }
        // The names go when the picture is too narrow for them.
        for button in titled { button.imagePosition = .imageLeading }
        if tools.fittingSize.width > bounds.width - 24 { for button in titled { button.imagePosition = .imageOnly } }
        let size = tools.fittingSize
        tools.frame = NSRect(x: ((bounds.width - size.width) / 2).rounded(), y: 20, width: size.width, height: size.height)
        if let tip {
            let size = tip.fittingSize, width = min(size.width, bounds.width - 24)
            tip.frame = NSRect(x: (bounds.width - width) / 2, y: tools.frame.maxY + 10, width: width, height: size.height)
        }
    }

    // MARK: Editing

    func edit(_ on: Bool) {
        guard on != isEditing, !on || screen.controlsFile != nil else { return }
        panel?.close()
        isEditing = on
        if on {
            before = plan
            build()
        } else {
            tools?.removeFromSuperview()
            tip?.removeFromSuperview()
            tools = nil
            titled = []
        }
        reload()
        if on { window?.makeFirstResponder(self) } else { window?.makeFirstResponder(screen) }
    }

    override var acceptsFirstResponder: Bool { isEditing }
    override func keyDown(with event: NSEvent) { if event.keyCode == 53 { done() } }

    @objc private func done() {
        edit(false)
        screen.onEdited?()
    }

    private func build() {
        let button = { [self] (key: String, symbol: String, action: Selector) in
            let button = NSButton(title: word(key), image: NSImage(systemSymbolName: symbol, accessibilityDescription: word(key))!, target: self, action: action)
            button.bezelStyle = .rounded
            button.controlSize = .large
            button.imagePosition = .imageLeading
            button.toolTip = word(key)
            return button
        }
        let adds = [button("button", "plus", #selector(addButton)), button("stick", "arrow.up.and.down.and.arrow.left.and.right", #selector(addStick)),
                    button("swipe", "hand.draw", #selector(addSwipe)), button("look", "eye", #selector(addLook)), button("pad", "gamecontroller", #selector(addPad)),
                    button("zoom", "plus.magnifyingglass", #selector(addZoom)), button("skill", "sparkles", #selector(addSkill))]
        let show = button("show", plan.shown ? "text.bubble.fill" : "text.bubble", #selector(toggleShown(_:)))
        let undo = button("undo", "arrow.uturn.backward", #selector(undo))
        for one in [show, undo] { one.imagePosition = .imageOnly }
        show.setButtonType(.pushOnPushOff)
        show.state = plan.shown ? .on : .off
        let done = NSButton(title: word("done"), target: self, action: #selector(done))
        done.bezelStyle = .rounded
        done.controlSize = .large
        done.bezelColor = .controlAccentColor
        titled = adds
        let row = NSStackView(views: adds + [show, undo, done])
        row.spacing = 6
        row.edgeInsets = NSEdgeInsets(top: 8, left: 10, bottom: 8, right: 10)
        let box = NSView()
        box.appearance = NSAppearance(named: .darkAqua)
        box.wantsLayer = true
        box.layer?.backgroundColor = NSColor(srgbRed: 0.17, green: 0.17, blue: 0.18, alpha: 1).cgColor
        box.layer?.cornerRadius = 12
        fill(box, row)
        addSubview(box)
        tools = box

        let label = NSTextField(labelWithString: word("empty"))
        label.textColor = .white
        label.font = .systemFont(ofSize: 13)
        label.alignment = .center
        label.lineBreakMode = .byWordWrapping
        label.maximumNumberOfLines = 3
        let shade = NSView()
        shade.wantsLayer = true
        shade.layer?.backgroundColor = NSColor.black.withAlphaComponent(0.7).cgColor
        shade.layer?.cornerRadius = 8
        fill(shade, label, 10)
        addSubview(shade)
        tip = shade
    }

    @objc private func addButton() { add(.new(.button)) }
    @objc private func addStick() { add(.new(.stick)) }
    @objc private func addSwipe() { add(.new(.swipe)) }
    @objc private func addZoom() { add(.new(.zoom)) }
    @objc private func addSkill() { add(.new(.skill)) }
    @objc private func addPad() {
        var control = Control.new(.button)
        control.pad = "a"
        add(control)
    }
    /// There is one mouse.
    @objc private func addLook() {
        if let index = plan.controls.firstIndex(where: { $0.kind == .look }) { open(index) } else { add(.new(.look)) }
    }

    private func add(_ control: Control) {
        var control = control
        // A key is one control's: what is taken already is left to be chosen.
        control.keys = control.keys.map { key in plan.controls.contains { $0.keys.contains(key) } ? nil : key }
        if let pad = control.pad, plan.controls.contains(where: { $0.pad == pad }) { control.pad = nil }
        // Not over another.
        while plan.controls.contains(where: { abs($0.x - control.x) + abs($0.y - control.y) < 0.04 }), control.x < 0.9 { control.x += 0.05 }
        change { $0.controls.append(control) }
        layoutSubtreeIfNeeded()
        open(plan.controls.count - 1)
    }

    @objc private func toggleShown(_ sender: NSButton) {
        change { $0.shown = sender.state == .on }
        sender.image = NSImage(systemSymbolName: plan.shown ? "text.bubble.fill" : "text.bubble", accessibilityDescription: word("show"))
    }

    @objc private func undo() {
        panel?.close()
        change { [before] in $0 = before }
    }

    /// Everything is saved as it is changed.
    func change(_ body: (inout ControlLayout) -> Void) {
        var new = plan
        body(&new)
        guard new != plan else { return }
        screen.player.layout = new
        do {
            if let file = screen.controlsFile { try new.save(file) }
        } catch {
            NSAlert(error: error).runModal()
        }
        reload()
    }

    func change(_ index: Int, _ body: (inout Control) -> Void) {
        change { layout in if layout.controls.indices.contains(index) { body(&layout.controls[index]) } }
    }

    /// The key leaves the control that had it.
    func setKey(_ index: Int, _ slot: Int, _ code: Int) {
        change { layout in
            for i in layout.controls.indices { layout.controls[i].keys = layout.controls[i].keys.map { $0 == code ? nil : $0 } }
            layout.controls[index].keys[slot] = code
            layout.macros = layout.macros?.map { var macro = $0; if macro.key == code { macro.key = nil }; return macro }
        }
    }

    func toggleShown() { change { $0.shown.toggle() } }

    // MARK: The bar's menu

    /// Everything about the controls but placing them.
    func popMenu() {
        if screen.controlsFile != nil { menu().popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil) }
    }

    func menu() -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.addItem(Choice(word("edit")) { [weak self] in self?.screen.onEdit?() })
        menu.addItem(.separator())
        menu.addItem(Choice(word("use"), on: plan.off != true) { [weak self] in self?.change { $0.off = $0.off == true ? nil : true } })
        let show = Choice(word("show"), on: plan.shown) { [weak self] in self?.toggleShown() }
        // Only to say it: the picture takes the key.
        (show.keyEquivalent, show.keyEquivalentModifierMask) = ("\t", .shift)
        menu.addItem(show)
        let shades = NSMenu(), now = Int(((plan.opacity ?? Self.opacity) * 100).rounded())
        for percent in [20, 40, 55, 70, 100] {
            shades.addItem(Choice("\(percent) %", on: percent == now) { [weak self] in self?.change { $0.opacity = Double(percent) / 100 } })
        }
        add(shades, "opacity", to: menu)
        menu.addItem(.separator())
        let macros = NSMenu()
        macros.addItem(Choice(word("record")) { [weak self] in self?.startRecording() })
        if let all = plan.macros, !all.isEmpty {
            macros.addItem(.separator())
            for (index, macro) in all.enumerated() {
                let one = NSMenu()
                one.addItem(Choice(word("play")) { [weak self] in self?.screen.player.play(macro) })
                one.addItem(Choice(word("remove")) { [weak self] in self?.change { $0.macros?.remove(at: index) } })
                let item = NSMenuItem(title: macro.name + (keyName(macro.key).map { "  (\($0))" } ?? ""), action: nil, keyEquivalent: "")
                item.submenu = one
                macros.addItem(item)
            }
        }
        add(macros, "macros", to: menu)
        menu.addItem(.separator())
        menu.addItem(Choice(word("import")) { [weak self] in self?.importFile() })
        menu.addItem(Choice(word("export")) { [weak self] in self?.exportFile() })
        menu.addItem(Choice(word("reset")) { [weak self] in self?.reset() })
        return menu
    }

    private func add(_ sub: NSMenu, _ key: String, to menu: NSMenu) {
        let item = NSMenuItem(title: word(key), action: nil, keyEquivalent: "")
        item.submenu = sub
        menu.addItem(item)
    }

    private func ask(_ title: String, _ text: String, _ action: String, _ extra: NSView? = nil) -> Bool {
        let alert = NSAlert()
        alert.messageText = word(title)
        alert.informativeText = word(text)
        alert.addButton(withTitle: word(action))
        alert.addButton(withTitle: word("cancel"))
        alert.accessoryView = extra
        return alert.runModal() == .alertFirstButtonReturn
    }

    /// Its macros stay.
    private func reset() {
        guard let file = screen.controlsFile, ask("reset", "resetText", "reset") else { return }
        change { [macros = plan.macros] in
            $0 = .defaults(file.deletingPathExtension().lastPathComponent)
            $0.macros = macros
        }
    }

    private func exportFile() {
        guard let file = screen.controlsFile else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = file.lastPathComponent
        guard panel.runModal() == .OK, let to = panel.url else { return }
        do { try plan.save(to) } catch { NSAlert(error: error).runModal() }
    }

    private func importFile() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        guard panel.runModal() == .OK, let from = panel.url else { return }
        guard let data = try? Data(contentsOf: from), let new = try? ControlLayout.read(data) else {
            let alert = NSAlert()
            alert.messageText = word("importFailed")
            alert.runModal()
            return
        }
        guard ask("import", "importText", "import") else { return }
        change { $0 = new }
    }

    // MARK: Macros

    private var recorder: NSView?

    private func startRecording() {
        edit(false)
        recorder?.removeFromSuperview()
        let label = NSTextField(labelWithString: "● " + word("recording"))
        label.textColor = .white
        label.font = .systemFont(ofSize: 13, weight: .semibold)
        let stop = NSButton(title: word("done"), target: self, action: #selector(stopRecording))
        stop.bezelStyle = .rounded
        let row = NSStackView(views: [label, stop])
        row.spacing = 12
        let box = NSView()
        box.wantsLayer = true
        box.appearance = NSAppearance(named: .darkAqua)
        box.layer?.backgroundColor = NSColor(srgbRed: 0.7, green: 0.12, blue: 0.12, alpha: 0.95).cgColor
        box.layer?.cornerRadius = 10
        fill(box, row, 8)
        addSubview(box)
        recorder = box
        needsLayout = true
        screen.player.startRecording()
        window?.makeFirstResponder(screen)
    }

    @objc private func stopRecording() {
        let steps = screen.player.stopRecording()
        recorder?.removeFromSuperview()
        recorder = nil
        // The keyboard was the game's: nothing touched, nothing to keep.
        guard !steps.isEmpty else { return }
        let name = NSTextField(string: "\(word("macro")) \((plan.macros?.count ?? 0) + 1)")
        name.setAccessibilityLabel(word("name"))
        var code: Int?
        let key = KeyButton(self, name: word("key")) { code = $0 } current: { code }
        let grid = NSGridView(views: [[NSTextField(labelWithString: word("name")), name], [NSTextField(labelWithString: word("key")), key]])
        grid.rowSpacing = 8
        grid.column(at: 1).width = 170
        grid.frame.size = grid.fittingSize
        guard ask("macroSave", "macroText", "save", grid) else { return }
        let said = name.stringValue.trimmingCharacters(in: .whitespaces)
        change { layout in
            if let code {
                for i in layout.controls.indices { layout.controls[i].keys = layout.controls[i].keys.map { $0 == code ? nil : $0 } }
                layout.macros = layout.macros?.map { var macro = $0; if macro.key == code { macro.key = nil }; return macro }
            }
            layout.macros = (layout.macros ?? []) + [Macro(name: said.isEmpty ? word("macro") : said, key: code, steps: steps)]
        }
        window?.makeFirstResponder(screen)
    }

    func remove(_ index: Int) {
        panel?.close()
        change { $0.controls.remove(at: index) }
        window?.makeFirstResponder(self)
    }

    func open(_ index: Int) {
        panel?.close()
        guard marks.indices.contains(index) else { return }
        let popover = NSPopover()
        popover.behavior = .transient
        popover.appearance = NSAppearance(named: .darkAqua)
        let content = ControlPanel(self, index)
        popover.contentViewController = NSViewController()
        popover.contentViewController!.view = content
        popover.contentSize = content.fittingSize
        // Of this view: the marks are made again at each change.
        popover.show(relativeTo: marks[index].frame, of: self, preferredEdge: .minY)
        panel = popover
        // A new button waits for its key.
        let control = plan.controls[index]
        if control.kind == .button, control.keys == [nil], control.pad == nil { content.keys.first?.wait() }
    }

    // MARK: Names

    func name(_ control: Control) -> String { word(control.kind.rawValue) }

    func keyName(_ code: Int?) -> String? {
        guard let code else { return nil }
        let known: [Int: String] = [36: "⏎", 48: "⇥", 51: "⌫", 56: "⇧", 58: "⌥", 59: "⌃", 76: "⌤", 117: "⌦", 123: "←", 124: "→", 125: "↓", 126: "↑"]
        switch code {
        case 49: return word("space")
        case Control.leftClick: return word("leftClick")
        case Control.rightClick: return word("rightClick")
        default: break
        }
        if let name = known[code] { return name }
        // By the keyboard the user has.
        let event = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(code), keyDown: true)
        event?.flags = []
        let letters = event.flatMap { NSEvent(cgEvent: $0) }?.charactersIgnoringModifiers?.uppercased() ?? ""
        return letters.isEmpty ? "\(code)" : letters
    }

    func padName(_ pad: String) -> String {
        let known = ["up": "↑", "down": "↓", "left": "←", "right": "→", "menu": "Menu", "options": "Options"]
        return Control.padSticks.contains(pad) ? word(pad) : known[pad] ?? pad.uppercased()
    }
}

private func fill(_ box: NSView, _ view: NSView, _ gap: CGFloat = 0) {
    view.translatesAutoresizingMaskIntoConstraints = false
    box.addSubview(view)
    NSLayoutConstraint.activate([
        view.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: gap), view.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -gap),
        view.topAnchor.constraint(equalTo: box.topAnchor, constant: gap), view.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -gap),
    ])
}

/// One control, drawn where it touches; in the editor, it is dragged and opened.
private final class ControlMark: NSView {
    private unowned let owner: ControlsView
    private let index: Int
    private var control: Control
    private var grab: NSPoint?
    private var moved = false

    init(_ owner: ControlsView, _ index: Int, _ control: Control) {
        self.owner = owner
        self.index = index
        self.control = control
        super.init(frame: .zero)
        alphaValue = owner.isEditing ? 1 : owner.plan.opacity ?? ControlsView.opacity
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
        let keys = control.keys.compactMap(owner.keyName) + (control.pad.map { [owner.padName($0)] } ?? [])
        setAccessibilityLabel(([owner.name(control)] + keys).joined(separator: ", "))
    }

    required init?(coder: NSCoder) { fatalError() }
    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { owner.isEditing }
    override var focusRingMaskBounds: NSRect { bounds }
    override func drawFocusRingMask() { NSBezierPath(ovalIn: bounds).fill() }
    override func accessibilityPerformPress() -> Bool { owner.open(index); return owner.isEditing }

    private var label: String {
        control.keys[0].flatMap { owner.keyName($0) } ?? (control.kind == .button ? control.pad.map(owner.padName) : nil) ?? "?"
    }
    private static let key: CGFloat = 38
    private static let font = NSFont.systemFont(ofSize: 14, weight: .bold)
    private func width(_ text: String) -> CGFloat { max(Self.key, ceil(text.size(withAttributes: [.font: Self.font]).width) + 22) }

    func place() {
        let box = owner.bounds, short = min(box.width, box.height)
        let size = control.kind.isRound ? NSSize(width: max(2 * control.size * short, 60), height: max(2 * control.size * short, 60)) : NSSize(width: width(label), height: Self.key)
        frame = NSRect(x: control.x * box.width - size.width / 2, y: control.y * box.height - size.height / 2, width: size.width, height: size.height)
        needsDisplay = true
    }

    private func draw(_ text: String, at centre: NSPoint) {
        let wide = width(text)
        let pill = NSBezierPath(roundedRect: NSRect(x: centre.x - wide / 2, y: centre.y - Self.key / 2, width: wide, height: Self.key).insetBy(dx: 1.5, dy: 1.5),
                                xRadius: Self.key / 2, yRadius: Self.key / 2)
        NSColor.black.withAlphaComponent(0.8).setFill()
        pill.fill()
        NSColor.white.setStroke()
        pill.lineWidth = 2
        pill.stroke()
        let size = text.size(withAttributes: [.font: Self.font])
        text.draw(at: NSPoint(x: centre.x - size.width / 2, y: centre.y - size.height / 2), withAttributes: [.font: Self.font, .foregroundColor: NSColor.white])
    }

    override func draw(_ dirty: NSRect) {
        let centre = NSPoint(x: bounds.midX, y: bounds.midY)
        guard control.kind.isRound else { return draw(label, at: centre) }
        let ring = NSBezierPath(ovalIn: bounds.insetBy(dx: 2, dy: 2))
        NSColor.black.withAlphaComponent(0.25).setFill()
        ring.fill()
        NSColor.white.withAlphaComponent(0.7).setStroke()
        ring.lineWidth = 2
        // A stick's is whole; what moves by gestures, dashed.
        if control.kind != .stick { ring.setLineDash([7, 5], count: 2, phase: 0) }
        ring.stroke()
        if control.kind == .look || control.kind == .skill {
            let eye = NSImage(systemSymbolName: control.kind == .look ? "eye" : "sparkles", accessibilityDescription: nil)?.withSymbolConfiguration(.init(pointSize: 18, weight: .semibold).applying(.init(paletteColors: [.white])))
            if let eye { eye.draw(in: NSRect(x: centre.x - eye.size.width / 2, y: centre.y - eye.size.height - 4, width: eye.size.width, height: eye.size.height), from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil) }
            return draw(label, at: NSPoint(x: centre.x, y: centre.y + Self.key / 2 + 2))
        }
        let reach = bounds.width / 2 - Self.key / 2 - 4
        for (key, way) in zip(control.keys, control.kind == .zoom ? [(0.0, -1.0), (0, 1)] : [(0.0, -1.0), (-1, 0), (0, 1), (1, 0)]) {
            draw(key.flatMap { owner.keyName($0) } ?? "?", at: NSPoint(x: centre.x + way.0 * reach, y: centre.y + way.1 * reach))
        }
    }

    // MARK: Editing

    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        grab = owner.convert(event.locationInWindow, from: nil)
        moved = false
    }

    override func mouseDragged(with event: NSEvent) {
        guard let grab else { return }
        let now = owner.convert(event.locationInWindow, from: nil)
        guard moved || hypot(now.x - grab.x, now.y - grab.y) > 3 else { return }
        moved = true
        shift(now.x - grab.x, now.y - grab.y)
        self.grab = now
    }

    override func mouseUp(with event: NSEvent) {
        grab = nil
        if moved { keep() } else { owner.open(index) }
    }

    private func shift(_ dx: CGFloat, _ dy: CGFloat) {
        control.x = max(0, min(1, control.x + dx / max(owner.bounds.width, 1)))
        control.y = max(0, min(1, control.y + dy / max(owner.bounds.height, 1)))
        place()
    }

    private func keep() { owner.change(index) { [control] in ($0.x, $0.y) = (control.x, control.y) } }

    override func keyDown(with event: NSEvent) {
        let step: CGFloat = event.modifierFlags.contains(.shift) ? 10 : 2
        switch event.keyCode {
        case 123: shift(-step, 0)
        case 124: shift(step, 0)
        case 125: shift(0, step)
        case 126: shift(0, -step)
        case 36, 49: owner.open(index)
        case 51, 117: owner.remove(index)
        default: owner.keyDown(with: event)
        }
    }

    override func keyUp(with event: NSEvent) { if (123...126).contains(event.keyCode) { keep() } }
}

/// What presses a control, its size, and its removal.
private final class ControlPanel: NSView {
    private unowned let owner: ControlsView
    private let index: Int
    private(set) var keys: [KeyButton] = []
    private var pads: [String?] = [nil]

    init(_ owner: ControlsView, _ index: Int) {
        self.owner = owner
        self.index = index
        super.init(frame: .zero)
        let control = owner.plan.controls[index], word = owner.word
        let title = NSTextField(labelWithString: owner.name(control))
        title.font = .systemFont(ofSize: 13, weight: .semibold)
        let names = switch control.kind {
        case .button, .skill: ["key"]
        case .zoom: ["zoomIn", "zoomOut"]
        case .stick, .swipe: ["up", "left", "down", "right"]
        case .look: ["lookKey"]
        }
        var rows: [[NSView]] = names.enumerated().map { slot, name in
            let button = KeyButton(owner, name: word(name)) { [weak owner] in owner?.setKey(index, slot, $0) } current: { [weak owner] in
                owner?.plan.controls.indices.contains(index) == true ? owner?.plan.controls[index].keys[slot] : nil
            }
            // Its own key is not pressed by what it holds.
            button.takesClicks = control.kind == .button
            keys.append(button)
            return [Self.label(word(name)), button]
        }
        let pad = NSPopUpButton()
        pads += control.kind.pads
        // One by one: `addItems` drops equal names.
        for one in pads { pad.menu?.addItem(withTitle: one.map(owner.padName) ?? word("none"), action: nil, keyEquivalent: "") }
        pad.selectItem(at: pads.firstIndex(of: control.pad) ?? 0)
        pad.target = self
        pad.action = #selector(padChosen(_:))
        pad.setAccessibilityLabel(word("pad"))
        if !control.kind.pads.isEmpty { rows.append([Self.label(word("pad")), pad]) }
        if control.kind == .button {
            let taps = NSPopUpButton()
            taps.addItems(withTitles: (1...10).map(String.init))
            taps.selectItem(at: (control.taps ?? 1) - 1)
            taps.target = self
            taps.action = #selector(tapped(_:))
            taps.setAccessibilityLabel(word("taps"))
            rows.append([Self.label(word("taps")), taps])
        }
        if control.kind.isRound {
            let size = NSSlider(value: control.size, minValue: 0.08, maxValue: 0.45, target: self, action: #selector(sized(_:)))
            size.widthAnchor.constraint(equalToConstant: 130).isActive = true
            size.setAccessibilityLabel(word("size"))
            rows.append([Self.label(word("size")), size])
        }
        let grid = NSGridView(views: rows)
        grid.rowSpacing = 8
        grid.columnSpacing = 24
        grid.column(at: 1).xPlacement = .trailing
        grid.rowAlignment = .firstBaseline
        let remove = NSButton(title: word("remove"), target: self, action: #selector(removed))
        remove.isBordered = false
        remove.contentTintColor = .systemRed
        var all: [NSView] = [title, grid]
        if let key = [Control.Kind.look: "lookNote", .swipe: "swipeNote", .zoom: "zoomNote", .skill: "skillNote"][control.kind] {
            let note = NSTextField(wrappingLabelWithString: word(key))
            note.font = .systemFont(ofSize: 11)
            note.textColor = .secondaryLabelColor
            note.preferredMaxLayoutWidth = 230
            all.append(note)
        }
        let stack = NSStackView(views: all + [remove])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 12
        fill(self, stack, 16)
    }

    required init?(coder: NSCoder) { fatalError() }

    private static func label(_ text: String) -> NSTextField {
        let label = NSTextField(labelWithString: text)
        label.textColor = .secondaryLabelColor
        return label
    }

    @objc private func padChosen(_ sender: NSPopUpButton) {
        let pad = pads[sender.indexOfSelectedItem]
        owner.change { layout in
            for i in layout.controls.indices where pad != nil && layout.controls[i].pad == pad { layout.controls[i].pad = nil }
            layout.controls[index].pad = pad
        }
    }

    @objc private func sized(_ sender: NSSlider) { owner.change(index) { $0.size = sender.doubleValue } }
    @objc private func tapped(_ sender: NSPopUpButton) {
        let taps = sender.indexOfSelectedItem + 1
        owner.change(index) { $0.taps = taps == 1 ? nil : taps }
    }
    @objc private func removed() { owner.remove(index) }
}

/// A menu's item and what it does.
private final class Choice: NSMenuItem {
    private let run: () -> Void

    init(_ title: String, on: Bool = false, _ run: @escaping () -> Void) {
        self.run = run
        super.init(title: title, action: #selector(chosen), keyEquivalent: "")
        target = self
        state = on ? .on : .off
    }

    required init(coder: NSCoder) { fatalError() }
    @objc private func chosen() { run() }
}

/// Says a key, and once clicked takes the next one pressed.
private final class KeyButton: NSButton {
    private unowned let owner: ControlsView
    private let taken: (Int) -> Void
    private let current: () -> Int?
    private var waits = false
    var takesClicks = false

    init(_ owner: ControlsView, name: String, taken: @escaping (Int) -> Void, current: @escaping () -> Int?) {
        self.owner = owner
        self.taken = taken
        self.current = current
        super.init(frame: .zero)
        bezelStyle = .rounded
        setButtonType(.momentaryPushIn)
        target = self
        action = #selector(wait)
        setAccessibilityLabel(name)
        say()
    }

    required init?(coder: NSCoder) { fatalError() }
    override var acceptsFirstResponder: Bool { true }

    private func say() {
        title = waits ? owner.word(takesClicks ? "pressOrClick" : "press") : owner.keyName(current()) ?? owner.word("none")
        setAccessibilityValue(title)
        needsDisplay = true
    }

    @objc func wait() {
        waits = true
        say()
        // Once its popover is in a window.
        DispatchQueue.main.async { [weak self] in _ = self.map { $0.window?.makeFirstResponder($0) } }
    }

    private func take(_ code: Int) {
        waits = false
        taken(code)
        say()
    }

    override func resignFirstResponder() -> Bool {
        waits = false
        say()
        return super.resignFirstResponder()
    }

    override func keyDown(with event: NSEvent) {
        guard waits else { return super.keyDown(with: event) }
        guard event.keyCode != 53 else { waits = false; return say() }
        if Screen.keys[event.keyCode] != nil { take(Int(event.keyCode)) }
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        // The arrows, Return and Tab come here first.
        guard waits, window?.firstResponder === self, !event.modifierFlags.contains(.command) else { return super.performKeyEquivalent(with: event) }
        keyDown(with: event)
        return true
    }

    override func flagsChanged(with event: NSEvent) {
        guard waits, let code = Screen.modifier(event), code.down else { return }
        take(code.key)
    }

    override func mouseDown(with event: NSEvent) { waits && takesClicks ? take(Control.leftClick) : super.mouseDown(with: event) }
    override func rightMouseDown(with event: NSEvent) { waits && takesClicks ? take(Control.rightClick) : super.rightMouseDown(with: event) }
}
