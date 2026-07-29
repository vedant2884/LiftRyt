import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/core/widgets/liftryt/liftryt_loading_indicator.dart';

Widget _harness(Widget child, {required bool reduceMotion}) {
  return MediaQuery(
    data: MediaQueryData(disableAnimations: reduceMotion),
    child: MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(body: child),
    ),
  );
}

void main() {
  testWidgets('rotates continuously when motion is enabled', (tester) async {
    await tester.pumpWidget(
      _harness(
        const LiftRytLoadingIndicator(fadeIn: false),
        reduceMotion: false,
      ),
    );
    await tester.pump();

    final rotationFinder = find.descendant(
      of: find.byType(LiftRytLoadingIndicator),
      matching: find.byType(RotationTransition),
    );
    expect(rotationFinder, findsOneWidget);
    final rotation = tester.widget<RotationTransition>(rotationFinder);
    expect(rotation.turns.status, AnimationStatus.forward);
  });

  testWidgets('freezes as a static plate when reduce-motion is on', (
    tester,
  ) async {
    await tester.pumpWidget(
      _harness(
        const LiftRytLoadingIndicator(fadeIn: false),
        reduceMotion: true,
      ),
    );
    await tester.pump();

    expect(
      find.descendant(
        of: find.byType(LiftRytLoadingIndicator),
        matching: find.byType(RotationTransition),
      ),
      findsNothing,
    );
    expect(
      find.descendant(
        of: find.byType(LiftRytLoadingIndicator),
        matching: find.byType(CustomPaint),
      ),
      findsWidgets,
    );
  });

  testWidgets('shows the optional label', (tester) async {
    await tester.pumpWidget(
      _harness(
        const LiftRytLoadingIndicator(label: "Loading Today's Training"),
        reduceMotion: true,
      ),
    );
    await tester.pump();

    expect(find.text("Loading Today's Training"), findsOneWidget);
  });
}
