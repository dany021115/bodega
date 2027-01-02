import 'package:bloc_test/bloc_test.dart';
import 'package:bodega/app/bloc/bottles/bottles_bloc.dart';
import 'package:bodega/app/bloc/library/library_bloc.dart';
import 'package:bodega/app/bloc/locale/locale_bloc.dart';
import 'package:bodega/app/bloc/setup/setup_bloc.dart';
import 'package:bodega/app/shared/widgets/language_menu.dart';
import 'package:bodega/app/shared/widgets/app_version.dart';
import 'package:bodega/app/shared/widgets/main_shell.dart';
import 'package:bodega/app/shared/widgets/shell_state.dart';
import 'package:bodega/app/shared/widgets/side_bar.dart';
import 'package:bodega/device/theme/spacing.dart';
import 'package:bodega/domain/entities/bottle.dart';
import 'package:bodega/domain/entities/host_capabilities.dart';
import 'package:bodega/l10n/l10n.dart';
import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';

import '../support/pump.dart';

class _MockBottles extends MockBloc<BottlesEvent, BottlesState>
    implements BottlesBloc {}

/// file_selector's open dialog: it answers with [path], or cancels while that
/// is null.
class _OpenPicker extends FileSelectorPlatform {
  String? path;

  @override
  Future<XFile?> openFile({
    List<XTypeGroup>? acceptedTypeGroups,
    String? initialDirectory,
    String? confirmButtonText,
  }) async => path == null ? null : XFile(path!);
}

class _MockLibrary extends MockBloc<LibraryEvent, LibraryState>
    implements LibraryBloc {}

class _MockLocale extends MockBloc<LocaleEvent, LocaleState>
    implements LocaleBloc {}

class _MockSetup extends MockBloc<SetupEvent, SetupState>
    implements SetupBloc {}

