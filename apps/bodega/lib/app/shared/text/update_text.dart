/// A release's notes in the app's language (A3, L17). They are written once
/// in Spanish under "Novedades de Bodega X.Y.Z" and once in English under
/// "What's new in Bodega X.Y.Z" (AGENTS.md): the block of [languageCode]
/// shows, its heading included. Notes without that block show whole, as the
/// release publishes them.
String notesIn(String body, String languageCode) {
  final headings = {
    'es': RegExp(r'^Novedades de Bodega\b', multiLine: true),
    'en': RegExp(r"^What's new in Bodega\b", multiLine: true),
  };
  final starts = [
    for (final heading in headings.values)
      if (heading.firstMatch(body) case final match?) match.start,
  ];
  final start = headings[languageCode]?.firstMatch(body)?.start;
  if (start == null) return body;
  final ends = starts.where((other) => other > start);
  final end = ends.isEmpty ? body.length : ends.reduce((a, b) => a < b ? a : b);
  return body.substring(start, end).trim();
}
