import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:bodega/app/shared/widgets/icon_backdrop.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Uint8List _pixels(Map<Color, int> colors) => Uint8List.fromList([
  for (final MapEntry(key: color, value: count) in colors.entries)
    for (var i = 0; i < count; i++) ...[
      (color.r * 255).round(),
      (color.g * 255).round(),
      (color.b * 255).round(),
      (color.a * 255).round(),
    ],
]);

double _hue(Color color) => HSVColor.fromColor(color).hue;

void main() {
  const red = Color(0xFFE02020), blue = Color(0xFF2040E0);
  const black = Color(0xFF000000), white = Color(0xFFFFFFFF);

  test('the color it has most of comes first, then its second', () {
    final (a, b) = backdropOf(_pixels({blue: 30, red: 70}))!;
    expect(_hue(a), closeTo(_hue(red), 8));
    expect(_hue(b), closeTo(_hue(blue), 8));
  });

  test('a speck of another color is not the second', () {
    final (a, b) = backdropOf(_pixels({red: 97, blue: 3}))!;
    expect(_hue(a), closeTo(_hue(red), 8));
    expect(_hue(b), closeTo(_hue(red), 8));
    expect(b.computeLuminance(), lessThan(a.computeLuminance()));
  });

  test('a colored icon on a black or white tile takes its color', () {
    for (final tile in [black, white]) {
      final (a, _) = backdropOf(_pixels({tile: 80, red: 20}))!;
      expect(_hue(a), closeTo(_hue(red), 8), reason: '$tile');
      expect(HSVColor.fromColor(a).saturation, greaterThan(0.5));
    }
  });

  test('an icon without color takes a grey', () {
    final (a, b) = backdropOf(_pixels({white: 50, black: 50, red: 2}))!;
    expect(HSVColor.fromColor(a).saturation, 0);
    expect(HSVColor.fromColor(b).saturation, 0);
  });

  test('what is transparent does not count', () {
    final (a, _) = backdropOf(
      _pixels({const Color(0x10E02020): 90, blue: 10}),
    )!;
    expect(_hue(a), closeTo(_hue(blue), 8));
    expect(backdropOf(_pixels({const Color(0x00000000): 9})), isNull);
    expect(backdropOf(Uint8List(0)), isNull);
  });

  test('white text reads over the darker end, whatever the icon', () {
    for (final color in [
      for (var hue = 0.0; hue < 360; hue += 15)
        HSVColor.fromAHSV(1, hue, 1, 1).toColor(),
      white,
      black,
    ]) {
      final (_, b) = backdropOf(_pixels({color: 10}))!;
      expect(
        1.05 / (b.computeLuminance() + 0.05),
        greaterThan(4.5),
        reason: '$color',
      );
    }
  });

  group('the widget', () {
    late Directory tmp;
    setUp(() => tmp = Directory.systemTemp.createTempSync('bodega-backdrop'));
    tearDown(() => tmp.deleteSync(recursive: true));

    const fallback = LinearGradient(colors: [white, black]);

    Future<BoxDecoration> shown(WidgetTester tester, String? path) async {
      // Inside runAsync: the file is read outside the test's fake clock.
      await tester.runAsync(() async {
        await tester.pumpWidget(
          MaterialApp(
            home: IconBackdrop(path: path, fallback: fallback),
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 500));
      });
      await tester.pump();
      return tester
              .widget<DecoratedBox>(
                find.descendant(
                  of: find.byType(IconBackdrop),
                  matching: find.byType(DecoratedBox),
                ),
              )
              .decoration
          as BoxDecoration;
    }

    testWidgets('takes the colors of the file', (tester) async {
      final path = '${tmp.path}/red.png';
      await tester.runAsync(() async {
        final recorder = ui.PictureRecorder();
        Canvas(recorder)
            .drawRect(const Rect.fromLTWH(0, 0, 64, 64), Paint()..color = red);
        final image = await recorder.endRecording().toImage(64, 64);
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        File(path).writeAsBytesSync(png!.buffer.asUint8List());
      });
      final gradient = (await shown(tester, path)).gradient!;
      expect(_hue(gradient.colors.first), closeTo(_hue(red), 8));
    });

    testWidgets('what cannot be read gets a plain surface', (tester) async {
      final path = '${tmp.path}/bad.png';
      File(path).writeAsStringSync('not a picture');
      expect((await shown(tester, path)).gradient, isNull);
      expect(tester.takeException(), isNull);
    });

    testWidgets('an app without a picture keeps its cover', (tester) async {
      expect((await shown(tester, null)).gradient, fallback);
    });
  });
}
