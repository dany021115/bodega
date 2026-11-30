import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// The two colors behind an icon: the one it has most of, and its second or a
/// darker tone of the first. Null when there is nothing to see in [rgba].
(Color, Color)? backdropOf(Uint8List rgba) {
  // Twelve hues, and the greys apart: a colored icon on a black or white tile
  // takes its color, and only one without color takes the grey.
  final hues = List.generate(12, (_) => (weight: 0.0, r: 0.0, g: 0.0, b: 0.0));
  var grey = 0.0, greys = 0, seen = 0, colored = 0;
  for (var i = 0; i + 3 < rgba.length; i += 4) {
    if (rgba[i + 3] < 128) continue;
    seen++;
    final (r, g, b) = (rgba[i], rgba[i + 1], rgba[i + 2]);
    final hsv = HSVColor.fromColor(Color.fromARGB(255, r, g, b));
    if (hsv.saturation < 0.25 || hsv.value < 0.15) {
      grey += hsv.value;
      greys++;
      continue;
    }
    colored++;
    final weight = hsv.saturation * hsv.value;
    final bin = (hsv.hue / 30).floor() % 12;
    final old = hues[bin];
    hues[bin] = (
      weight: old.weight + weight,
      r: old.r + r * weight,
      g: old.g + g * weight,
      b: old.b + b * weight,
    );
  }
  if (seen == 0) return null;

  /// Dark and calm enough for the labels over it, whatever the icon's is.
  Color tone(HSVColor color, double value) => color
      .withSaturation(color.saturation.clamp(0, 0.75))
      .withValue(color.value.clamp(value - 0.15, value))
      .toColor();

  if (colored < seen * 0.06) {
    final value = greys == 0 ? 0.0 : grey / greys;
    final base = HSVColor.fromAHSV(1, 0, 0, value);
    return (tone(base, 0.5), tone(base, 0.3));
  }
  hues.sort((a, b) => b.weight.compareTo(a.weight));
  HSVColor color(int i) => HSVColor.fromColor(
    Color.fromARGB(
      255,
      (hues[i].r / hues[i].weight).round(),
      (hues[i].g / hues[i].weight).round(),
      (hues[i].b / hues[i].weight).round(),
    ),
  );
  final first = color(0);
  final second = hues[1].weight >= hues[0].weight * 0.15 ? color(1) : first;
  return (tone(first, 0.7), tone(second, 0.4));
}

/// [child] over a gradient of the colors of the icon at [path], read once for
/// each path; over [fallback] until then, or if it cannot be read (AD6).
class IconBackdrop extends StatefulWidget {
  final String? path;
  final Gradient? fallback;
  final Widget? child;

  const IconBackdrop({super.key, this.path, this.fallback, this.child});

  @override
  State<IconBackdrop> createState() => _IconBackdropState();
}

class _IconBackdropState extends State<IconBackdrop> {
  /// An edited icon gets a new path, so a path's colors never change.
  static final Map<String, (Color, Color)?> _known = {};

  @override
  void initState() {
    super.initState();
    _read();
  }

  @override
  void didUpdateWidget(IconBackdrop old) {
    super.didUpdateWidget(old);
    if (old.path != widget.path) _read();
  }

  Future<void> _read() async {
    final path = widget.path;
    if (path == null || _known.containsKey(path)) return;
    (Color, Color)? colors;
    try {
      // Small: the colors of an icon are the same at 32 px.
      final codec = await ui.instantiateImageCodec(
        await File(path).readAsBytes(),
        targetWidth: 32,
      );
      final image = (await codec.getNextFrame()).image;
      final data = await image.toByteData(
        format: ui.ImageByteFormat.rawStraightRgba,
      );
      image.dispose();
      codec.dispose();
      if (data != null) colors = backdropOf(data.buffer.asUint8List());
    } on Object {
      // The icon itself falls to its initial too.
    }
    _known[path] = colors;
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final colors = _known[widget.path];
    final surface = Theme.of(context).colorScheme.surfaceContainerHighest;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: surface,
        gradient: colors == null
            ? widget.path == null
                  ? widget.fallback
                  : null
            : LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [colors.$1, colors.$2],
              ),
      ),
      child: widget.child,
    );
  }
}
