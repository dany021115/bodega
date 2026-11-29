import 'package:bloc_test/bloc_test.dart';
import 'package:bodega/app/bloc/theme/theme_bloc.dart';
import 'package:bodega/data/service/preference.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockPreferences extends Mock implements Preferences {}

void main() {
  late _MockPreferences preferences;

  setUp(() {
    preferences = _MockPreferences();
    when(() => preferences.getDarkTheme()).thenReturn(null);
    when(() => preferences.saveDarkTheme(any())).thenAnswer((_) async {});
  });

  test('AD8 follows the system until told otherwise', () {
    expect(ThemeBloc(preferences).state.isDark, isNull);
  });

  test('starts with what was saved', () {
    when(() => preferences.getDarkTheme()).thenReturn(false);
    expect(ThemeBloc(preferences).state.isDark, isFalse);
  });

  blocTest<ThemeBloc, ThemeState>(
    'a choice applies and is saved, and the system can come back',
    build: () => ThemeBloc(preferences),
    act: (bloc) => bloc
      ..add(const ThemeEvent.set(true))
      ..add(const ThemeEvent.set(null)),
    expect: () => [const ThemeState(isDark: true), const ThemeState()],
    verify: (_) => verifyInOrder([
      () => preferences.saveDarkTheme(true),
      () => preferences.saveDarkTheme(null),
    ]),
  );
}
