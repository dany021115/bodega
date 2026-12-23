import 'package:bloc_test/bloc_test.dart';
import 'package:bodega/app/bloc/lan/lan_bloc.dart';
import 'package:bodega/app/presentation/lan/lan_page.dart';
import 'package:bodega/domain/entities/lan_room.dart';
import 'package:bodega/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../support/pump.dart';

class _MockLan extends MockBloc<LanEvent, LanRoomState> implements LanBloc {}

void main() {
  late _MockLan lan;
  setUp(() => lan = _MockLan());

  Future<AppL10n> show(
    WidgetTester tester,
    LanRoomState state, {
    String locale = 'en',
  }) async {
    whenListen(lan, const Stream<LanRoomState>.empty(), initialState: state);
    // A fresh page each time, as the bloc's state changes under it.
    await tester.pumpWidget(const SizedBox());
    tester.view.physicalSize = const Size(1000, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      BlocProvider<LanBloc>.value(
        value: lan,
        child: wrapApp(const LanPage(), locale: Locale(locale)),
      ),
    );
    await tester.pump();
    return lookupAppL10n(Locale(locale));
  }

  const ready = LanRoomState(checked: true, installed: true, name: 'Ana');
  const players = [
    LanPlayer(name: 'Ana', address: '10.78.42.1', path: LanPath.host),
    LanPlayer(name: 'Beto', address: '10.78.42.2', path: LanPath.direct),
    LanPlayer(name: 'Caro', address: '10.78.42.3', path: LanPath.relay),
  ];

  for (final locale in ['en', 'es']) {
    group('LN9 in $locale', () {
      testWidgets('not installed: why, and Install', (tester) async {
        final l10n = await show(
          tester,
          const LanRoomState(checked: true),
          locale: locale,
        );
        expect(find.text(l10n.navLan), findsOneWidget);
        expect(find.text(l10n.lanInstallBody), findsOneWidget);
        await tester.tap(find.text(l10n.lanInstall));
        verify(() => lan.add(const LanEvent.install())).called(1);
        // A new check when the page opens.
        verify(() => lan.add(const LanEvent.check())).called(1);
      });

      testWidgets('Linux without pkexec: the command, no button', (
        tester,
      ) async {
        const line = "sudo install -D -o root -g root -m 4755 '/h/b' '/t'";
        final l10n = await show(
          tester,
          const LanRoomState(checked: true, manualInstall: line),
          locale: locale,
        );
        expect(find.text(line), findsOneWidget);
        expect(find.text(l10n.lanInstall), findsNothing);
        await tester.tap(find.text(l10n.lanCheckAgain));
        verify(() => lan.add(const LanEvent.check())).called(2);
      });

      testWidgets('no room: open, or join with a code, with the name', (
        tester,
      ) async {
        final l10n = await show(tester, ready, locale: locale);
        expect(find.widgetWithText(TextField, 'Ana'), findsOneWidget);
        await tester.tap(find.text(l10n.lanOpen));
        verify(() => lan.add(const LanEvent.open('Ana'))).called(1);
        await tester.enterText(find.byType(TextField).last, ' abc ');
        await tester.tap(find.text(l10n.lanJoin));
        verify(() => lan.add(const LanEvent.join('abc', 'Ana'))).called(1);
      });

      testWidgets('opening', (tester) async {
        final l10n = await show(
          tester,
          ready.copyWith(phase: LanPhase.opening),
          locale: locale,
        );
        expect(find.text(l10n.lanOpening), findsOneWidget);
      });

      testWidgets('the creator: the code, the players, and Leave asks', (
        tester,
      ) async {
        final l10n = await show(
          tester,
          ready.copyWith(
            phase: LanPhase.open,
            room: const LanRoomInfo(
              code: 'abcdef',
              address: '10.78.42.1',
              players: players,
            ),
          ),
          locale: locale,
        );
        expect(find.text('abcdef'), findsOneWidget);
        expect(find.text(l10n.lanCopyCode), findsOneWidget);
        expect(find.text(l10n.lanAddress('10.78.42.1')), findsOneWidget);
        for (final note in [
          l10n.lanPathHost,
          l10n.lanPathDirect,
          l10n.lanPathRelay,
        ]) {
          expect(find.text(note), findsOneWidget);
        }
        expect(find.text('10.78.42.3'), findsOneWidget);
        await tester.tap(find.text(l10n.lanLeave));
        await tester.pumpAndSettle();
        expect(find.text(l10n.lanCloseMessage), findsOneWidget);
        await tester.tap(find.text(l10n.lanClose));
        await tester.pumpAndSettle();
        verify(() => lan.add(const LanEvent.leave())).called(1);
      });

      testWidgets('a member: no code, and Leave without asking', (
        tester,
      ) async {
        final l10n = await show(
          tester,
          ready.copyWith(
            phase: LanPhase.joined,
            room: const LanRoomInfo(address: '10.78.42.2', players: players),
          ),
          locale: locale,
        );
        expect(find.text(l10n.lanCopyCode), findsNothing);
        await tester.tap(find.text(l10n.lanLeave));
        await tester.pump();
        verify(() => lan.add(const LanEvent.leave())).called(1);
      });

      testWidgets('every error in plain words', (tester) async {
        final l10n = lookupAppL10n(Locale(locale));
        final words = {
          LanError.notInstalled: l10n.lanErrorNotInstalled,
          LanError.busy: l10n.lanErrorBusy,
          LanError.badCode: l10n.lanErrorBadCode,
          LanError.wrongCode: l10n.lanErrorWrongCode,
          LanError.full: l10n.lanErrorFull,
          LanError.closed: l10n.lanErrorClosed,
          LanError.relay: l10n.lanErrorRelay,
          LanError.overlap: l10n.lanErrorOverlap,
          LanError.connect: l10n.lanErrorConnect,
          LanError.lost: l10n.lanErrorLost,
          LanError.other: l10n.lanErrorOther('iface: boom'),
        };
        for (final MapEntry(key: error, value: text) in words.entries) {
          await show(
            tester,
            ready.copyWith(error: error, detail: 'iface: boom'),
            locale: locale,
          );
          expect(find.text(text), findsOneWidget, reason: '$error');
        }
      });
    });

    group('windows-rooms WR7 in $locale', () {
      /// Every text on screen, to find what speaks of bottles.
      List<String> texts(WidgetTester tester) => [
        for (final text in tester.widgetList<Text>(find.byType(Text)))
          text.data ?? text.textSpan?.toPlainText() ?? '',
        for (final text in tester.widgetList<SelectableText>(
          find.byType(SelectableText),
        ))
          text.data ?? '',
      ];

      void expectNoBottles(WidgetTester tester) {
        for (final text in texts(tester)) {
          expect(text.toLowerCase(), isNot(contains(RegExp('bottle|botella'))));
        }
      }

      testWidgets('no service: reinstall Bodega, and no Install', (
        tester,
      ) async {
        final l10n = await show(
          tester,
          const LanRoomState(checked: true, reinstall: true),
          locale: locale,
        );
        expect(find.text(l10n.lanIntroWindows), findsOneWidget);
        expect(find.text(l10n.lanIntro), findsNothing);
        expect(find.text(l10n.lanReinstallBody), findsOneWidget);
        expect(find.text(l10n.lanReinstallButton), findsOneWidget);
        expect(find.text(l10n.lanInstall), findsNothing);
        expect(find.text(l10n.lanInstallBody), findsNothing);
        expectNoBottles(tester);
      });

      testWidgets('no room, in a room and an error: no bottles, no Uninstall', (
        tester,
      ) async {
        final windows = ready.copyWith(reinstall: true);
        for (final state in [
          windows,
          windows.copyWith(
            phase: LanPhase.open,
            room: const LanRoomInfo(
              code: 'ABCD-EFGH',
              address: '10.78.42.1',
              players: players,
            ),
          ),
          windows.copyWith(error: LanError.busy),
          windows.copyWith(error: LanError.other, detail: 'iface: boom'),
        ]) {
          final l10n = await show(tester, state, locale: locale);
          expect(find.text(l10n.lanUninstall), findsNothing);
          expectNoBottles(tester);
        }
      });
    });
  }
}
