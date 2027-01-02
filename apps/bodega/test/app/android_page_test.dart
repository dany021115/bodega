// The Android page in both languages (android-support AN1, AN2, AN8 to AN10,
// AN12).

import 'package:bloc_test/bloc_test.dart';
import 'package:bodega/app/bloc/android/android_bloc.dart';
import 'package:bodega/app/presentation/android/android_page.dart';
import 'package:bodega/app/shared/text/android_text.dart';
import 'package:bodega/domain/entities/android_app.dart';
import 'package:bodega/domain/entities/android_live.dart';
import 'package:bodega/domain/entities/android_problem.dart';
import 'package:bodega/domain/entities/android_settings.dart';
import 'package:bodega/domain/entities/android_status.dart';
import 'package:bodega/domain/entities/android_step.dart';
import 'package:bodega/domain/entities/app_error.dart';
import 'package:bodega/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../support/pump.dart';

class _MockAndroid extends MockBloc<AndroidEvent, AndroidState>
    implements AndroidBloc {}

const _none = AndroidStatus(
  newEngine: '0.1.0',
  android: '17',
  download: 1114000000,
  disk: 6000000000,
  googleDownload: 545000000,
  googleDisk: 4000000000,
);
final _here = _none.copyWith(engine: '0.1.0', image: true, bytes: 4200000000);

