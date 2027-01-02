import 'package:bodega/domain/entities/android_step.dart';
import 'package:bodega/l10n/l10n.dart';

String androidStepText(AppL10n l10n, AndroidStep step) => switch (step) {
  AndroidStep.downloadingEngine => l10n.androidStepEngine,
  AndroidStep.installingEngine => l10n.androidStepInstallEngine,
  AndroidStep.downloadingAndroid => l10n.androidStepDownload,
  AndroidStep.unpackingAndroid => l10n.androidStepUnpack,
  AndroidStep.installingApp => l10n.androidStepApp,
  AndroidStep.installingGoogle => l10n.androidStepGoogle,
  AndroidStep.removingGoogle => l10n.androidStepGoogleRemove,
  AndroidStep.stopping => l10n.androidStepStop,
  AndroidStep.removing => l10n.androidStepRemove,
};
