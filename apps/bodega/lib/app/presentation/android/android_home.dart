import 'dart:io';
import 'dart:ui';

import 'package:bodega/app/presentation/android/android_icon.dart';
import 'package:bodega/app/shared/widgets/confirm_dialog.dart';
import 'package:bodega/device/theme/spacing.dart';
import 'package:bodega/device/theme/typography.dart';
import 'package:bodega/domain/entities/android_app.dart';
import 'package:bodega/domain/entities/android_live.dart';
import 'package:bodega/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// Bodega's home of Android (android-support AN15): the last played, all the
/// apps, and the whole Android. It shows with Android stopped too.
class AndroidHome extends StatefulWidget {
  /// Google Play's app.
  static const store = 'com.android.vending';

  final List<AndroidApp> apps;
  final Set<String> open;
  final bool google;
  final ValueChanged<String> onChoose;
  final ValueChanged<String> onClose;
  final ValueChanged<String> onUninstall;
  final ValueChanged<String> onControls;
  final VoidCallback? onInstall;

  const AndroidHome({
    super.key,
    required this.apps,
    required this.open,
    required this.google,
    required this.onChoose,
    required this.onClose,
    required this.onUninstall,
    required this.onControls,
    required this.onInstall,
  });

  @override
  State<AndroidHome> createState() => _AndroidHomeState();
}

class _AndroidHomeState extends State<AndroidHome> {
  static const _searchText = TextStyle(fontSize: 13);
  static const _capsule = OutlineInputBorder(
    borderRadius: BorderRadius.all(Radius.circular(14)),
    borderSide: BorderSide.none,
  );

  String _search = '';

  Future<void> _uninstall(AndroidApp app) async {
    final l10n = context.l10n;
    final confirmed = await confirm(
      context,
      title: l10n.androidUninstallTitle(app.label),
      message: l10n.androidUninstallConfirm,
      action: l10n.androidUninstall,
    );
    if (confirmed) widget.onUninstall(app.package);
  }

  /// Open, Close and Uninstall, by the button or the right click.
  Widget _menu(AndroidApp app, Widget Function(MenuController menu) child) =>
      MenuAnchor(
        menuChildren: [
          MenuItemButton(
            onPressed: () => widget.onChoose(app.package),
            child: Text(context.l10n.commonOpen),
          ),
          if (widget.open.contains(app.package))
            MenuItemButton(
              onPressed: () => widget.onClose(app.package),
              child: Text(context.l10n.commonClose),
            ),
          MenuItemButton(
            onPressed: () => widget.onControls(app.package),
            child: Text(context.l10n.androidControls),
          ),
          MenuItemButton(
            onPressed: () => _uninstall(app),
            child: Text(context.l10n.androidUninstall),
          ),
        ],
        builder: (context, menu, _) => GestureDetector(
          onSecondaryTapUp: (details) =>
              menu.open(position: details.localPosition),
          child: child(menu),
        ),
      );

  String _when(AndroidApp app) {
    if (widget.open.contains(app.package)) return context.l10n.androidOpenNow;
    return DateFormat.yMMMd(Localizations.localeOf(context).toLanguageTag())
        .format(app.played!.toLocal());
  }

