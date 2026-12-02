import 'package:bloc_test/bloc_test.dart';
import 'package:bodega/app/bloc/bottle_detail/bottle_detail_bloc.dart';
import 'package:bodega/app/presentation/bottles/widgets/bottle_env_dialog.dart';
import 'package:bodega/app/presentation/bottles/widgets/hidden_apps_dialog.dart';
import 'package:bodega/domain/entities/bottle_detail.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../support/pump.dart';

class _MockBottle extends MockBloc<BottleDetailEvent, BottleDetailState>
    implements BottleDetailBloc {}

void main() {
  testWidgets('EA1 the dialog shows the variables and gives back the text', (
    tester,
  ) async {
    String? saved;
    await tester.pumpWidget(
      wrapApp(
        Builder(
          builder: (context) => TextButton(
            onPressed: () async => saved = await showBottleEnvDialog(context, {
              'A': '1',
              'B': '2',
            }),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('A=1\nB=2'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('bottle env')), 'C=3');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(saved, 'C=3');
  });

  testWidgets('EA5 the removed apps, each with Restore', (tester) async {
    final bloc = _MockBottle();
    whenListen(
      bloc,
      const Stream<BottleDetailState>.empty(),
      initialState: const BottleDetailState(
        isLoading: false,
        detail: BottleDetail(
          name: 'b',
          ready: true,
          backend: 'auto',
          sync: 'msync',
          hiddenApps: [HiddenApp(key: 'steam:9', title: 'Game')],
        ),
      ),
    );
    await tester.pumpWidget(
      wrapApp(
        BlocProvider<BottleDetailBloc>.value(
          value: bloc,
          child: const HiddenAppsDialog(),
        ),
      ),
    );
    expect(find.text('Removed apps'), findsOneWidget);
    expect(find.text('Game'), findsOneWidget);
    await tester.tap(find.text('Restore'));
    verify(() => bloc.add(const BottleDetailEvent.showApp('steam:9')))
        .called(1);
  });
}
