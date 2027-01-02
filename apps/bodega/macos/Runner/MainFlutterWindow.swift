import AVFoundation
import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  private static let frameName = "BodegaMainWindow"

  /// Where the menu bar's items go to the app (AppDelegate, F-17).
  static var menu: FlutterMethodChannel?

  // Where the close button goes, from the window's top left corner: inside the
  // sidebar that floats under it, 9 px from its edges (AD7). The buttons end at
  // 31 px, within the title bar's own 32: macOS takes the clicks of the whole
  // title bar, so one made taller (an empty toolbar: 66 px) would take those of
  // the page's controls.
  private static let buttonsInset = NSPoint(x: 17, y: 17)

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)
    self.minSize = NSSize(width: 720, height: 480)
    // The page reaches the top of the window, under a title bar that shows
    // only its buttons.
    self.titlebarAppearsTransparent = true
    self.titleVisibility = .hidden
    self.styleMask.insert(.fullSizeContentView)
    // Starts at a fixed size, centered and never larger than the screen's
    // usable area: maximized, an ultrawide screen stretched every page across
    // it. Zoom still maximizes.
    let visible = (self.screen ?? NSScreen.main)?.visibleFrame
    self.setContentSize(
      NSSize(
        width: min(1150, visible?.width ?? 1150),
        height: min(800, visible?.height ?? 800)))
    self.center()
    // Later launches open where, and as big as, the user left the window.
    _ = self.setFrameUsingName(Self.frameName)
    self.setFrameAutosaveName(Self.frameName)
    self.keepButtonsInset()

    RegisterGeneratedPlugins(registry: flutterViewController)
    // desktop_drop lays a view over the whole page for the files dropped on it,
    // and that view would take the clicks meant for Android's screen
    // (AndroidScreen.swift). Without them it still gets the drops: AppKit looks
    // for those by the types a view registered, not by its hit test. A class of
    // its own, because AppKit reads once whether a class has a hit test: one
    // added to the plugin's own class is never asked for real clicks (27.2).
    let noHit: @convention(block) (NSView, NSPoint) -> NSView? = { _, _ in nil }
    for view in flutterViewController.view.subviews where !view.registeredDraggedTypes.isEmpty {
      guard let quiet = objc_allocateClassPair(type(of: view), "BodegaDropTarget", 0) else { continue }
      class_addMethod(
        quiet, #selector(NSView.hitTest(_:)), imp_implementationWithBlock(noHit), "@@:{CGPoint=dd}")
      objc_registerClassPair(quiet)
      object_setClass(view, quiet)
    }
    flutterViewController.registrar(forPlugin: "AndroidScreen").register(
      AndroidScreenFactory(flutterViewController.engine.binaryMessenger), withId: AndroidScreenFactory.type)
    Self.menu = FlutterMethodChannel(
      name: "bodega/menu", binaryMessenger: flutterViewController.engine.binaryMessenger)
    // Android's section gives a game the whole screen, and asks for it.
    Self.menu?.setMethodCallHandler { [weak self] call, result in
      guard call.method == "toggleFullScreen" else { return result(FlutterMethodNotImplemented) }
      self?.toggleFullScreen(nil)
      result(nil)
    }
    for (name, full) in [
      (NSWindow.didEnterFullScreenNotification, true), (NSWindow.didExitFullScreenNotification, false),
    ] {
      NotificationCenter.default.addObserver(forName: name, object: self, queue: .main) { _ in
        Self.menu?.invokeMethod("fullScreen", arguments: full)
      }
    }

    // Games open the microphone (voice chat) through Wine, and macOS asks
    // Bodega. Asked here, once, so no game waits on the question with its
    // window frozen (MW3 stayed black).
    if AVCaptureDevice.authorizationStatus(for: .audio) == .notDetermined {
      AVCaptureDevice.requestAccess(for: .audio) { _ in }
    }

    super.awakeFromNib()
  }

  /// From one button to the next, as AppKit lays them out. Read once: in the
  /// middle of a layout they are not all in place.
  private var buttonsStep: CGFloat = 0
  private var movingButtons = false

  private var buttons: [NSButton] {
    [.closeButton, .miniaturizeButton, .zoomButton].compactMap { self.standardWindowButton($0) }
  }

  /// AppKit puts the buttons back whenever it lays the title bar out (a resize,
  /// the way out of full screen): they are moved again each time it does.
  private func keepButtonsInset() {
    let buttons = self.buttons
    guard buttons.count == 3 else { return }
    self.buttonsStep = buttons[1].frame.minX - buttons[0].frame.minX
    let center = NotificationCenter.default
    for button in buttons {
      button.postsFrameChangedNotifications = true
      center.addObserver(
        self, selector: #selector(insetButtons),
        name: NSView.frameDidChangeNotification, object: button)
    }
    for name in [NSWindow.didResizeNotification, NSWindow.didExitFullScreenNotification] {
      center.addObserver(self, selector: #selector(insetButtons), name: name, object: self)
    }
    self.insetButtons()
  }

  @objc private func insetButtons() {
    // In full screen they are in a bar of the system's own. A move made here is
    // announced too, and has nothing to answer.
    guard !self.movingButtons, !self.styleMask.contains(.fullScreen) else { return }
    self.movingButtons = true
    defer { self.movingButtons = false }
    for (index, button) in self.buttons.enumerated() {
      guard let bar = button.superview else { continue }
      // Never past the bar, which other versions of macOS may draw shorter
      // (measured on 27.2).
      let y = min(Self.buttonsInset.y, bar.bounds.height - button.frame.height)
      button.setFrameOrigin(
        NSPoint(
          x: Self.buttonsInset.x + CGFloat(index) * self.buttonsStep,
          y: bar.isFlipped ? y : bar.bounds.height - y - button.frame.height))
    }
  }
}
