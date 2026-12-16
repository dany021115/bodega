import 'package:injectable/injectable.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum PreferenceKey {
  darkTheme,
  collapsedSections,
  bottlePanel,
  libraryViewGrid,
  language,
  lanName,
}

@lazySingleton
class Preferences {
  final SharedPreferences _prefs;

  Preferences(this._prefs);

  bool? getDarkTheme() => _prefs.getBool(PreferenceKey.darkTheme.name);

  /// Null forgets it.
  Future<void> saveDarkTheme(bool? value) => value == null
      ? _prefs.remove(PreferenceKey.darkTheme.name)
      : _prefs.setBool(PreferenceKey.darkTheme.name, value);

  bool? getLibraryViewGrid() =>
      _prefs.getBool(PreferenceKey.libraryViewGrid.name);

  Future<void> saveLibraryViewGrid(bool value) =>
      _prefs.setBool(PreferenceKey.libraryViewGrid.name, value);

  List<String> getCollapsedSections() =>
      _prefs.getStringList(PreferenceKey.collapsedSections.name) ?? const [];

  Future<void> saveCollapsedSections(List<String> value) =>
      _prefs.setStringList(PreferenceKey.collapsedSections.name, value);

  /// The part of a bottle's page its panel takes, or null for a third.
  double? getBottlePanel() => _prefs.getDouble(PreferenceKey.bottlePanel.name);

  Future<void> saveBottlePanel(double? value) => value == null
      ? _prefs.remove(PreferenceKey.bottlePanel.name)
      : _prefs.setDouble(PreferenceKey.bottlePanel.name, value);

  /// The language chosen in Settings, as a language code, or null when the
  /// app follows the system's.
  String? getLanguage() => _prefs.getString(PreferenceKey.language.name);

  /// Saves [code]; null removes the key, so the system's language applies.
  Future<void> saveLanguage(String? code) => switch (code) {
    final code? => _prefs.setString(PreferenceKey.language.name, code),
    null => _prefs.remove(PreferenceKey.language.name),
  };

  /// The name last used in a room (LN9).
  String? getLanName() => _prefs.getString(PreferenceKey.lanName.name);

  Future<void> saveLanName(String name) =>
      _prefs.setString(PreferenceKey.lanName.name, name);
}
