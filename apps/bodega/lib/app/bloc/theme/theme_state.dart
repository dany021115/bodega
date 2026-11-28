part of 'theme_bloc.dart';

@freezed
abstract class ThemeState with _$ThemeState {
  /// Null follows the system (AD8).
  const factory ThemeState({bool? isDark}) = _ThemeState;
}
