import 'package:bloc_test/bloc_test.dart';
import 'package:bodega/app/bloc/update/update_bloc.dart';
import 'package:bodega/app/presentation/backends/widgets/updates_row.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../support/pump.dart';

class _MockUpdate extends MockBloc<UpdateEvent, UpdateState>
    implements UpdateBloc {}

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
}