  Widget _card(AndroidApp app) {
    final styles = AppTextStyle(context);
    return Expanded(
      child: _menu(
        app,
        (_) => Material(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => widget.onChoose(app.package),
            child: Stack(
              fit: StackFit.expand,
              children: [
                // The icon's own colours, without its shapes.
                if (app.icon case final icon?)
                  ImageFiltered(
                    imageFilter: ImageFilter.blur(
                      sigmaX: 48,
                      sigmaY: 48,
                      tileMode: TileMode.clamp,
                    ),
                    child: Image.file(
                      File(icon),
                      fit: BoxFit.cover,
                      excludeFromSemantics: true,
                      errorBuilder: (_, _, _) => const SizedBox(),
                    ),
                  ),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.transparent, Colors.black87],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      AndroidIcon(app.icon, size: 52),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              app.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: styles.cardTitle?.copyWith(
                                color: Colors.white,
                              ),
                            ),
                            Text(
                              _when(app),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: styles.caption?.copyWith(
                                color: Colors.white70,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.play_circle_fill_rounded,
                        color: Colors.white,
                        size: 40,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _app(AndroidApp app) => SizedBox(
    width: 112,
    child: _menu(
      app,
      (menu) => Stack(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => widget.onChoose(app.package),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: SizedBox(
                width: double.infinity,
                child: Column(
                  children: [
                    AndroidIcon(app.icon, size: 72),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      app.label,
                      style: AppTextStyle(context).caption,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            top: 0,
            right: 0,
            child: IconButton(
              iconSize: 16,
              visualDensity: VisualDensity.compact,
              tooltip: context.l10n.androidMore(app.label),
              onPressed: menu.open,
              icon: const Icon(Icons.more_horiz_rounded),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _empty() {
    final l10n = context.l10n;
    final styles = AppTextStyle(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 56),
      child: Column(
        children: [
          Icon(
            Icons.sports_esports_rounded,
            size: 44,
            color: styles.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(height: AppSpacing.md),
          Text(l10n.androidNone, style: styles.subsectionTitle),
          const SizedBox(height: AppSpacing.xs),
          Text(
            widget.google ? l10n.androidNoneGoogle : l10n.androidNoneText,
            style: styles.bodySecondary,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final styles = AppTextStyle(context);
    final recent = [
      for (final app in widget.apps)
        if (app.played != null) app,
    ].take(3).toList();
    final wanted = _search.trim().toLowerCase();
    final found = [
      for (final app in widget.apps)
        if (app.label.toLowerCase().contains(wanted)) app,
    ];
    return ListView(
      // KA7: what the page keys scroll.
      primary: true,
      padding: const EdgeInsets.all(AppSpacing.xxl),
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppSpacing.lg,
          runSpacing: AppSpacing.md,
          children: [
            Text(l10n.androidApps, style: styles.screenTitle),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (widget.apps.isNotEmpty)
                  // The size and shape of the buttons beside it (AD4).
                  SizedBox(
                    width: 130,
                    height: 28,
                    child: TextField(
                      style: _searchText,
                      textAlignVertical: TextAlignVertical.center,
                      decoration: InputDecoration(
                        hintText: l10n.androidSearch,
                        hintStyle: _searchText,
                        fillColor: styles.colorScheme.onSurface.withValues(
                          alpha: 0.1,
                        ),
                        contentPadding: const EdgeInsets.only(right: 14),
                        prefixIcon: const Icon(Icons.search_rounded, size: 18),
                        prefixIconConstraints: const BoxConstraints(
                          minWidth: 38,
                          minHeight: 28,
                        ),
                        border: _capsule,
                        enabledBorder: _capsule,
                        focusedBorder: _capsule.copyWith(
                          borderSide: BorderSide(
                            color: styles.colorScheme.primary,
                            width: 2,
                          ),
                        ),
                      ),
                      onChanged: (value) => setState(() => _search = value),
                    ),
                  ),
                if (widget.google)
                  OutlinedButton.icon(
                    onPressed: () => widget.onChoose(AndroidHome.store),
                    icon: const Icon(Icons.storefront_rounded, size: 18),
                    label: const Text('Google Play'),
                  ),
                OutlinedButton.icon(
                  onPressed: widget.onInstall,
                  icon: const Icon(Icons.install_mobile_rounded, size: 18),
                  label: Text(l10n.androidInstallFile),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xl),
        if (widget.apps.isEmpty)
          _empty()
        else ...[
          if (wanted.isEmpty && recent.isNotEmpty) ...[
            SizedBox(
              height: 170,
              child: Row(
                spacing: AppSpacing.md,
                children: [for (final app in recent) _card(app)],
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            Text(l10n.androidAll, style: styles.sectionTitle),
            const SizedBox(height: AppSpacing.sm),
          ],
          if (found.isEmpty)
            Text(l10n.androidNotFound, style: styles.bodySecondary),
          Wrap(
            runSpacing: AppSpacing.sm,
            children: [for (final app in found) _app(app)],
          ),
        ],
        const SizedBox(height: AppSpacing.xl),
        Material(
          color: styles.colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(14),
          child: ListTile(
            leading: const Icon(Icons.smartphone_rounded),
            title: Text(l10n.androidWhole),
            subtitle: Text(l10n.androidWholeText),
            trailing: const Icon(Icons.chevron_right_rounded),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            onTap: () => widget.onChoose(AndroidLive.whole),
          ),
        ),
      ],
    );
  }
}
