import 'package:bloc_test/bloc_test.dart';
import 'package:bodega/app/bloc/backends/backends_bloc.dart';
import 'package:bodega/app/bloc/bottles/bottles_bloc.dart';
import 'package:bodega/app/bloc/install/install_bloc.dart';
import 'package:bodega/app/bloc/library/library_bloc.dart';
import 'package:bodega/app/bloc/switch/switch_bloc.dart';
import 'package:bodega/app/bloc/update/update_bloc.dart';
import 'package:bodega/app/shared/text/error_text.dart';
import 'package:bodega/app/shared/widgets/shell_body.dart';
import 'package:bodega/app/shared/widgets/update_dialog.dart';
import 'package:bodega/domain/entities/app_error.dart';
import 'package:bodega/domain/entities/app_update.dart';
import 'package:bodega/l10n/l10n.dart';
import 'package:bodega/app/bloc/dependencies/dependencies_bloc.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../support/pump.dart';

class _MockBackends extends MockBloc<BackendsEvent, BackendsState>
    implements BackendsBloc {}

class _MockUpdate extends MockBloc<UpdateEvent, UpdateState>
    implements UpdateBloc {}

class _MockLibrary extends MockBloc<LibraryEvent, LibraryState>
    implements LibraryBloc {}

class _MockInstall extends MockBloc<InstallEvent, InstallState>
    implements InstallBloc {}

class _MockSwitch extends MockBloc<SwitchEvent, SwitchState>
    implements SwitchBloc {}

class _MockBottles extends MockBloc<BottlesEvent, BottlesState>
    implements BottlesBloc {}

class _MockDependencies extends MockBloc<DependenciesEvent, DependenciesState>
    implements DependenciesBloc {}

/// No runtimes read and no job: the dependencies stay quiet.
_MockDependencies _quietDependencies() {
  final bloc = _MockDependencies();
  whenListen(
    bloc,
    const Stream<DependenciesState>.empty(),
    initialState: const DependenciesState(),
  );
  return bloc;
}

