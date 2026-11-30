import 'package:flutter/material.dart';

abstract class AppColor {
  // Apple's system colors (AD1).

  // === DARK ===
  static const Color background = Color(0xFF1E1E1E);
  static const Color sidebar = Color(0xFF2A2A2C);
  static const Color bottlePanel = Color(0xFF242426);
  static const Color surface = Color(0xFF2C2C2E);
  static const Color surface2 = Color(0xFF3A3A3C);
  static const Color border = Color(0xFF48484A);
  static const Color text = Color(0xFFFFFFFF);
  static const Color textSecondary = Color(0xFFAEAEB2);
  static const Color onAccent = Color(0xFFFFFFFF);

  // === ACCENT ===
  static const Color accent = Color(0xFF0A84FF);
  static const Color error = Color(0xFFFF6961);

  // === LIGHT ===
  static const Color backgroundLight = Color(0xFFFFFFFF);
  static const Color sidebarLight = Color(0xFFF2F2F7);
  static const Color bottlePanelLight = Color(0xFFF7F7F9);
  static const Color surfaceLight = Color(0xFFF5F5F7);
  static const Color surface2Light = Color(0xFFE5E5EA);
  static const Color borderLight = Color(0xFFD1D1D6);
  static const Color textLight = Color(0xFF1D1D1F);
  static const Color textSecondaryLight = Color(0xFF636366);
  static const Color onAccentLight = Color(0xFFFFFFFF);
  static const Color accentLight = Color(0xFF007AFF);
  static const Color errorLight = Color(0xFFD70015);

  // === SETTINGS TILES ===
  static const Color tileBlack = Color(0xFF1C1C1E);
  static const Color tileBlue = Color(0xFF007AFF);
  static const Color tileGrey = Color(0xFF8E8E93);
  static const Color tileGreen = Color(0xFF34C759);
  static const Color tileOrange = Color(0xFFFF9500);
  static const Color tilePurple = Color(0xFFAF52DE);
  static const Color tileIndigo = Color(0xFF5856D6);

  // === CATALOG STATUS ===
  static const Color statusTested = Color(0xFF30D158);
  static const Color statusReported = Color(0xFF409CFF);
  static const Color statusUntested = Color(0xFF98989D);
  static const Color statusBlocked = Color(0xFFFF453A);
  static const Color statusFlaky = Color(0xFFFF9F0A);

  // === CATALOG BRANDS (simple-icons); the black ones use the theme's color ===
  static const Color brandRockstar = Color(0xFFFCAF17);
  static const Color brandBattleNet = Color(0xFF4381C3);
  static const Color brandGog = Color(0xFF86328A);
}
