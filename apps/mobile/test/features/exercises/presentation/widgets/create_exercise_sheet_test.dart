import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/error/failures.dart';
import 'package:mobile/core/error/result.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/features/exercises/domain/entities/exercise.dart';
import 'package:mobile/features/exercises/domain/usecases/create_custom_exercise_usecase.dart';
import 'package:mobile/features/exercises/presentation/providers/exercise_providers.dart';
import 'package:mobile/features/exercises/presentation/widgets/create_exercise_sheet.dart';
import 'package:mocktail/mocktail.dart';

class MockCreateCustomExerciseUseCase extends Mock
    implements CreateCustomExerciseUseCase {}

const _created = Exercise(
  id: 5,
  name: 'My Cable Curl',
  primaryMuscle: 'Biceps',
  equipment: 'Cable',
  movementType: 'Isolation',
  isCustom: true,
  isFavorite: false,
);

class _HarnessResult {
  Exercise? value;
}

Widget _harness(CreateCustomExerciseUseCase useCase, _HarnessResult result) {
  return ProviderScope(
    overrides: [createCustomExerciseUseCaseProvider.overrideWithValue(useCase)],
    child: MaterialApp(
      theme: AppTheme.light,
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: ElevatedButton(
              onPressed: () async {
                result.value = await showModalBottomSheet<Exercise>(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => const CreateExerciseSheet(),
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  late MockCreateCustomExerciseUseCase useCase;
  late _HarnessResult result;

  setUp(() {
    useCase = MockCreateCustomExerciseUseCase();
    result = _HarnessResult();
  });

  testWidgets('the Create button stays disabled until every field is set', (
    tester,
  ) async {
    await tester.pumpWidget(_harness(useCase, result));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    final createButton = tester.widget<ElevatedButton>(
      find.widgetWithText(ElevatedButton, 'Create Exercise'),
    );
    expect(createButton.onPressed, isNull);
    verifyNever(
      () => useCase.call(
        name: any(named: 'name'),
        primaryMuscle: any(named: 'primaryMuscle'),
        equipment: any(named: 'equipment'),
        movementType: any(named: 'movementType'),
      ),
    );
  });

  testWidgets(
    'filling every field and submitting calls the usecase and closes with '
    'the created exercise',
    (tester) async {
      when(
        () => useCase.call(
          name: any(named: 'name'),
          primaryMuscle: any(named: 'primaryMuscle'),
          equipment: any(named: 'equipment'),
          movementType: any(named: 'movementType'),
        ),
      ).thenAnswer((_) async => const Ok(_created));

      await tester.pumpWidget(_harness(useCase, result));
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextFormField), 'My Cable Curl');
      await tester.tap(find.widgetWithText(ChoiceChip, 'Biceps'));
      await tester.tap(find.widgetWithText(ChoiceChip, 'Cable'));
      await tester.tap(find.widgetWithText(ChoiceChip, 'Isolation'));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(ElevatedButton, 'Create Exercise'));
      await tester.pumpAndSettle();

      verify(
        () => useCase.call(
          name: 'My Cable Curl',
          primaryMuscle: 'Biceps',
          equipment: 'Cable',
          movementType: 'Isolation',
        ),
      ).called(1);
      expect(result.value, _created);
    },
  );

  testWidgets('a name collision shows the conflict message inline', (
    tester,
  ) async {
    when(
      () => useCase.call(
        name: any(named: 'name'),
        primaryMuscle: any(named: 'primaryMuscle'),
        equipment: any(named: 'equipment'),
        movementType: any(named: 'movementType'),
      ),
    ).thenAnswer(
      (_) async => const Err(
        ConflictFailure('You already have an exercise with this name'),
      ),
    );

    await tester.pumpWidget(_harness(useCase, result));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField), 'Bench Press');
    await tester.tap(find.widgetWithText(ChoiceChip, 'Chest'));
    await tester.tap(find.widgetWithText(ChoiceChip, 'Barbell'));
    await tester.tap(find.widgetWithText(ChoiceChip, 'Compound'));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(ElevatedButton, 'Create Exercise'));
    await tester.pumpAndSettle();

    expect(
      find.text('You already have an exercise with this name'),
      findsOneWidget,
    );
    expect(result.value, isNull);
  });
}