void main() {
  final en = lookupAppL10n(const Locale('en'));
  late _MockUpdate bloc;
  const mac = AppUpdate(
    version: '1.4.0',
    current: '1.3.0',
    notes: 'Fixes for Blur',
    page: 'https://x/page',
    installer: 'https://x/Bodega.dmg',
    sums: 'https://x/SHA256SUMS-macos',
  );
  const linux = AppUpdate(
    version: '1.4.0',
    current: '1.3.0',
    notes: 'Fixes for Blur',
    page: 'https://x/page',
    command: 'sudo apt install ./Bodega-1.4.0-linux-amd64.deb',
  );

  setUpAll(() => registerFallbackValue(const UpdateEvent.check()));
  setUp(() => bloc = _MockUpdate());

  Future<void> show(
    WidgetTester tester,
    UpdateState state, {
    Locale locale = const Locale('en'),
  }) async {
    when(() => bloc.state).thenReturn(state);
    await tester.pumpWidget(
      wrapApp(
        BlocProvider<UpdateBloc>.value(
          value: bloc,
          child: const Scaffold(body: UpdateDialog()),
        ),
        locale: locale,
      ),
    );
  }

  testWidgets('an update found before the shell showed, as on the setup '
      'page, opens its dialog once the shell does (A3, issue #19)', (
    tester,
  ) async {
    final library = _MockLibrary();
    final install = _MockInstall();
    final switchGames = _MockSwitch();
    whenListen(
      bloc,
      const Stream<UpdateState>.empty(),
      initialState: const UpdateState(update: mac),
    );
    whenListen(
      library,
      const Stream<LibraryState>.empty(),
      initialState: const LibraryState(),
    );
    whenListen(
      install,
      const Stream<InstallState>.empty(),
      initialState: const InstallState(),
    );
    whenListen(
      switchGames,
      const Stream<SwitchState>.empty(),
      initialState: const SwitchState(),
    );
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<LibraryBloc>.value(value: library),
          BlocProvider<UpdateBloc>.value(value: bloc),
          BlocProvider<BackendsBloc>.value(
            value: () {
              final backends = _MockBackends();
              whenListen(
                backends,
                const Stream<BackendsState>.empty(),
                initialState: const BackendsState(),
              );
              return backends;
            }(),
          ),
          BlocProvider<InstallBloc>.value(value: install),
          BlocProvider<SwitchBloc>.value(value: switchGames),
          BlocProvider<BottlesBloc>.value(
            value: () {
              final bottles = _MockBottles();
              whenListen(
                bottles,
                const Stream<BottlesState>.empty(),
                initialState: const BottlesState(),
              );
              return bottles;
            }(),
          ),
          BlocProvider<DependenciesBloc>.value(value: _quietDependencies()),
        ],
        child: wrapApp(const ShellBody(child: SizedBox.expand())),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(UpdateDialog), findsOneWidget);
    expect(find.text(en.updateTitle), findsOneWidget);

    // KA9: Escape on the app's own dialog is Not now.
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(UpdateDialog), findsNothing);
    verify(() => bloc.add(const UpdateEvent.dismiss())).called(1);
  });

  testWidgets('Not now and a click outside dismiss once, and nothing closes '
      'it while it downloads or installs (KA9)', (tester) async {
    Future<void> open(UpdateState state) async {
      when(() => bloc.state).thenReturn(state);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        wrapApp(
          Builder(
            builder: (context) => TextButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => BlocProvider<UpdateBloc>.value(
                  value: bloc,
                  child: const UpdateDialog(),
                ),
              ),
              child: const Text('go'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('go'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }

    for (final close in [
      () => tester.tap(find.text(en.updateNotNow)),
      () => tester.tapAt(const Offset(5, 5)),
      () => tester.sendKeyEvent(LogicalKeyboardKey.escape),
    ]) {
      await open(const UpdateState(update: mac));
      await close();
      await tester.pumpAndSettle();
      expect(find.byType(UpdateDialog), findsNothing);
      verify(() => bloc.add(const UpdateEvent.dismiss())).called(1);
    }
    for (final phase in [UpdatePhase.downloading, UpdatePhase.installing]) {
      await open(UpdateState(update: mac, phase: phase));
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.tapAt(const Offset(5, 5));
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(UpdateDialog), findsOneWidget);
      verifyNever(() => bloc.add(const UpdateEvent.dismiss()));
    }
  });

  testWidgets('an update this Mac can install (A3)', (tester) async {
    await show(tester, const UpdateState(update: mac));
    expect(find.text('A new version is available'), findsOneWidget);
    expect(find.text('Bodega 1.4.0 (you have 1.3.0)'), findsOneWidget);
    expect(find.text('Fixes for Blur'), findsOneWidget);
    expect(
      find.text('Your bottles, games and settings stay as they are.'),
      findsOneWidget,
    );
    expect(find.text('Not now'), findsOneWidget);
    await tester.tap(find.text('Update'));
    verify(() => bloc.add(const UpdateEvent.install())).called(1);
  });

  testWidgets('a Linux package gets the command and the page (A2)', (
    tester,
  ) async {
    await show(tester, const UpdateState(update: linux));
    expect(find.text(en.updateInstall), findsNothing);
    expect(find.text('View release'), findsOneWidget);
    expect(
      find.text(
        "Update it with your package manager, using the release's file:",
      ),
      findsOneWidget,
    );
    expect(
      find.text('sudo apt install ./Bodega-1.4.0-linux-amd64.deb'),
      findsOneWidget,
    );
  });

  testWidgets('the notes and the command show as published, in both '
      'languages (L17)', (tester) async {
    for (final locale in const [Locale('en'), Locale('es')]) {
      await show(tester, const UpdateState(update: linux), locale: locale);
      // The dialog is in that language, and the release text is not.
      expect(find.text(lookupAppL10n(locale).updateTitle), findsOneWidget);
      expect(find.text('Fixes for Blur'), findsOneWidget);
      expect(
        find.text('sudo apt install ./Bodega-1.4.0-linux-amd64.deb'),
        findsOneWidget,
      );
    }
  });

  testWidgets('notes written in both languages show in the app\'s, and notes '
      'without them show whole', (tester) async {
    const body =
        'Novedades de Bodega 1.4.0\n\n- Arreglos para Blur.\n\n'
        "What's new in Bodega 1.4.0\n\n- Fixes for Blur.";
    final both = linux.copyWith(notes: body);
    await show(tester, UpdateState(update: both), locale: const Locale('es'));
    expect(
      find.text('Novedades de Bodega 1.4.0\n\n- Arreglos para Blur.'),
      findsOneWidget,
    );
    expect(find.textContaining('Fixes for Blur'), findsNothing);
    await show(tester, UpdateState(update: both));
    expect(
      find.text("What's new in Bodega 1.4.0\n\n- Fixes for Blur."),
      findsOneWidget,
    );
    expect(find.textContaining('Arreglos'), findsNothing);
  });

  testWidgets('the download shows its progress and can be cancelled', (
    tester,
  ) async {
    await show(
      tester,
      const UpdateState(
        update: mac,
        phase: UpdatePhase.downloading,
        received: 5 << 20,
        total: 10 << 20,
      ),
    );
    // MB of 10^6 bytes (L13): 5 × 2^20 bytes are 5 MB, 10 × 2^20 are 10 MB.
    expect(find.text('Downloading · 50% · 5 MB of 10 MB'), findsOneWidget);
    expect(find.text(en.updateNotNow), findsNothing);
    await tester.tap(find.text('Cancel'));
    verify(() => bloc.add(const UpdateEvent.cancel())).called(1);
  });

  testWidgets('a failure says why, and the update stays available', (
    tester,
  ) async {
    await show(
      tester,
      const UpdateState(
        update: mac,
        error: AppError.checksumMismatch('Bodega-1.4.0-macos-arm64.dmg'),
      ),
    );
    expect(
      find.text(en.errChecksumMismatch('Bodega-1.4.0-macos-arm64.dmg')),
      findsOneWidget,
    );
    expect(find.text('Update'), findsOneWidget);
  });

  for (final refusal in const [
    AppError.updateNoSignature('SHA256SUMS-macos.sig'),
    AppError.updateBadSignature('SHA256SUMS-macos'),
    AppError.updateNoOpenssl(),
  ]) {
    testWidgets('SU2 after ${refusal.runtimeType} the way is the release '
        'page, not Update', (tester) async {
      await show(tester, UpdateState(update: mac, error: refusal));
      expect(find.text(refusal.localized(en)), findsOneWidget);
      expect(find.text(en.updateInstall), findsNothing);
      expect(find.text(en.updateViewRelease), findsOneWidget);
    });
  }

  // The detail is copied, never shown (L9): here hdiutil's stderr, which
  // data/ sets when the dmg does not mount (E13).
  group('an error with details', () {
    const detail = 'stderr: boom';
    const failed = AppError.processFailed('/usr/bin/hdiutil', 1);
    const withDetail = AppError.processFailed(
      '/usr/bin/hdiutil',
      1,
      detail: detail,
    );

    testWidgets('offers them to copy, and never shows them (L9)', (
      tester,
    ) async {
      final copied = <Object?>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied.add((call.arguments as Map)['text']);
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );

      await show(tester, const UpdateState(update: mac, error: withDetail));
      expect(
        find.text(en.errProcessFailed('/usr/bin/hdiutil', 1)),
        findsOneWidget,
      );
      expect(find.textContaining('boom', findRichText: true), findsNothing);

      await tester.tap(find.text('Copy details'));
      // The copy, then the toast, which slides in.
      await tester.pumpAndSettle();
      expect(copied, [detail]);
      expect(find.text('Copied'), findsOneWidget);
      // The toast closes by itself.
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
    });

    testWidgets('without them, there is nothing to copy (L9)', (tester) async {
      await show(tester, const UpdateState(update: mac, error: failed));
      expect(
        find.text(en.errProcessFailed('/usr/bin/hdiutil', 1)),
        findsOneWidget,
      );
      expect(find.text(en.commonCopyDetails), findsNothing);
    });

    testWidgets('with long notes, the text scrolls in the smallest window and '
        'the buttons stay', (tester) async {
      tester.view.physicalSize = const Size(720, 480);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await show(
        tester,
        UpdateState(
          update: mac.copyWith(
            notes: List.filled(30, 'Fixes for Blur').join('\n'),
          ),
          error: withDetail,
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.text('Update').hitTestable(), findsOneWidget);
      expect(find.text('Copy details'), findsOneWidget);
    });
  });
}
