import 'package:bodega/app/shared/widgets/resizable_panel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const panel = ValueKey('panel'), child = ValueKey('child');

  Future<List<double?>> pump(
    WidgetTester tester, {
    double width = 1200,
    double part = 1 / 3,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, 600);
    addTearDown(tester.view.reset);
    final said = <double?>[];
    await tester.pumpWidget(
      MaterialApp(
        home: ResizablePanel(
          part: part,
          onChanged: said.add,
          panel: const SizedBox.expand(key: panel),
          child: const SizedBox.expand(key: child),
        ),
      ),
    );
    return said;
  }

  double wide(WidgetTester tester, Key key) =>
      tester.getSize(find.byKey(key)).width;

  /// A drag of [dx] from the panel's edge.
  Future<TestGesture> hold(WidgetTester tester, double dx) async {
    final edge = tester.getTopLeft(find.byKey(panel)) + const Offset(0, 300);
    final gesture = await tester.startGesture(edge);
    // Past what tells a drag from a click, and then what is asked.
    await gesture.moveBy(Offset(dx.sign * 20, 0));
    await gesture.moveBy(Offset(dx - dx.sign * 20, 0));
    await tester.pump();
    return gesture;
  }

  /// Lets go, and lets the double click's wait end.
  Future<void> release(WidgetTester tester, TestGesture gesture) async {
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('opens at a third, and the rest is the child\'s', (tester) async {
    await pump(tester);
    expect(wide(tester, panel), 400);
    expect(wide(tester, child), 800);
  });

  testWidgets('dragging its edge to the left widens it', (tester) async {
    final said = await pump(tester);
    final gesture = await hold(tester, -200);
    expect(wide(tester, panel), closeTo(600, 21));
    expect(wide(tester, panel) + wide(tester, child), 1200);
    expect(said, isEmpty, reason: 'only once the drag ends');
    final at = wide(tester, panel);
    await release(tester, gesture);
    expect(said.single, closeTo(at / 1200, 0.001));
  });

  testWidgets('and to the right narrows it', (tester) async {
    final said = await pump(tester, part: 0.5);
    await release(tester, await hold(tester, 150));
    expect(said.single! * 1200, lessThan(600));
  });

  testWidgets('neither side disappears', (tester) async {
    final said = await pump(tester);
    await release(tester, await hold(tester, 2000));
    expect(said.last! * 1200, ResizablePanel.minPanel);
    await release(tester, await hold(tester, -2000));
    expect(said.last! * 1200, 1200 - ResizablePanel.minChild);
  });

  testWidgets('a saved part fits a smaller window', (tester) async {
    await pump(tester, width: 760, part: 0.7);
    expect(wide(tester, child), greaterThanOrEqualTo(ResizablePanel.minChild));
    await pump(tester, width: 760, part: 0.1);
    expect(wide(tester, panel), ResizablePanel.minPanel);
  });

  testWidgets('a double click on the edge goes back to the default', (
    tester,
  ) async {
    final said = await pump(tester, part: 0.6);
    final edge = tester.getTopLeft(find.byKey(panel)) + const Offset(0, 300);
    await tester.tapAt(edge);
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tapAt(edge);
    await tester.pumpAndSettle();
    expect(said, [null]);
  });
}
