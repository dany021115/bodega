import Cocoa
import FlutterMacOS

/// Android's picture inside Bodega's window (.sdd/android-support AN19). The
/// frames come from the engine's shared memory and are drawn here, in a layer
/// of their own: they do not pass through Flutter. `Engine` and `Screen` are
/// those of `android/`, compiled into both apps.
final class AndroidScreenFactory: NSObject, FlutterPlatformViewFactory {
  static let type = "bodega/android-screen"
  private let messenger: FlutterBinaryMessenger

  init(_ messenger: FlutterBinaryMessenger) { self.messenger = messenger }

  func createArgsCodec() -> (FlutterMessageCodec & NSObjectProtocol)? { FlutterStandardMessageCodec.sharedInstance() }

  func create(withViewIdentifier id: Int64, arguments: Any?) -> NSView {
    AndroidScreen(FlutterMethodChannel(name: "\(Self.type)/\(id)", binaryMessenger: messenger), arguments as? [String: Any] ?? [:])
  }
}

/// Black, with Android's screen as large as fits in it.
final class AndroidScreen: NSView {
  private let screen = Screen()
  private let channel: FlutterMethodChannel

  init(_ channel: FlutterMethodChannel, _ arguments: [String: Any]) {
    self.channel = channel
    super.init(frame: .zero)
    wantsLayer = true
    layer?.backgroundColor = .black
    addSubview(screen)
    screen.setAccessibilityLabel(arguments["label"] as? String)
    screen.hint = arguments["hint"] as? String ?? ""
    screen.turn = Turn(quarter: arguments["turn"] as? Int ?? 0)
    let words = arguments["words"] as? [String: String] ?? [:]
    screen.words = { words[$0] ?? $0 }
    screen.onEdit = { [channel] in channel.invokeMethod("edit", arguments: nil) }
    screen.onEdited = { [channel] in channel.invokeMethod("edited", arguments: nil) }
    screen.onFrame = { [channel] in channel.invokeMethod("drawn", arguments: nil) }
    connect(arguments["socket"] as? String ?? "")
    channel.setMethodCallHandler { [weak self] call, result in self?.answer(call, result) }
  }

  required init?(coder: NSCoder) { fatalError() }

  private var closed = false

  /// The engine may take a moment to listen.
  private func connect(_ socket: String) {
    guard !closed, screen.engine == nil else { return }
    screen.engine = Engine(socket)
    if screen.engine == nil {
      DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in self?.connect(socket) }
    }
  }

  private func answer(_ call: FlutterMethodCall, _ result: FlutterResult) {
    switch call.method {
    case "turn":
      screen.turn = Turn(quarter: call.arguments as? Int ?? 0)
      needsLayout = true
      result(nil)
    case "controls":
      let now = call.arguments as? [String: Any] ?? [:]
      screen.controlsFile = (now["file"] as? String).map { URL(fileURLWithPath: $0) }
      screen.writing = now["writing"] as? Bool ?? false
      screen.controls.edit(now["editing"] as? Bool ?? false)
      result(nil)
    case "shake":
      screen.engine?.send("shake")
      result(nil)
    case "controlsMenu":
      result(nil)
      // It waits for the user: the answer goes first.
      DispatchQueue.main.async { [screen] in screen.controls.popMenu() }
    case "key":
      let code = call.arguments as? Int ?? 0
      screen.engine?.send("key \(code) 1")
      screen.engine?.send("key \(code) 0")
      result(nil)
    case "focus":
      result(window?.makeFirstResponder(screen.controls.isEditing ? screen.controls : screen) ?? false)
    case "close":
      closed = true
      left()
      screen.engine = nil
      screen.isPaused = true
      if let window, window.firstResponder === screen { window.makeFirstResponder(window.contentViewController?.view) }
      result(nil)
    default: result(FlutterMethodNotImplemented)
    }
  }

  override func layout() {
    super.layout()
    let shape = screen.turn.isSideways ? 9.0 / 16 : 16.0 / 9
    let width = min(bounds.width, bounds.height * shape)
    screen.frame = NSRect(x: (bounds.width - width) / 2, y: (bounds.height - width / shape) / 2, width: width, height: width / shape).integral
  }

  override func viewWillMove(toWindow new: NSWindow?) {
    super.viewWillMove(toWindow: new)
    let center = NotificationCenter.default
    center.removeObserver(self)
    if let new {
      center.addObserver(self, selector: #selector(left), name: NSWindow.didResignKeyNotification, object: new)
      center.addObserver(self, selector: #selector(entered), name: NSWindow.didEnterFullScreenNotification, object: new)
    } else {
      left()
      // The keyboard goes back to Bodega.
      if let window, window.firstResponder === screen { window.makeFirstResponder(window.contentViewController?.view) }
    }
  }

  /// What is typed goes to the game as soon as it shows.
  override func viewDidMoveToWindow() {
    super.viewDidMoveToWindow()
    guard !closed, let window else { return }
    window.makeFirstResponder(screen.controls.isEditing ? screen.controls : screen)
    if window.styleMask.contains(.fullScreen) { screen.showHint() }
  }

  @objc private func entered() { screen.showHint() }

  @objc private func left() { screen.releaseKeys() }
}
