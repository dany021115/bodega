import 'dart:io';

import 'package:bodega/app/bloc/android/android_bloc.dart';
import 'package:bodega/app/bloc/backends/backends_bloc.dart';
import 'package:bodega/app/bloc/bottles/bottles_bloc.dart';
import 'package:bodega/app/bloc/catalog/catalog_bloc.dart';
import 'package:bodega/app/bloc/dependencies/dependencies_bloc.dart';
import 'package:bodega/app/bloc/graphics/graphics_bloc.dart';
import 'package:bodega/app/bloc/install/install_bloc.dart';
import 'package:bodega/app/bloc/lan/lan_bloc.dart';
import 'package:bodega/app/bloc/library/library_bloc.dart';
import 'package:bodega/app/bloc/locale/locale_bloc.dart';
import 'package:bodega/app/bloc/sections/sections_bloc.dart';
import 'package:bodega/app/bloc/setup/setup_bloc.dart';
import 'package:bodega/app/bloc/storage/storage_bloc.dart';
import 'package:bodega/app/bloc/switch/switch_bloc.dart';
import 'package:bodega/app/bloc/theme/theme_bloc.dart';
import 'package:bodega/app/bloc/update/update_bloc.dart';
import 'package:bodega/app/bloc/view_mode/view_mode_bloc.dart';
import 'package:bodega/app/router.dart';
import 'package:bodega/app/shared/widgets/page_keys.dart';
import 'package:bodega/device/helpers/breakpoints.dart';
import 'package:bodega/device/theme/theme.dart';
import 'package:bodega/di.dart';
import 'package:bodega/l10n/l10n.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:responsive_framework/responsive_framework.dart';
import 'package:toastification/toastification.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await configureDependencies();
  // windows-rooms WR1: on Windows, Bodega is only rooms.
  runApp(Platform.isWindows ? const RoomsApp() : const BodegaApp());
}

/// Windows' app (windows-rooms WR7): the rooms, the language, the theme and
/// updates; none of the bottles' blocs.
class RoomsApp extends StatefulWidget {
  const RoomsApp({super.key});

  @override
  State<RoomsApp> createState() => _RoomsAppState();
}

class _RoomsAppState extends State<RoomsApp> {
  final GoRouter _router = createRoomsRouter();

  /// As in [BodegaApp]: only a release build looks for updates.
  final UpdateBloc _updates = kReleaseMode
      ? (getIt<UpdateBloc>()..add(const UpdateEvent.check()))
      : getIt<UpdateBloc>();

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider.value(value: _updates),
        BlocProvider.value(value: getIt<LanBloc>()),
        BlocProvider.value(value: getIt<LocaleBloc>()),
        BlocProvider(create: (_) => getIt<ThemeBloc>()),
      ],
      child: _AppView(router: _router),
    );
  }
}

class BodegaApp extends StatefulWidget {
  const BodegaApp({super.key});

  @override
  State<BodegaApp> createState() => _BodegaAppState();
}

class _BodegaAppState extends State<BodegaApp> {
  final SetupBloc _setup = getIt<SetupBloc>()..add(const SetupEvent.check());
  late final GoRouter _router = createRouter(_setup);

  /// A1: only a release build looks for updates, once per start; a
  /// development build would replace itself (design §5).
  final UpdateBloc _updates = kReleaseMode
      ? (getIt<UpdateBloc>()..add(const UpdateEvent.check()))
      : getIt<UpdateBloc>();

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider.value(value: _setup),
        // MA1: Mach9's latest release, at start and hourly.
        BlocProvider.value(
          value: getIt<BackendsBloc>()..add(const BackendsEvent.checkMach9()),
        ),
        BlocProvider.value(value: getIt<BottlesBloc>()),
        BlocProvider.value(value: getIt<CatalogBloc>()),
        BlocProvider.value(value: getIt<DependenciesBloc>()),
        BlocProvider.value(value: getIt<GraphicsBloc>()),
        BlocProvider.value(value: getIt<InstallBloc>()),
        BlocProvider.value(value: _updates),
        BlocProvider.value(value: getIt<LibraryBloc>()),
        // LN9: the room lives while you move between pages.
        BlocProvider.value(value: getIt<LanBloc>()),
        BlocProvider.value(value: getIt<SwitchBloc>()),
        // An install goes on while you move between pages.
        BlocProvider.value(value: getIt<AndroidBloc>()),
        BlocProvider.value(value: getIt<LocaleBloc>()),
        BlocProvider.value(value: getIt<ViewModeBloc>()),
        BlocProvider(create: (_) => getIt<SectionsBloc>()),
        BlocProvider(create: (_) => getIt<StorageBloc>()),
        BlocProvider(create: (_) => getIt<ThemeBloc>()),
      ],
      child: _AppView(router: _router),
    );
  }
}

/// The app in its theme and its language, rebuilt when either changes.
class _AppView extends StatelessWidget {
  final GoRouter router;

  const _AppView({required this.router});

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeBloc>().state;
    final language = context.select((LocaleBloc bloc) => bloc.state.code);

    return ToastificationWrapper(
      child: MaterialApp.router(
        title: 'Bodega',
        debugShowCheckedModeBanner: false,
        // The language chosen in Settings. With none (null), the system's
        // ordered list picks it, and a list with neither language gets
        // English, the first supported one.
        locale: language == null ? null : Locale(language),
        localizationsDelegates: AppL10n.localizationsDelegates,
        supportedLocales: AppL10n.supportedLocales,
        builder: (context, child) => PageKeys(
          child: ResponsiveBreakpoints.builder(
            child: child!,
            breakpoints: appBreakpoints,
          ),
        ),
        themeMode: switch (theme.isDark) {
          null => ThemeMode.system,
          true => ThemeMode.dark,
          false => ThemeMode.light,
        },
        theme: AppTheme.getLightTheme(),
        darkTheme: AppTheme.getDarkTheme(),
        routerConfig: router,
      ),
    );
  }
}
