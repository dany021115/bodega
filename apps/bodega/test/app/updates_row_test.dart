import 'package:bloc_test/bloc_test.dart';
import 'package:bodega/app/bloc/update/update_bloc.dart';
import 'package:bodega/app/presentation/backends/widgets/updates_row.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher_platform_interface/link.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

import '../support/pump.dart';

class _MockUpdate extends MockBloc<UpdateEvent, UpdateState>
    implements UpdateBloc {}

/// url_launcher's platform: it records each page it is asked to open.
class _FakeBrowser extends UrlLauncherPlatform {
  final opened = <String>[];

  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    opened.add(url);
    return true;
  }
}

void main() {
  late _MockUpdate bloc;

  Future<void> pump(WidgetTester tester, UpdateState state) async {
    bloc = _MockUpdate();
    whenListen(bloc, const Stream<UpdateState>.empty(), initialState: state);
    await tester.pumpWidget(
      wrapApp(
        BlocProvider<UpdateBloc>.value(
          value: bloc,
          child: const Scaffold(body: UpdatesRow()),
        ),
      ),
    );
  }

  setUpAll(
    () => PackageInfo.setMockInitialValues(
      appName: 'Bodega',
      packageName: 'com.dany021115.bodega',
      version: '1.13.0',
      buildNumber: '22',
      buildSignature: '',
    ),
  );

  // First: AppVersion reads the version once per run, and only the test that
  // read it first gets the answer (app_version_test.dart).
  testWidgets('the version is a line under the title, where it starts (F-22)', (
    tester,
  ) async {
    await pump(tester, const UpdateState(check: UpdateCheck.upToDate));
    await tester.pumpAndSettle();
    final version = find.text('Version 1.13.0');
    expect(version, findsOneWidget);
    expect(
      tester.getTopLeft(version).dx,
      tester.getTopLeft(find.text('Updates')).dx,
    );
    expect(
      tester.getTopLeft(version).dy,
      lessThan(tester.getTopLeft(find.text('You have the latest version.')).dy),
    );
  });

  testWidgets('Check now looks for a newer version', (tester) async {
    await pump(tester, const UpdateState());
    expect(find.text('Updates'), findsOneWidget);
    await tester.tap(find.text('Check now'));
    verify(() => bloc.add(const UpdateEvent.check())).called(1);
  });

  testWidgets('it says how the look went', (tester) async {
    for (final (check, text) in [
      (UpdateCheck.checking, 'Checking…'),
      (UpdateCheck.upToDate, 'You have the latest version.'),
      (
        UpdateCheck.failed,
        "Couldn't check. Check your connection and try again.",
      ),
    ]) {
      await pump(tester, UpdateState(check: check));
      expect(find.text(text), findsOneWidget, reason: '$check');
    }
  });

  testWidgets('the button waits while a look or an install runs', (
    tester,
  ) async {
    await pump(tester, const UpdateState(check: UpdateCheck.checking));
    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, 'Check now'))
          .onPressed,
      isNull,
    );
  });

  testWidgets("What's new opens the running version's release page", (
    tester,
  ) async {
    PackageInfo.setMockInitialValues(
      appName: 'Bodega',
      packageName: 'com.dany021115.bodega',
      version: '1.13.0',
      buildNumber: '22',
      buildSignature: '',
    );
    final browser = _FakeBrowser();
    UrlLauncherPlatform.instance = browser;
    await pump(tester, const UpdateState());
    await tester.tap(find.text("What's new"));
    await tester.pumpAndSettle();
    expect(browser.opened, [
      'https://github.com/dany021115/bodega/releases/tag/v1.13.0',
    ]);
  });
}
