import 'package:flutter/foundation.dart';

/// What a section asks of the shell around it: a game in Android's section
/// takes the side bar's place (android-support AN19).
final sideBarHidden = ValueNotifier(false);

/// The window is in full screen, as the Mac tells it (MainFlutterWindow.swift).
final fullScreen = ValueNotifier(false);
