import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/core/widgets/liftryt/liftryt_empty_state.dart';

Widget _harness(Widget child) {
  return MaterialApp(
    theme: AppTheme.light,
    home: Scaffold(body: child),
  );
}

void main() {
  testWidgets('renders icon, title, subtitle, and action', (tester) async {
    await tester.pumpWidget(
      _harness(
        LiftRytEmptyState(
          icon: Icons.event_note_outlined,
          title: 'No training plans yet',
          subtitle: 'Build your own week.',
          action: ElevatedButton(
            onPressed: () {},
            child: const Text('Create'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.event_note_outlined), findsOneWidget);
    expect(find.text('No training plans yet'), findsOneWidget);
    expect(find.text('Build your own week.'), findsOneWidget);
    expect(find.widgetWithText(ElevatedButton, 'Create'), findsOneWidget);
  });

  testWidgets('renders with only a required title', (tester) async {
    await tester.pumpWidget(
      _harness(const LiftRytEmptyState(title: 'Nothing here')),
    );
    await tester.pumpAndSettle();

    expect(find.text('Nothing here'), findsOneWidget);
    expect(find.byType(Icon), findsNothing);
  });

  testWidgets('compact variant left-aligns its content', (tester) async {
    await tester.pumpWidget(
      _harness(
        const LiftRytEmptyState(
          title: 'No weight logged yet',
          compact: true,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final column = tester.widget<Column>(find.byType(Column));
    expect(column.crossAxisAlignment, CrossAxisAlignment.start);
  });
}
