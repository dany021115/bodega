import 'package:bodega/app/shared/widgets/bottle_row.dart';
import 'package:bodega/domain/entities/bottle.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump.dart';

void main() {
  // F-19: at 720×480 every bottle was the same wine glass.
  testWidgets(
    'the compact sidebar tells bottles apart by their first letters',
    (tester) async {
      await tester.pumpWidget(
        wrapApp(
          Scaffold(
            body: Column(
              children: [
                for (final name in ['primera', 'segunda', 'x'])
                  BottleRow(
                    bottle: Bottle(name: name, ready: true),
                    selected: name == 'primera',
                    isOpen: false,
                    expanded: false,
                    onTap: () {},
                  ),
              ],
            ),
          ),
        ),
      );
      expect(find.text('Pr'), findsOneWidget);
      expect(find.text('Se'), findsOneWidget);
      expect(find.text('X'), findsOneWidget);
      expect(find.byIcon(Icons.wine_bar_rounded), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
