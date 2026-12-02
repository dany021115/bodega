import 'package:bodega/domain/entities/library_app.dart';
import 'package:bodega/l10n/l10n.dart';

/// What an app row says about its program: its architecture when it matters,
/// then what its exe draws with (G2). A program built for Windows on ARM runs
/// only on the Native engine, and a row on the Rosetta engine says so before a
/// launch fails (AA1); where no Native engine can exist, that it cannot run.
String? programFactsText(
  AppL10n l10n,
  LibraryApp app,
  String? graphics, {
  bool nativeHere = true,
}) {
  final facts = [
    if (app.arm64)
      app.nativeEngine
          ? l10n.appArm64
          : nativeHere
          ? l10n.appArm64NeedsNative
          : l10n.appArm64CannotRun,
    ?graphics,
  ];
  return facts.isEmpty ? null : facts.join(' · ');
}
