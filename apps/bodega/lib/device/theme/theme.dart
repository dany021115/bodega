import 'package:bodega/device/theme/color.dart';
import 'package:bodega/device/theme/radius.dart';
import 'package:flutter/material.dart';

class AppTheme {
  static ThemeData getLightTheme() => _buildTheme(Brightness.light);

  static ThemeData getDarkTheme() => _buildTheme(Brightness.dark);

  // === COLOR SCHEME ===

  static ColorScheme _colorScheme(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final text = dark ? AppColor.text : AppColor.textLight;
    final onAccent = dark ? AppColor.onAccent : AppColor.onAccentLight;
    final accent = dark ? AppColor.accent : AppColor.accentLight;
    final border = dark ? AppColor.border : AppColor.borderLight;

    return ColorScheme(
      brightness: brightness,
      primary: accent,
      onPrimary: onAccent,
      primaryContainer: accent,
      onPrimaryContainer: onAccent,
      secondary: accent,
      onSecondary: onAccent,
      tertiary: accent,
      onTertiary: onAccent,
      error: dark ? AppColor.error : AppColor.errorLight,
      onError: onAccent,
      surface: dark ? AppColor.background : AppColor.backgroundLight,
      onSurface: text,
      onSurfaceVariant: dark
          ? AppColor.textSecondary
          : AppColor.textSecondaryLight,
      surfaceContainerLow: dark
          ? AppColor.bottlePanel
          : AppColor.bottlePanelLight,
      surfaceContainer: dark ? AppColor.sidebar : AppColor.sidebarLight,
      surfaceContainerHigh: dark ? AppColor.surface : AppColor.surfaceLight,
      surfaceContainerHighest: dark
          ? AppColor.surface2
          : AppColor.surface2Light,
      outline: border,
      outlineVariant: border,
      shadow: Colors.black.withValues(alpha: dark ? 0.5 : 0.15),
      scrim: Colors.black.withValues(alpha: dark ? 0.6 : 0.4),
    );
  }

  // === COMPONENT THEMES ===

  static InputDecorationTheme _inputTheme(ColorScheme colors) =>
      InputDecorationTheme(
        filled: true,
        fillColor: colors.surfaceContainerHigh,
        border: OutlineInputBorder(
          borderRadius: AppRadius.xsBorder,
          borderSide: BorderSide(color: colors.outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: AppRadius.xsBorder,
          borderSide: BorderSide(color: colors.outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: AppRadius.xsBorder,
          borderSide: BorderSide(color: colors.primary, width: 2),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        isDense: true,
      );

  /// A push button: a capsule of 28 px (AD4).
  static const ButtonStyle _push = ButtonStyle(
    minimumSize: WidgetStatePropertyAll(Size(64, 28)),
    padding: WidgetStatePropertyAll(
      EdgeInsets.symmetric(horizontal: 14, vertical: 5),
    ),
    shape: WidgetStatePropertyAll(StadiumBorder()),
    textStyle: WidgetStatePropertyAll(
      TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
    ),
    visualDensity: VisualDensity.standard,
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
  );

  /// KA6: a 2 px ring while a button has keyboard focus. Material 3 marks
  /// focus only with a faint layer, which a filled button hides.
  static WidgetStateProperty<BorderSide?> _focusRing(
    ColorScheme colors, {
    BorderSide? otherwise,
  }) => WidgetStateProperty.resolveWith(
    (states) => states.contains(WidgetState.focused)
        ? BorderSide(color: colors.onSurface, width: 2)
        : otherwise,
  );

  static FilledButtonThemeData _filledButtonTheme(ColorScheme colors) =>
      FilledButtonThemeData(style: _push.copyWith(side: _focusRing(colors)));

  /// The other actions: a grey capsule, without an outline.
  static OutlinedButtonThemeData _outlinedButtonTheme(ColorScheme colors) =>
      OutlinedButtonThemeData(
        style: _push.copyWith(
          side: _focusRing(colors, otherwise: BorderSide.none),
          backgroundColor: WidgetStatePropertyAll(
            colors.onSurface.withValues(alpha: 0.1),
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? colors.onSurface.withValues(alpha: 0.38)
                : colors.onSurface,
          ),
        ),
      );

  static TextButtonThemeData _textButtonTheme(ColorScheme colors) =>
      TextButtonThemeData(style: _push.copyWith(side: _focusRing(colors)));

  static IconButtonThemeData _iconButtonTheme(ColorScheme colors) =>
      IconButtonThemeData(style: ButtonStyle(side: _focusRing(colors)));

  /// The system's switch: a white knob on the accent.
  static SwitchThemeData _switchTheme(ColorScheme colors) => SwitchThemeData(
    thumbColor: const WidgetStatePropertyAll(Colors.white),
    trackColor: WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.selected)
          ? colors.primary
          : colors.onSurface.withValues(alpha: 0.18),
    ),
    trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
  );

  static PopupMenuThemeData _menuTheme(ColorScheme colors) =>
      PopupMenuThemeData(
        color: colors.surfaceContainerHigh,
        surfaceTintColor: Colors.transparent,
        elevation: 12,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.mdBorder,
          side: BorderSide(color: colors.outline.withValues(alpha: 0.6)),
        ),
        textStyle: TextStyle(color: colors.onSurface, fontSize: 13),
        labelTextStyle: WidgetStatePropertyAll(
          TextStyle(color: colors.onSurface, fontSize: 13),
        ),
      );

  // === THEME BUILDER ===

  static ThemeData _buildTheme(Brightness brightness) {
    final colors = _colorScheme(brightness);

    return ThemeData(
      brightness: brightness,
      useMaterial3: true,
      colorScheme: colors,
      // KA6: the focus layer of the app's own controls (InkWell), visible on
      // both themes; Flutter's default is 12% white or black.
      focusColor: colors.primary.withValues(alpha: 0.35),
      scaffoldBackgroundColor: colors.surface,
      appBarTheme: AppBarTheme(
        scrolledUnderElevation: 0,
        elevation: 0,
        centerTitle: false,
        backgroundColor: colors.surface,
        foregroundColor: colors.onSurface,
      ),
      cardTheme: CardThemeData(
        color: colors.surfaceContainerHigh,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.mdBorder,
          side: BorderSide(color: colors.outline.withValues(alpha: 0.35)),
        ),
      ),
      dialogTheme: DialogThemeData(
        surfaceTintColor: Colors.transparent,
        titleTextStyle: TextStyle(
          color: colors.onSurface,
          fontSize: 17,
          fontWeight: FontWeight.w700,
        ),
        backgroundColor: colors.surfaceContainerHigh,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.lgBorder),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: colors.surfaceContainerHighest,
        contentTextStyle: TextStyle(color: colors.onSurface),
        actionTextColor: colors.primary,
      ),
      dividerTheme: DividerThemeData(
        color: colors.outline.withValues(alpha: 0.6),
        thickness: 1,
        space: 1,
      ),
      inputDecorationTheme: _inputTheme(colors),
      filledButtonTheme: _filledButtonTheme(colors),
      outlinedButtonTheme: _outlinedButtonTheme(colors),
      switchTheme: _switchTheme(colors),
      popupMenuTheme: _menuTheme(colors),
      splashFactory: NoSplash.splashFactory,
      textButtonTheme: _textButtonTheme(colors),
      iconButtonTheme: _iconButtonTheme(colors),
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      visualDensity: VisualDensity.standard,
    );
  }
}
