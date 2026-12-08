import 'package:bloc_test/bloc_test.dart';
import 'package:bodega/app/bloc/backends/backends_bloc.dart';
import 'package:bodega/app/bloc/dependencies/dependencies_bloc.dart';
import 'package:bodega/app/bloc/install/install_bloc.dart';
import 'package:bodega/app/bloc/storage/storage_bloc.dart';
import 'package:bodega/app/presentation/backends/widgets/storage_settings.dart';
import 'package:bodega/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../support/pump.dart';

class _MockStorage extends MockBloc<StorageEvent, StorageState>
    implements StorageBloc {}

class _MockInstall extends MockBloc<InstallEvent, InstallState>
    implements InstallBloc {}

class _MockBackends extends MockBloc<BackendsEvent, BackendsState>
    implements BackendsBloc {}

class _MockDependencies extends MockBloc<DependenciesEvent, DependenciesState>
    implements DependenciesBloc {}

void main() {
  final en = lookupAppL10n(const Locale('en'));
  late _MockStorage storage;

  Future<void> pump(
    WidgetTester tester, {
    int downloads = 2000000,
    InstallPhase phase = InstallPhase.idle,
    Stream<InstallState> installs = const Stream.empty(),
  }) {
    storage = _MockStorage();
    final install = _MockInstall();
    final backends = _MockBackends();
    final dependencies = _MockDependencies();
    whenListen(
      storage,
      const Stream<StorageState>.empty(),
      initialState: StorageState(folder: '/data', downloads: downloads),
    );
    whenListen(install, installs, initialState: InstallState(phase: phase));
    whenListen(
      backends,
      const Stream<BackendsState>.empty(),
      initialState: const BackendsState(),
    );
    whenListen(
      dependencies,
      const Stream<DependenciesState>.empty(),
      initialState: const DependenciesState(),
    );
    return tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<StorageBloc>.value(value: storage),
          BlocProvider<InstallBloc>.value(value: install),
          BlocProvider<BackendsBloc>.value(value: backends),
          BlocProvider<DependenciesBloc>.value(value: dependencies),
        ],
        child: wrapApp(const Scaffold(body: StorageSettings())),
      ),
    );
  }

  TextButton emptyButton(WidgetTester tester) => tester.widget<TextButton>(
    find.widgetWithText(TextButton, en.settingsDownloadsEmpty),
  );

  testWidgets('nothing is deleted without the confirmation', (tester) async {
    await pump(tester);
    expect(find.text('/data'), findsOneWidget);

    await tester.tap(find.text(en.settingsDownloadsEmpty));
    await tester.pumpAndSettle();
    await tester.tap(find.text(en.commonCancel));
    await tester.pumpAndSettle();
    verifyNever(() => storage.add(const StorageEvent.clearDownloads()));

    await tester.tap(find.text(en.settingsDownloadsEmpty));
    await tester.pumpAndSettle();
    await tester.tap(find.text(en.settingsDownloadsConfirmAction));
    await tester.pumpAndSettle();
    verify(() => storage.add(const StorageEvent.clearDownloads())).called(1);
  });

  testWidgets('off with nothing to empty', (tester) async {
    await pump(tester, downloads: 0);
    expect(emptyButton(tester).onPressed, isNull);
  });

  testWidgets('reads the size again once an install ends', (tester) async {
    await pump(
      tester,
      phase: InstallPhase.downloading,
      installs: Stream.value(const InstallState(phase: InstallPhase.done)),
    );
    await tester.pump();
    verify(() => storage.add(const StorageEvent.load())).called(1);
  });

  testWidgets('off while an install runs, and says why', (tester) async {
    await pump(tester, phase: InstallPhase.downloading);
    expect(emptyButton(tester).onPressed, isNull);
    expect(find.text(en.settingsDownloadsBusy), findsOneWidget);
  });
}
