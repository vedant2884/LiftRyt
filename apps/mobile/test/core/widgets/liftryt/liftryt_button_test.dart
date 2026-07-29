import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/core/widgets/liftryt/liftryt_button.dart';

Widget _harness(Widget child) {
  return MaterialApp(
    theme: AppTheme.light,
    home: Scaffold(body: child),
  );
}

void main() {
  testWidgets('tap fires onPressed', (tester) async {
    var tapped = false;
    await tester.pumpWidget(
      _harness(
        LiftRytButton(
          onPressed: () => tapped = true,
          child: const Text('Go'),
        ),
      ),
    );

    await tester.tap(find.text('Go'));
    await tester.pump();

    expect(tapped, isTrue);
  });

  testWidgets('loading disables the button and shows a spinner instead '
      'of its child', (tester) async {
    var tapped = false;
    await tester.pumpWidget(
      _harness(
        LiftRytButton(
          loading: true,
          onPressed: () => tapped = true,
          child: const Text('Go'),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Go'), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await tester.tap(find.byType(LiftRytButton), warnIfMissed: false);
    await tester.pump();
    expect(tapped, isFalse);
  });

  testWidgets('fullWidth stretches the button to its parent width', (
    tester,
  ) async {
    await tester.pumpWidget(
      _harness(
        LiftRytButton(
          fullWidth: true,
          onPressed: () {},
          child: const Text('Go'),
        ),
      ),
    );
    await tester.pump();

    final buttonSize = tester.getSize(find.byType(ElevatedButton));
    final scaffoldSize = tester.getSize(find.byType(Scaffold));
    expect(buttonSize.width, scaffoldSize.width);
  });

  testWidgets('a null onPressed renders a disabled button', (tester) async {
    await tester.pumpWidget(
      _harness(const LiftRytButton(onPressed: null, child: Text('Go'))),
    );
    await tester.pump();

    final button = tester.widget<ElevatedButton>(find.byType(ElevatedButton));
    expect(button.onPressed, isNull);
  });
}
