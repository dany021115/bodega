import 'package:bodega/device/helpers/app_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toastification/toastification.dart';

import '../support/pump.dart';

void main() {
  // F-25: at the top right, a toast covered the bottle panel's name and state.
  testWidgets('a toast shows at the bottom right', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1150, 800);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ToastificationWrapper(
        child: wrapApp(
          Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => AppToast.info(context, 'Added'),
                child: const Text('show'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('show'));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    final toast = tester.getCenter(find.text('Added'));
    expect(toast.dy, greaterThan(400));
    expect(toast.dx, greaterThan(575));
    // It closes by itself.
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(find.text('Added'), findsNothing);
  });
}
