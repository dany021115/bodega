import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Android's picture, which the Mac draws in a view of its own
/// (macos/Runner/AndroidScreen.swift), with [waiting] over it until the first
/// one comes.
class AndroidScreen extends StatefulWidget {
  final String socket;
  final int turn;
  final String label;

  /// Said on entering full screen: how to leave it.
  final String hint;
  final Widget waiting;

  /// The game's controls (AN6): their file, whether they give way to text,
  /// and their editor with its words.
  final String? controls;
  final bool writing;
  final bool editing;
  final VoidCallback onEdit;
  final VoidCallback onEdited;
  final Map<String, String> words;

  const AndroidScreen({
    super.key,
    required this.socket,
    required this.turn,
    required this.label,
    required this.hint,
    required this.waiting,
    required this.controls,
    required this.writing,
    required this.editing,
    required this.onEdit,
    required this.onEdited,
    required this.words,
  });

  @override
  State<AndroidScreen> createState() => AndroidScreenState();
}

class AndroidScreenState extends State<AndroidScreen> {
  static const _type = 'bodega/android-screen';
  MethodChannel? _channel;
  bool _drawn = false;

  void _created(int id) {
    _channel = MethodChannel('$_type/$id')
      ..setMethodCallHandler((call) async {
        if (!mounted) return;
        if (call.method == 'drawn') setState(() => _drawn = true);
        if (call.method == 'edit') widget.onEdit();
        if (call.method == 'edited') widget.onEdited();
      });
    _sendControls();
  }

  void _sendControls() => _channel?.invokeMethod<void>('controls', {
    'file': widget.controls,
    'writing': widget.writing,
    'editing': widget.editing,
  });

  /// Presses a key of Android's, by its Linux code.
  void press(int code) => _channel?.invokeMethod<void>('key', code);

  void shake() => _channel?.invokeMethod<void>('shake');

  /// The Mac's own menu, at the pointer: what it does is done there.
  void controlsMenu() => _channel?.invokeMethod<void>('controlsMenu');

  /// The keyboard goes back to the game after a button of Bodega's took it.
  void focus() => _channel?.invokeMethod<void>('focus');

  @override
  void didUpdateWidget(AndroidScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.turn != widget.turn) {
      _channel?.invokeMethod<void>('turn', widget.turn);
    }
    if (oldWidget.controls != widget.controls ||
        oldWidget.writing != widget.writing ||
        oldWidget.editing != widget.editing) {
      _sendControls();
    }
  }

  @override
  void dispose() {
    // Flutter lets go of the view later, when it likes.
    _channel
      ?..setMethodCallHandler(null)
      ..invokeMethod<void>('close');
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      AppKitView(
        viewType: _type,
        creationParams: {
          'socket': widget.socket,
          'turn': widget.turn,
          'label': widget.label,
          'hint': widget.hint,
          'words': widget.words,
        },
        creationParamsCodec: const StandardMessageCodec(),
        onPlatformViewCreated: _created,
      ),
      if (!_drawn) widget.waiting,
    ],
  );
}
