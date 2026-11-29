import 'package:flutter/material.dart';

abstract class AppGradient {
  /// A two-color cover, as the one behind an app with no picture of its own.
  static LinearGradient cover(Color a, Color b) => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [a, b],
  );
}
