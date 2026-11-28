import 'package:bodega/app/shared/widgets/app_search_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<List<String>> pump(WidgetTester tester) async {
    final said = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: RepaintBoundary(
              key: const ValueKey('shot'),
              child: SizedBox(
                width: 200,
                child: AppSearchField(hint: 'Search', onChanged: said.add),
              ),
            ),
          ),
        ),
      ),
    );
    return said;
  }

  testWidgets('what is painted is a capsule of 28 px', (tester) async {
    await pump(tester);
    // The pixels, not a widget's box: a fill can be smaller than its field.
    final image = (await tester.runAsync(
      () => captureImage(tester.element(find.byKey(const ValueKey('shot')))),
    ))!;
    final data = (await tester.runAsync(image.toByteData))!;
    bool painted(int x, int y) =>
        data.getUint8((y * image.width + x) * 4 + 3) > 0;
    expect(image.height, 28);
    // Its middle is filled from top to bottom, and its corners are cut.
    for (final y in [1, 7, 14, 20, 26]) {
      expect(painted(150, y), isTrue, reason: 'row $y');
    }
    for (final (x, y) in [(0, 0), (199, 0), (0, 27), (199, 27)]) {
      expect(painted(x, y), isFalse, reason: 'corner $x,$y');
    }
  });

  testWidgets('the glass and the text are centered on it', (tester) async {
    await pump(tester);
    final middle = tester.getCenter(find.byType(AppSearchField)).dy;
    expect(
      tester.getCenter(find.byIcon(Icons.search_rounded)).dy,
      closeTo(middle, 1),
    );
    expect(tester.getCenter(find.text('Search')).dy, closeTo(middle, 1));
  });

  testWidgets('says what is typed, and its button empties it', (tester) async {
    final said = await pump(tester);
    expect(find.byIcon(Icons.cancel_rounded), findsNothing);
    await tester.enterText(find.byType(TextField), 'blur');
    await tester.pump();
    await tester.tap(find.byIcon(Icons.cancel_rounded));
    await tester.pump();
    expect(said, ['blur', '']);
    expect(find.text('blur'), findsNothing);
    expect(find.byIcon(Icons.cancel_rounded), findsNothing);
  });

  testWidgets('a click anywhere on it starts typing', (tester) async {
    await pump(tester);
    await tester.tap(find.byIcon(Icons.search_rounded));
    await tester.pump();
    expect(
      tester.widget<TextField>(find.byType(TextField)).focusNode?.hasFocus,
      isTrue,
    );
  });
}
