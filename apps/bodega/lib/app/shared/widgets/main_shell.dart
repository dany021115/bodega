import 'package:bodega/app/shared/widgets/shell_state.dart';
import 'package:bodega/app/shared/widgets/side_bar.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:responsive_framework/responsive_framework.dart';

class MainShell extends StatelessWidget {
  final Widget child;

  const MainShell({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final expanded = ResponsiveBreakpoints.of(context).largerOrEqualTo(DESKTOP);

    return Scaffold(
      body: ValueListenableBuilder(
        valueListenable: sideBarHidden,
        builder: (context, hidden, _) => Row(
          children: [
            if (!hidden)
              SideBar(
                location: GoRouterState.of(context).matchedLocation,
                expanded: expanded,
              ),
            Expanded(
              key: const ValueKey('section'),
              // Below the part of the title bar that moves the window (AD7).
              child: Padding(
                padding: EdgeInsets.only(
                  top:
                      !hidden &&
                          Theme.of(context).platform == TargetPlatform.macOS
                      ? 12
                      : 0,
                ),
                child: child,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
