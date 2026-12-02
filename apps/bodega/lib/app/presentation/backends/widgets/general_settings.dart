import 'package:bodega/app/bloc/locale/locale_bloc.dart';
import 'package:bodega/app/bloc/theme/theme_bloc.dart';
import 'package:bodega/app/presentation/backends/widgets/updates_row.dart';
import 'package:bodega/app/shared/widgets/language_menu.dart';
import 'package:bodega/app/shared/widgets/settings_group.dart';
import 'package:bodega/device/theme/color.dart';
import 'package:bodega/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// The app's own settings: appearance (AD8), language (L4) and looking for a
/// newer version.
class GeneralSettings extends StatelessWidget {
  const GeneralSettings({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final isDark = context.select((ThemeBloc bloc) => bloc.state.isDark);
    final code = context.select((LocaleBloc bloc) => bloc.state.code);

    return SettingsGroup(
      title: l10n.settingsGeneral,
      children: [
        SettingsRow(
          leading: const SettingsIcon(
            Icons.contrast_rounded,
            AppColor.tileBlack,
          ),
          title: l10n.settingsAppearance,
          trailing: SettingsPopup<bool?>(
            label: l10n.settingsAppearance,
            value: isDark,
            items: [
              (null, l10n.settingsAppearanceSystem),
              (false, l10n.settingsAppearanceLight),
              (true, l10n.settingsAppearanceDark),
            ],
            onChanged: (value) =>
                context.read<ThemeBloc>().add(ThemeEvent.set(value)),
          ),
        ),
        SettingsRow(
          leading: const SettingsIcon(
            Icons.translate_rounded,
            AppColor.tileBlue,
          ),
          title: l10n.navLanguage,
          trailing: SettingsPopup<String?>(
            label: l10n.navLanguage,
            value: code,
            items: [
              (null, l10n.languageSystem),
              ('en', LanguageMenu.english),
              ('es', LanguageMenu.spanish),
            ],
            onChanged: (value) =>
                context.read<LocaleBloc>().add(LocaleEvent.set(value)),
          ),
        ),
        const UpdatesRow(),
      ],
    );
  }
}
