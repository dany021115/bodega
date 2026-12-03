import 'dart:ui' show CheckedState, Tristate;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// KA2: every control a user can tap can be found, named and pressed with
/// VoiceOver:
/// - it has a label, which is the name macOS reads. A tooltip alone does not
///   count, unlike `labeledTapTargetGuideline`;
/// - it has a role (button, link, switch, checkbox, slider). Without one,
///   macOS shows it as static text, which VoiceOver does not press;
/// - and an enabled button has the tap. A label over a child that drops the
///   child's semantics must carry the tap itself.
///
/// Text fields are named by their own label or hint, so they are left to it,
/// and a node merged into its parent is read and pressed as part of it.
void expectNamedTapTargets(WidgetTester tester, [String where = '']) {
  final problems = <String>[];
  void visit(SemanticsNode node) {
    final data = node.getSemanticsData();
    final flags = data.flagsCollection;
    final tap = data.hasAction(SemanticsAction.tap);
    final role =
        flags.isButton ||
        flags.isLink ||
        flags.isSlider ||
        flags.isChecked != CheckedState.none ||
        flags.isToggled != Tristate.none;
    final problem = node.isMergedIntoParent || flags.isTextField
        ? null
        : tap && data.label.trim().isEmpty
        ? 'no label'
        : tap && !role
        ? 'no role, so macOS shows it as text'
        : flags.isButton && !tap && flags.isEnabled != Tristate.isFalse
        ? 'a button without the tap'
        : null;
    if (problem != null) {
      problems.add(
        '$problem: ${node.rect} label="${data.label}" '
        'tooltip="${data.tooltip}" value="${data.value}" '
        'under "${node.parent?.getSemanticsData().label}"\n'
        '${node.toStringDeep()}',
      );
    }
    node.visitChildren((child) {
      visit(child);
      return true;
    });
  }

  for (final view in tester.binding.renderViews) {
    if (view.owner?.semanticsOwner?.rootSemanticsNode case final root?) {
      visit(root);
    }
  }
  expect(
    problems,
    isEmpty,
    reason: 'controls VoiceOver cannot use $where:\n${problems.join('\n')}',
  );
}
