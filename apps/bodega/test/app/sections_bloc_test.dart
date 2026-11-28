import 'package:bloc_test/bloc_test.dart';
import 'package:bodega/app/bloc/sections/sections_bloc.dart';
import 'package:bodega/data/service/preference.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockPreferences extends Mock implements Preferences {}

void main() {
  late _MockPreferences preferences;

  setUp(() {
    preferences = _MockPreferences();
    when(() => preferences.getCollapsedSections()).thenReturn(const ['logs']);
    when(() => preferences.getBottlePanel()).thenReturn(null);
    when(() => preferences.saveBottlePanel(any())).thenAnswer((_) async {});
    when(() => preferences.saveCollapsedSections(any()))
        .thenAnswer((_) async {});
  });

  test('AD13 the panel starts at a third, or as it was left', () {
    expect(SectionsBloc(preferences).state.panel, 1 / 3);
    when(() => preferences.getBottlePanel()).thenReturn(0.5);
    expect(SectionsBloc(preferences).state.panel, 0.5);
  });

  blocTest<SectionsBloc, SectionsState>(
    'AD13 a width is kept, and null goes back to a third',
    build: () => SectionsBloc(preferences),
    act: (bloc) => bloc
      ..add(const SectionsEvent.resizePanel(0.4))
      ..add(const SectionsEvent.resizePanel(null)),
    expect: () => const [
      SectionsState(collapsed: {'logs'}, panel: 0.4),
      SectionsState(collapsed: {'logs'}),
    ],
    verify: (_) => verifyInOrder([
      () => preferences.saveBottlePanel(0.4),
      () => preferences.saveBottlePanel(null),
    ]),
  );

  test('remembers what was folded', () {
    expect(SectionsBloc(preferences).state.collapsed, {'logs'});
  });

  blocTest<SectionsBloc, SectionsState>(
    'toggling folds and unfolds, and saves it',
    build: () => SectionsBloc(preferences),
    act: (bloc) => bloc
      ..add(const SectionsEvent.toggle('actions'))
      ..add(const SectionsEvent.toggle('logs')),
    expect: () => const [
      SectionsState(collapsed: {'logs', 'actions'}),
      SectionsState(collapsed: {'actions'}),
    ],
    verify: (_) =>
        verify(() => preferences.saveCollapsedSections(const ['actions']))
            .called(1),
  );
}
