import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/core/widgets/liftryt/liftryt_card.dart';

Widget _harness(Widget child) {
  return MaterialApp(
    theme: AppTheme.light,
    home: Scaffold(body: child),
  );
}

void main() {
  testWidgets('renders its child', (tester) async {
    await tester.pumpWidget(
      _harness(const LiftRytCard(child: Text('Card content'))),
    );

    expect(find.text('Card content'), findsOneWidget);
  });

  testWidgets('tap fires onTap when set', (tester) async {
    var tapped = false;
    await tester.pumpWidget(
      _harness(
        LiftRytCard(
          onTap: () => tapped = true,
          child: const Text('Tap me'),
        ),
      ),
    );

    await tester.tap(find.text('Tap me'));
    await tester.pump();

    expect(tapped, isTrue);
  });

  testWidgets('has no tap behavior when onTap is null', (tester) async {
    await tester.pumpWidget(
      _harness(const LiftRytCard(child: Text('Static'))),
    );

    expect(find.byType(InkWell), findsNothing);
  });
}
