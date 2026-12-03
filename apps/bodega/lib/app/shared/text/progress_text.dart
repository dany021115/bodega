import 'package:bodega/l10n/l10n.dart';

/// MB of 10^6 bytes, as Finder and GNOME Files count: what every size the app
/// shows is in.
double megabytes(int bytes) => bytes / 1000000;

/// A size in MB, or in GB from a thousand MB on: "1.1 GB", not "1,061 MB"
/// (F-15).
String sizeText(AppL10n l10n, int bytes) => bytes >= 1000000000
    ? l10n.sizeGigabytes(bytes / 1000000000)
    : l10n.sizeMegabytes(megabytes(bytes));

/// The progress of a download: an app's installer, an update or a backend.
/// Without a total, only what has arrived.
String downloadProgressText(
  AppL10n l10n, {
  required int received,
  int? total,
}) => total == null || total <= 0
    ? l10n.downloadProgressNoTotal(megabytes(received))
    : l10n.downloadProgress(
        received / total,
        megabytes(received),
        megabytes(total),
      );
