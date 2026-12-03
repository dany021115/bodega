import 'package:bloc_test/bloc_test.dart';
import 'package:bodega/app/bloc/locale/locale_bloc.dart';
import 'package:bodega/app/shared/widgets/bottle_row.dart';
import 'package:bodega/app/shared/widgets/gradient_button.dart';
import 'package:bodega/app/shared/widgets/language_menu.dart';
import 'package:bodega/app/shared/widgets/settings_group.dart';
import 'package:bodega/app/shared/widgets/side_bar_item.dart';
import 'package:bodega/app/shared/widgets/tap_target.dart';
import 'package:bodega/domain/entities/bottle.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump.dart';
import '../support/semantics.dart';

class _MockLocale extends MockBloc<LocaleEvent, LocaleState>
    implements LocaleBloc {}

void main() {
  // KA2, task 2: macOS names a control by its node's label, not its tooltip.
  testWidgets("an IconButton's icon semanticLabel becomes its node's label; a "
      'tooltip alone leaves it empty', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Row(
            children: [
              IconButton(
                tooltip: 'Options',
                icon: const Icon(Icons.more_horiz, semanticLabel: 'Options'),
                onPressed: () {},
              ),
              IconButton(
                tooltip: 'Close',
                icon: const Icon(Icons.close),
                onPressed: () {},
              ),
            ],
          ),
        ),
      ),
    );
    final named = tester.getSemantics(find.byIcon(Icons.more_horiz));
    expect(named.label, 'Options');
    final tooltipOnly = tester.getSemantics(find.byIcon(Icons.close));
    expect(tooltipOnly.label, isEmpty);
    expect(tooltipOnly.tooltip, 'Close');
    handle.dispose();
  });

  testWidgets('TapTarget is one button node, named once, that taps and says '
      'when it is selected (KA2, KA3)', (tester) async {
    final handle = tester.ensureSemantics();
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TapTarget(
            label: 'Library',
            selected: true,
            tooltip: false,
            onTap: () => taps++,
            child: InkWell(
              onTap: () => taps++,
              child: const Row(
                children: [Icon(Icons.grid_view), Text('Library')],
              ),
            ),
          ),
        ),
      ),
    );
    final node = tester.getSemantics(find.byType(TapTarget));
    expect(node.label, 'Library');
    expect(
      node,
      matchesSemantics(
        label: 'Library',
        isButton: true,
        isSelected: true,
        hasSelectedState: true,
        isEnabled: true,
        hasEnabledState: true,
        hasTapAction: true,
      ),
    );
    // The child's text is not a second node or a second name.
    expect(find.bySemanticsLabel('Library'), findsOneWidget);
    tester.semantics.tap(find.semantics.byLabel('Library'));
    expect(taps, 1);
    // A pointer tap still goes to the InkWell.
    await tester.tap(find.text('Library'));
    expect(taps, 2);
    handle.dispose();
  });

  testWidgets('a sidebar item is read once, as a selected button (KA3)', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    for (final expanded in [true, false]) {
      await tester.pumpWidget(
        wrapApp(
          Scaffold(
            body: SideBarItem(
              icon: Icons.grid_view_rounded,
              label: 'Biblioteca',
              selected: true,
              expanded: expanded,
              onTap: () {},
            ),
          ),
        ),
      );
      final node = tester.getSemantics(find.byType(SideBarItem));
      expect(node.label, 'Biblioteca', reason: 'expanded: $expanded');
      expect(
        node,
        matchesSemantics(
          label: 'Biblioteca',
          isButton: true,
          isSelected: true,
          hasSelectedState: true,
          isEnabled: true,
          hasEnabledState: true,
          hasTapAction: true,
        ),
      );
    }
    handle.dispose();
  });

  testWidgets("GradientButton is its own node, not joined to a dialog's "
      'header (KA3)', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      wrapApp(
        Scaffold(
          body: Column(
            children: [
              const Text('New bottle'),
              const Text("It's where your apps and games are installed."),
              GradientButton(label: 'Create bottle', onPressed: () {}),
            ],
          ),
        ),
      ),
    );
    final node = tester.getSemantics(find.byType(GradientButton));
    expect(node.label, 'Create bottle');
    expect(find.bySemanticsLabel('New bottle'), findsOneWidget);
    handle.dispose();
  });

  // Found on the real app with VoiceOver: the row had its name and the button
  // flag, and pressing it did nothing.
  testWidgets("a sidebar bottle opens when VoiceOver presses it", (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    var taps = 0;
    await tester.pumpWidget(
      wrapApp(
        Scaffold(
          body: BottleRow(
            bottle: const Bottle(name: 'games', ready: true),
            selected: false,
            isOpen: false,
            expanded: true,
            onTap: () => taps++,
          ),
        ),
      ),
    );
    expectNamedTapTargets(tester);
    tester.semantics.tap(find.semantics.byLabel(RegExp('games')));
    expect(taps, 1);
    handle.dispose();
  });

  // Flutter's MenuItemButton has no button flag: macOS showed the choices of
  // a settings menu as static text, which VoiceOver could not press.
  testWidgets('the choices of the settings and language menus are buttons', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final locale = _MockLocale();
    whenListen(
      locale,
      const Stream<LocaleState>.empty(),
      initialState: const LocaleState(),
    );
    await tester.pumpWidget(
      wrapApp(
        BlocProvider<LocaleBloc>.value(
          value: locale,
          child: Scaffold(
            body: Row(
              children: [
                const SizedBox(width: 220, child: LanguageMenu(expanded: true)),
                SettingsPopup<String>(
                  label: 'Look',
                  value: 'auto',
                  items: const [('auto', 'Automatic'), ('light', 'Light')],
                  onChanged: (_) {},
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byType(SettingsPopup<String>));
    await tester.pumpAndSettle();
    expect(
      tester
          .getSemantics(find.text('Light'))
          .getSemanticsData()
          .flagsCollection
          .isButton,
      isTrue,
    );
    expectNamedTapTargets(tester, 'in the settings menu');

    await tester.tapAt(const Offset(700, 500));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(LanguageMenu));
    await tester.pumpAndSettle();
    expect(find.text(LanguageMenu.spanish), findsOneWidget);
    expectNamedTapTargets(tester, 'in the language menu');
    handle.dispose();
  }, variant: TargetPlatformVariant.desktop());
}
