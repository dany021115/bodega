// DA10: every runtime of the engine's table has a line of its own in the
// section, in both languages, so a new row fails here until it is worded.

import 'package:bodega/app/shared/text/dependency_text.dart';
import 'package:bodega/l10n/l10n.dart';
import 'package:engine/engine.dart' as engine;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every runtime of the table has its own line', () {
    for (final l10n in [
      lookupAppL10n(const Locale('en')),
      lookupAppL10n(const Locale('es')),
    ]) {
      for (final row in engine.dependencyTable) {
        expect(
          l10n.runtimeLine(row.id),
          isNot(l10n.depsLineOther),
          reason: '${row.id} (${l10n.localeName})',
        );
      }
    }
  });
}