void main() {
  late _MockAndroid bloc;
  setUp(() => bloc = _MockAndroid());

  Future<AppL10n> pump(
    WidgetTester tester,
    AndroidState state, [
    String language = 'en',
  ]) async {
    tester.view.physicalSize = const Size(760, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    whenListen(bloc, const Stream<AndroidState>.empty(), initialState: state);
    await tester.pumpWidget(
      BlocProvider<AndroidBloc>.value(
        value: bloc,
        child: wrapApp(const AndroidPage(), locale: Locale(language)),
      ),
    );
    await tester.pump();
    return lookupAppL10n(Locale(language));
  }

  for (final language in ['en', 'es']) {
    testWidgets('$language: before installing, it tells what it takes and its '
        'limits, and Google Play is off (AN2, AN10, AN12)', (tester) async {
      final l10n = await pump(
        tester,
        const AndroidState(status: _none),
        language,
      );
      final size = l10n.sizeGigabytes(1.114);
      expect(
        find.text(l10n.androidDownloadSize(size, l10n.sizeGigabytes(6))),
        findsOneWidget,
      );
      expect(find.text(l10n.androidHonest), findsOneWidget);
      expect(find.text(l10n.androidGoogleNote), findsOneWidget);
      expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
      await tester.tap(find.text(l10n.androidInstall));
      verify(() => bloc.add(const AndroidEvent.install())).called(1);

      await tester.tap(find.byType(Switch));
      await tester.pump();
      expect(
        find.text(
          l10n.androidDownloadSize(
            l10n.sizeGigabytes(1.659),
            l10n.sizeGigabytes(10),
          ),
        ),
        findsOneWidget,
      );
      await tester.tap(find.text(l10n.androidInstall));
      verify(() => bloc.add(const AndroidEvent.install(google: true)))
          .called(1);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('$language: every step and problem has its words', (
      tester,
    ) async {
      final l10n = lookupAppL10n(Locale(language));
      expect({
        for (final step in AndroidStep.values) androidStepText(l10n, step),
      }, hasLength(AndroidStep.values.length));
      expect({
        for (final p in AndroidProblem.values) l10n.errAndroid(p.name),
      }, hasLength(AndroidProblem.values.length));
    });
  }

  testWidgets('the installed apps show with Android stopped, and one opens '
      'by its package (AN7)', (tester) async {
    final l10n = await pump(
      tester,
      AndroidState(
        status: _here.copyWith(
          apps: const [
            AndroidApp(package: 'a.zone', label: 'Zone'),
            AndroidApp(package: 'b.blocks', label: 'Blocks', icon: '/none.png'),
          ],
        ),
      ),
    );
    expect(find.text(l10n.androidApps), findsOneWidget);
    await tester.tap(find.text('Blocks'));
    verify(
      () => bloc.add(const AndroidEvent.choose('b.blocks', language: 'en')),
    ).called(1);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a download shows how far it is and can be cancelled; what '
      'changes things cannot', (tester) async {
    final l10n = await pump(
      tester,
      const AndroidState(
        status: _none,
        step: AndroidStep.downloadingAndroid,
        fraction: 0.426,
      ),
    );
    expect(
      find.text(l10n.androidStepPercent(l10n.androidStepDownload, 42)),
      findsOneWidget,
    );
    expect(find.text(l10n.androidInstall), findsNothing);
    await tester.tap(find.text(l10n.commonCancel));
    verify(() => bloc.add(const AndroidEvent.cancel())).called(1);
    await tester.pumpWidget(const SizedBox());

    await pump(
      tester,
      const AndroidState(status: _none, step: AndroidStep.unpackingAndroid),
    );
    expect(find.text(l10n.commonCancel), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the tabs go to a game and close it; the bar acts on Android '
      'only while it shows (AN4, AN16)', (tester) async {
    final l10n = await pump(
      tester,
      AndroidState(
        status: _here.copyWith(running: true),
        live: const AndroidLive(
          power: AndroidPower.running,
          tabs: [AndroidApp(package: 'a.zone', label: 'Zone')],
        ),
      ),
      'es',
    );
    await tester.tap(find.text('Zone'));
    verify(() => bloc.add(const AndroidEvent.choose('a.zone', language: 'es')))
        .called(1);
    await tester.tap(find.byTooltip(l10n.androidCloseApp('Zone')));
    verify(
      () => bloc.add(
        const AndroidEvent.tell(AndroidOrder.close, package: 'a.zone'),
      ),
    ).called(1);
    IconButton button(String name) => tester.widget(
      find.ancestor(
        of: find.byTooltip(name),
        matching: find.byType(IconButton),
      ),
    );
    expect(button(l10n.androidRotate).onPressed, isNull);
    expect(button(l10n.androidControls).onPressed, isNull);
    expect(button(l10n.androidShake).onPressed, isNull);
    await tester.tap(find.byTooltip(l10n.androidFolder));
    verify(() => bloc.add(const AndroidEvent.tell(AndroidOrder.folder)))
        .called(1);
    expect(button(l10n.androidOwnWindow).onPressed, isNotNull);
    await tester.pumpWidget(const SizedBox());
    // AN19: going elsewhere pauses it.
    verify(() => bloc.add(const AndroidEvent.tell(AndroidOrder.leave)))
        .called(1);
  });

  testWidgets('stopped, starting and in its own window, it says so (AN19)', (
    tester,
  ) async {
    Future<AppL10n> show(AndroidLive live) =>
        pump(tester, AndroidState(status: _here, live: live));
    final l10n = await show(
      const AndroidLive(place: 'a.b', power: AndroidPower.failed, detail: 'x'),
    );
    expect(find.text(l10n.androidFailed), findsOneWidget);
    expect(find.text('x'), findsOneWidget);
    await tester.tap(find.text(l10n.androidStart));
    verify(() => bloc.add(const AndroidEvent.choose('a.b', language: 'en')))
        .called(1);
    await tester.pumpWidget(const SizedBox());
    await show(const AndroidLive(place: 'a.b', power: AndroidPower.starting));
    expect(find.text(l10n.androidStartingLong), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await show(const AndroidLive(power: AndroidPower.running, window: true));
    await tester.tap(find.text(l10n.androidBring));
    verify(() => bloc.add(const AndroidEvent.tell(AndroidOrder.hide)))
        .called(1);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('its settings save each choice, and it stops and asks before '
      'removing (AN8, AN9, AN17)', (tester) async {
    const settings = AndroidSettings(
      height: 900,
      fps: 60,
      memory: 4096,
      cores: 4,
      heights: [720, 900],
      fpsChoices: [30, 60],
      memories: [4096],
      coreChoices: [4],
      restart: true,
    );
    final l10n = await pump(
      tester,
      AndroidState(
        status: _here.copyWith(running: true, google: true),
        settings: settings,
      ),
      'es',
    );
    await tester.tap(find.byTooltip(l10n.androidSettings));
    await tester.pumpAndSettle();
    verify(() => bloc.add(const AndroidEvent.settings())).called(1);
    expect(find.text(l10n.androidRestartNeeded), findsOneWidget);
    await tester.tap(find.text('1600 × 900'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1280 × 720'));
    await tester.pumpAndSettle();
    verify(
      () => bloc.add(AndroidEvent.settings(settings.copyWith(height: 720))),
    ).called(1);
    await tester.scrollUntilVisible(
      find.text(l10n.androidRemoveAll),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text(l10n.androidStop));
    verify(() => bloc.add(const AndroidEvent.stop())).called(1);

    await tester.tap(find.text(l10n.androidRemoveAll));
    await tester.pumpAndSettle();
    expect(
      find.text(l10n.androidRemoveAllConfirm(l10n.sizeGigabytes(4.2))),
      findsOneWidget,
    );
    await tester.tap(find.text(l10n.commonCancel));
    await tester.pumpAndSettle();
    verifyNever(() => bloc.add(const AndroidEvent.remove(everything: true)));

    await tester.tap(find.text(l10n.androidRemoveEngine));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(Dialog),
        matching: find.text(l10n.androidRemove),
      ),
    );
    await tester.pumpAndSettle();
    verify(() => bloc.add(const AndroidEvent.remove(everything: false)))
        .called(1);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('an older macOS sees only why (AN1), and an error its reason', (
    tester,
  ) async {
    final l10n = await pump(
      tester,
      AndroidState(
        status: _none.copyWith(needsMacos: '15.0'),
        error: const AppError.android(AndroidProblem.noSpace),
      ),
    );
    expect(find.text(l10n.androidNeedsMacos('15.0')), findsOneWidget);
    expect(find.text(l10n.androidInstall), findsNothing);
    expect(find.text(l10n.errAndroid('noSpace')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