void main() {
  final en = lookupAppL10n(const Locale('en'));
  late _MockBottles bottles;
  late _MockLibrary library;
  late _MockLocale language;
  late _MockSetup setup;

  setUpAll(() => registerFallbackValue(const BottlesEvent.load()));

  /// The host check has ended, on a host that can do what [capabilities]
  /// say.
  void showHost(HostCapabilities capabilities) => whenListen(
    setup,
    const Stream<SetupState>.empty(),
    initialState: SetupState(
      isChecking: false,
      runtime: true,
      capabilities: capabilities,
    ),
  );

  setUp(() {
    bottles = _MockBottles();
    library = _MockLibrary();
    language = _MockLocale();
    // A Mac: it opens Switch games.
    setup = _MockSetup();
    showHost(const HostCapabilities());
    whenListen(
      language,
      const Stream<LocaleState>.empty(),
      initialState: const LocaleState(),
    );
    whenListen(
      bottles,
      const Stream<BottlesState>.empty(),
      initialState: BottlesState(
        isLoading: false,
        bottles: [
          const Bottle(name: 'games', ready: true),
          const Bottle(name: 'broken', ready: false),
          const Bottle(name: 'steam', ready: true),
          for (var i = 0; i < 50; i++) Bottle(name: 'b$i', ready: true),
        ],
      ),
    );
    whenListen(
      library,
      const Stream<LibraryState>.empty(),
      initialState: const LibraryState(open: {'steam'}),
    );
  });

  Widget providers(Widget child) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<BottlesBloc>.value(value: bottles),
        BlocProvider<LibraryBloc>.value(value: library),
        BlocProvider<LocaleBloc>.value(value: language),
        BlocProvider<SetupBloc>.value(value: setup),
      ],
      child: child,
    );
  }

  Future<GoRouter> pumpShell(
    WidgetTester tester,
    double width, {
    Locale locale = const Locale('en'),
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, 700);
    addTearDown(tester.view.reset);

    final router = GoRouter(
      routes: [
        ShellRoute(
          builder: (context, state, child) => MainShell(child: child),
          routes: [
            GoRoute(
              path: '/',
              builder: (_, _) => const SizedBox.expand(key: ValueKey('page')),
            ),
            GoRoute(
              path: '/switch',
              builder: (_, _) => const SizedBox.expand(),
            ),
            GoRoute(path: '/lan', builder: (_, _) => const SizedBox.expand()),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      providers(wrapRouter(router, locale: locale, breakpoints: true)),
    );
    await tester.pumpAndSettle();
    return router;
  }

  /// The side bar item called [label]: whether it is the selected one.
  bool selected(WidgetTester tester, String label) => tester
      .widget<Semantics>(
        find.byWidgetPredicate(
          (widget) => widget is Semantics && widget.properties.label == label,
        ),
      )
      .properties
      .selected!;

  testWidgets('at 1000 px the sidebar shows text', (tester) async {
    await pumpShell(tester, 1000);
    expect(find.text('Library'), findsOneWidget);
    expect(find.text('BOTTLES'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('steam'), findsOneWidget);
    // The catalog has no sidebar item since the redesign.
    expect(find.text(en.catalogTitle), findsNothing);
  });

  testWidgets('at 600 px it shows only icons, with tooltips', (tester) async {
    await pumpShell(tester, 600);
    expect(find.text(en.navLibrary), findsNothing);
    expect(find.text(en.navBottles), findsNothing);
    expect(find.text('steam'), findsNothing);
    expect(find.byIcon(Icons.apps_rounded), findsOneWidget);
    expect(find.byIcon(Icons.settings_rounded), findsOneWidget);
    expect(find.byTooltip('Library'), findsOneWidget);
    expect(find.byTooltip('Settings'), findsOneWidget);
    expect(find.byTooltip('New bottle'), findsOneWidget);
    expect(find.text('S'), findsNothing);
    expect(find.text('G'), findsNothing);
  });

  // L4: the language is picked from a short menu, opened from an item at the
  // foot of the sidebar.
  group('Language', () {
    testWidgets('at 1000 px it sits between Backends and the version', (
      tester,
    ) async {
      await pumpShell(tester, 1000);
      double top(Finder finder) => tester.getTopLeft(finder).dy;
      final item = find.text('Language');
      expect(item, findsOneWidget);
      expect(top(item), greaterThan(top(find.text('Settings'))));
      expect(top(item), lessThan(top(find.byType(AppVersion))));
    });

    testWidgets('at 600 px only its icon shows, a button with a tooltip', (
      tester,
    ) async {
      await pumpShell(tester, 600);
      final icon = find.byIcon(Icons.translate_rounded);
      expect(icon, findsOneWidget);
      expect(find.text(en.navLanguage), findsNothing);
      expect(find.byTooltip('Language'), findsOneWidget);
      expect(
        tester.getSemantics(icon),
        isSemantics(label: 'Language', isButton: true),
      );
    });

    for (final width in [1000.0, 600.0]) {
      testWidgets('a click opens the short menu at $width px', (tester) async {
        await pumpShell(tester, width);
        expect(find.text(LanguageMenu.spanish), findsNothing);
        await tester.tap(find.byIcon(Icons.translate_rounded));
        await tester.pumpAndSettle();
        for (final name in [
          en.languageSystem,
          LanguageMenu.english,
          LanguageMenu.spanish,
        ]) {
          expect(find.text(name).hitTestable(), findsOneWidget);
        }
      });
    }
  });

  // LN9: Play with friends, only on a host with rooms.
  testWidgets('LN9 the rooms page has an item where rooms work', (
    tester,
  ) async {
    showHost(const HostCapabilities(lanPlay: true));
    final router = await pumpShell(tester, 1000);
    await tester.tap(find.text(en.navLan));
    await tester.pumpAndSettle();
    expect(router.state.matchedLocation, '/lan');
    expect(selected(tester, en.navLan), isTrue);

    showHost(const HostCapabilities());
    await pumpShell(tester, 1000);
    expect(find.text(en.navLan), findsNothing);
  });

  // switch-support SA18: the other place that holds games, under Library and
  // above the bottles, only on a host that opens Switch games.
  group('Switch', () {
    testWidgets('at 1000 px it sits between Library and the bottles, and a '
        'click opens it and marks it', (tester) async {
      final router = await pumpShell(tester, 1000);
      double top(Finder finder) => tester.getTopLeft(finder).dy;
      final item = find.text(en.navSwitch);
      expect(item, findsOneWidget);
      expect(top(item), greaterThan(top(find.text(en.navLibrary))));
      expect(top(item), lessThan(top(find.text(en.navBottles))));
      expect(selected(tester, en.navSwitch), isFalse);

      await tester.tap(item);
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/switch');
      expect(selected(tester, en.navSwitch), isTrue);
      expect(selected(tester, en.navLibrary), isFalse);
    });

    testWidgets('at 600 px only its icon shows, a button with a tooltip', (
      tester,
    ) async {
      await pumpShell(tester, 600);
      final icon = find.byIcon(Icons.videogame_asset_rounded);
      expect(icon, findsOneWidget);
      expect(find.text(en.navSwitch), findsNothing);
      expect(find.byTooltip('Switch'), findsOneWidget);
      expect(
        tester.getSemantics(icon),
        isSemantics(label: 'Switch', isButton: true),
      );
    });

    for (final width in [1000.0, 600.0]) {
      testWidgets('a host that does not open them has no item at $width px', (
        tester,
      ) async {
        showHost(const HostCapabilities(switchGames: false));
        await pumpShell(tester, width);
        // The side bar is there, without the item.
        expect(find.byIcon(Icons.apps_rounded), findsOneWidget);
        expect(find.byIcon(Icons.videogame_asset_rounded), findsNothing);
        expect(find.text(en.navSwitch), findsNothing);
        expect(find.byTooltip('Switch'), findsNothing);
      });
    }
  });

  // AD7: where MainFlutterWindow.swift puts the close, minimize and zoom
  // buttons, and how far down the title bar takes the clicks. Measured in the
  // app's window on macOS 27.2.
  group('the window buttons', () {
    const buttons = Rect.fromLTRB(17, 17, 77, 31);
    const band = 32.0;

    Rect panel(WidgetTester tester) => tester.getRect(
      find
          .descendant(
            of: find.byType(SideBar),
            matching: find.byType(DecoratedBox),
          )
          .first,
    );

    for (final width in [1000.0, 720.0]) {
      testWidgets('lie inside the sidebar at $width px', (tester) async {
        await pumpShell(tester, width);
        final bar = panel(tester);
        // As far from the side edges as from the top one, on both sides.
        expect(buttons.left - bar.left, 9);
        expect(buttons.top - bar.top, 9);
        expect(bar.right - buttons.right, greaterThanOrEqualTo(9));
      }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

      testWidgets('cover nothing of the sidebar at $width px', (tester) async {
        await pumpShell(tester, width);
        final logo = tester.getRect(
          find.descendant(
            of: find.byType(SideBar),
            matching: find.byType(Image),
          ),
        );
        expect(logo.top, greaterThanOrEqualTo(buttons.bottom + 8));
      }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

      testWidgets('leave the page below their title bar at $width px', (
        tester,
      ) async {
        await pumpShell(tester, width);
        final page = tester.getRect(find.byKey(const ValueKey('page')));
        // A page's own margin (24) is above its first control.
        expect(page.top + AppSpacing.xxl, greaterThanOrEqualTo(band));
      }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));
    }

    testWidgets('take no room on Linux, which has none', (tester) async {
      await pumpShell(tester, 720);
      expect(panel(tester).width, 60);
      expect(tester.getTopLeft(find.byKey(const ValueKey('page'))).dy, 0);
    }, variant: TargetPlatformVariant.only(TargetPlatform.linux));
  });

  testWidgets('in Spanish, its words are Spanish (L1)', (tester) async {
    final es = lookupAppL10n(const Locale('es'));
    await pumpShell(tester, 1000, locale: const Locale('es'));
    for (final text in <String Function(AppL10n)>[
      (l10n) => l10n.navLibrary,
      (l10n) => l10n.navBottles,
      (l10n) => l10n.navNewBottle,
      (l10n) => l10n.navLanguage,
    ]) {
      expect(find.text(text(es)), findsOneWidget);
      expect(find.text(text(en)), findsNothing);
    }
  });

  group('SideBar', () {
    Future<void> pumpBar(WidgetTester tester, String location) async {
      await tester.pumpWidget(
        providers(
          wrapApp(
            Scaffold(
              body: Row(
                children: [
                  SideBar(location: location, expanded: true),
                  const Expanded(child: SizedBox()),
                ],
              ),
            ),
          ),
        ),
      );
    }

    Semantics rowFor(WidgetTester tester, String label) => tester.widget(
      find.byWidgetPredicate(
        (widget) =>
            widget is Semantics &&
            widget.properties.label?.startsWith(label) == true,
      ),
    );

    testWidgets('marks the bottle of the current path', (tester) async {
      await pumpBar(tester, '/bottles/steam');
      expect(rowFor(tester, 'Bottle steam').properties.selected, isTrue);
      expect(rowFor(tester, 'Bottle games').properties.selected, isFalse);
    });

    testWidgets('marks a section only by its own path', (tester) async {
      await pumpBar(tester, '/backends');
      expect(rowFor(tester, 'Settings').properties.selected, isTrue);
      expect(rowFor(tester, 'Library').properties.selected, isFalse);
      expect(rowFor(tester, 'Switch').properties.selected, isFalse);
      expect(rowFor(tester, 'Bottle steam').properties.selected, isFalse);
    });

    testWidgets('says which is open and which is incomplete', (tester) async {
      await pumpBar(tester, '/library');
      expect(
        rowFor(tester, 'Bottle steam').properties.label,
        'Bottle steam, open',
      );
      expect(
        rowFor(tester, 'Bottle games').properties.label,
        'Bottle games, closed',
      );
      expect(
        rowFor(tester, 'Bottle broken').properties.label,
        'Bottle broken, incomplete',
      );
      expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);
    });

    testWidgets('50 bottles scroll without overflowing', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(801, 480);
      addTearDown(tester.view.reset);
      await pumpBar(tester, '/library');
      expect(tester.takeException(), isNull);
      // The items above the bottles and below them all stay on screen.
      for (final item in ['Library', 'Switch', 'Settings', 'Language']) {
        expect(find.text(item).hitTestable(), findsOneWidget, reason: item);
      }
    });

    testWidgets('Import asks for a file, then imports it', (tester) async {
      FileSelectorPlatform.instance = _OpenPicker()..path = '/d/steam.tar.gz';
      await pumpBar(tester, '/library');
      await tester.tap(find.text(en.navImportBottle));
      await tester.pumpAndSettle();
      verify(() => bottles.add(const BottlesEvent.import('/d/steam.tar.gz')))
          .called(1);
    });

    testWidgets('cancelling the file dialog imports nothing', (tester) async {
      FileSelectorPlatform.instance = _OpenPicker();
      await pumpBar(tester, '/library');
      await tester.tap(find.text(en.navImportBottle));
      await tester.pumpAndSettle();
      verify(() => bottles.add(const BottlesEvent.load())).called(1);
      verifyNever(() => bottles.add(any(that: isA<BottlesImportEvent>())));
    });

    testWidgets('Import waits while a job runs', (tester) async {
      whenListen(
        bottles,
        const Stream<BottlesState>.empty(),
        initialState: const BottlesState(isLoading: false, exporting: 'steam'),
      );
      FileSelectorPlatform.instance = _OpenPicker()..path = '/d/steam.tar.gz';
      await pumpBar(tester, '/library');
      await tester.tap(find.text(en.navImportBottle));
      await tester.pumpAndSettle();
      verifyNever(() => bottles.add(any(that: isA<BottlesImportEvent>())));
    });

    testWidgets('asks for the bottles when it appears', (tester) async {
      await pumpBar(tester, '/library');
      verify(() => bottles.add(const BottlesEvent.load())).called(1);
      verify(() => library.add(const LibraryEvent.load())).called(1);
    });
  });

  testWidgets('a game hides the side bar, and the section stays as it was '
      '(android-support AN19)', (tester) async {
    await pumpShell(tester, 1200);
    final page = tester.element(find.byKey(const ValueKey('page')));
    addTearDown(() => sideBarHidden.value = false);
    sideBarHidden.value = true;
    await tester.pump();
    expect(find.byType(SideBar), findsNothing);
    expect(tester.element(find.byKey(const ValueKey('page'))), same(page));
    sideBarHidden.value = false;
    await tester.pump();
    expect(find.byType(SideBar), findsOneWidget);
  });
}
