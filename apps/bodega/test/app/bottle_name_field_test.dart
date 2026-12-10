import 'package:bodega/app/presentation/bottles/widgets/rename_bottle_dialog.dart';
import 'package:bodega/app/shared/widgets/bottle_name_field.dart';
import 'package:bodega/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump.dart';

void main() {
  group('a bottle name as it is typed (F-05)', () {
    test('a space becomes -, and Spanish letters lose their marks', () {
      const formatter = BottleNameFormatter();
      String typed(String text) => formatter
          .formatEditUpdate(
            TextEditingValue.empty,
            TextEditingValue(
              text: text,
              selection: TextSelection.collapsed(offset: text.length),
            ),
          )
          .text;

      expect(typed('Mis juegos'), 'Mis-juegos');
      expect(typed('Diseño Ñandú güiro'), 'Diseno-Nandu-guiro');
      expect(typed('steam_2'), 'steam_2');
      // What it does not change, the rule still refuses.
      expect(typed('a/b.c'), 'a/b.c');
    });

    test('an accent still being composed is left alone', () {
      const value = TextEditingValue(
        text: 'Dise´',
        selection: TextSelection.collapsed(offset: 5),
        composing: TextRange(start: 4, end: 5),
      );
      expect(
        const BottleNameFormatter().formatEditUpdate(
          TextEditingValue.empty,
          value,
        ),
        value,
      );
    });

    testWidgets('the rename dialog takes "Mis juegos" as Mis-juegos', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapApp(const Scaffold(body: RenameBottleDialog(current: 'steam'))),
      );
      await tester.enterText(find.byType(TextField), 'Mis juegos');
      await tester.pump();

      expect(find.text('Mis-juegos'), findsOneWidget);
      final l10n = lookupAppL10n(const Locale('en'));
      expect(find.text(l10n.bottleNameRule), findsNothing);
      final rename = find.widgetWithText(FilledButton, l10n.commonRename);
      expect(tester.widget<FilledButton>(rename).onPressed, isNotNull);
    });

    testWidgets('the duplicate dialog starts with a name that fits', (
      tester,
    ) async {
      final long = 'a' * 64;
      await tester.pumpWidget(
        wrapApp(
          Scaffold(body: RenameBottleDialog(current: long, duplicate: true)),
        ),
      );
      final text = tester
          .widget<TextField>(find.byType(TextField))
          .controller!
          .text;
      expect(text, '${'a' * 59}-copy');
      expect(text.length, lessThanOrEqualTo(64));
      final l10n = lookupAppL10n(const Locale('en'));
      expect(find.text(l10n.bottleNameRule), findsNothing);
      final duplicate = find.widgetWithText(FilledButton, l10n.commonDuplicate);
      expect(tester.widget<FilledButton>(duplicate).onPressed, isNotNull);
    });

    testWidgets('the copy of a bottle takes the first name that is free', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapApp(
          const Scaffold(
            body: RenameBottleDialog(
              current: 'steam',
              duplicate: true,
              taken: ['steam', 'Steam-Copy', 'steam-copy2'],
            ),
          ),
        ),
      );
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.controller!.text, 'steam-copy3');

      // A name that is taken says so and cannot be saved.
      await tester.enterText(find.byType(TextField), 'steam-copy2');
      await tester.pump();
      final l10n = lookupAppL10n(const Locale('en'));
      expect(find.text(l10n.newBottleNameTaken), findsOneWidget);
      final duplicate = find.widgetWithText(FilledButton, l10n.commonDuplicate);
      expect(tester.widget<FilledButton>(duplicate).onPressed, isNull);
    });

    testWidgets('the rule is a text of its own, outside the field', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        wrapApp(const Scaffold(body: RenameBottleDialog(current: 'steam'))),
      );
      await tester.enterText(find.byType(TextField), 'a/b');
      await tester.pump();

      final l10n = lookupAppL10n(const Locale('en'));
      final rule = tester.getSemantics(find.text(l10n.bottleNameRule));
      expect(rule.label, l10n.bottleNameRule);
      for (SemanticsNode? node = rule; node != null; node = node.parent) {
        expect(node.getSemanticsData().flagsCollection.isTextField, isFalse);
      }
      handle.dispose();
    });
  });
}
