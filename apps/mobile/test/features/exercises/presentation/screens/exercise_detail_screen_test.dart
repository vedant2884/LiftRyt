import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/entities/insight_item.dart';
import 'package:mobile/core/error/result.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/features/exercises/domain/entities/exercise.dart';
import 'package:mobile/features/exercises/domain/entities/exercise_intelligence.dart';
import 'package:mobile/features/exercises/domain/entities/exercise_stats.dart';
import 'package:mobile/features/exercises/domain/usecases/get_exercise_detail_usecase.dart';
import 'package:mobile/features/exercises/domain/usecases/update_notes_usecase.dart';
import 'package:mobile/features/exercises/presentation/providers/exercise_providers.dart';
import 'package:mobile/features/exercises/presentation/screens/exercise_detail_screen.dart';
import 'package:mocktail/mocktail.dart';

class MockGetExerciseDetailUseCase extends Mock
    implements GetExerciseDetailUseCase {}

class MockUpdateNotesUseCase extends Mock implements UpdateNotesUseCase {}

const _exercise = Exercise(
  id: 1,
  name: 'Bench Press',
  primaryMuscle: 'Chest',
  equipment: 'Barbell',
  movementType: 'Compound',
  isCustom: false,
  isFavorite: false,
);

final _detailWithIntelligence = ExerciseDetail(
  exercise: _exercise,
  stats: ExerciseStats(
    timesPerformed: 2,
    lastPerformedAt: DateTime(2026, 7, 20),
    personalBest: const PersonalBest(
      weightKg: 90,
      reps: 5,
      estimatedOneRmKg: 105,
    ),
  ),
  notes: 'Elbows tucked',
  intelligence: ExerciseIntelligence(
    lifetimeVolumeKg: 4200,
    averageWeightKg: 82.5,
    averageReps: 6.5,
    averageSetsPerSession: 3,
    trainingFrequencyPerWeek: 1.5,
    firstPerformedAt: DateTime(2026, 6),
    progressTimeline: [
      ProgressPoint(
        performedAt: DateTime(2026, 7, 13),
        workoutId: 10,
        bestWeightKg: 85,
        bestReps: 5,
        estimatedOneRmKg: 99.2,
        sessionVolumeKg: 1200,
      ),
      ProgressPoint(
        performedAt: DateTime(2026, 7, 20),
        workoutId: 11,
        bestWeightKg: 90,
        bestReps: 5,
        estimatedOneRmKg: 105,
        sessionVolumeKg: 1300,
      ),
    ],
    insights: const [
      InsightItem(
        type: 'positive',
        message: 'Estimated 1RM increased 6% over the last 6 weeks',
      ),
    ],
  ),
);

Widget _harness({
  required GetExerciseDetailUseCase getDetail,
  required UpdateNotesUseCase updateNotes,
}) {
  return ProviderScope(
    overrides: [
      getExerciseDetailUseCaseProvider.overrideWithValue(getDetail),
      updateNotesUseCaseProvider.overrideWithValue(updateNotes),
    ],
    child: MaterialApp(
      theme: AppTheme.light,
      home: const ExerciseDetailScreen(exerciseId: 1),
    ),
  );
}

void main() {
  late MockGetExerciseDetailUseCase getDetail;
  late MockUpdateNotesUseCase updateNotes;

  setUp(() {
    getDetail = MockGetExerciseDetailUseCase();
    updateNotes = MockUpdateNotesUseCase();
  });

  testWidgets(
    'renders the intelligence insights, averages, and session history '
    'once the exercise has been performed',
    (tester) async {
      when(
        () => getDetail.call(1),
      ).thenAnswer((_) async => Ok(_detailWithIntelligence));

      await tester.pumpWidget(
        _harness(getDetail: getDetail, updateNotes: updateNotes),
      );
      await tester.pumpAndSettle();

      // Above the fold, no scrolling needed.
      expect(
        find.textContaining('Estimated 1RM increased 6%'),
        findsOneWidget,
      );

      // The averages/sessions/notes sections render further down the
      // scrollable body — the list only builds elements near the
      // viewport, so each deeper assertion scrolls it into view first.
      await tester.scrollUntilVisible(
        find.text('82.5 kg'),
        300,
        scrollable: find.byType(Scrollable),
      );
      expect(find.text('82.5 kg'), findsOneWidget); // average weight

      await tester.scrollUntilVisible(
        find.text('Last 2 Sessions'),
        300,
        scrollable: find.byType(Scrollable),
      );
      expect(find.text('Last 2 Sessions'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Elbows tucked'),
        300,
        scrollable: find.byType(Scrollable),
      );
      expect(find.text('Elbows tucked'), findsOneWidget); // notes prefilled
    },
  );

  testWidgets('editing the note and tapping away saves it', (tester) async {
    when(
      () => getDetail.call(1),
    ).thenAnswer((_) async => Ok(_detailWithIntelligence));
    when(
      () => updateNotes.call(1, notes: any(named: 'notes')),
    ).thenAnswer((_) async => const Ok('New form cue'));

    await tester.pumpWidget(
      _harness(getDetail: getDetail, updateNotes: updateNotes),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.byType(TextField),
      300,
      scrollable: find.byType(Scrollable),
    );
    await tester.enterText(find.byType(TextField), 'New form cue');
    // Tapping a neutral point outside the field triggers onTapOutside.
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();

    verify(() => updateNotes.call(1, notes: 'New form cue')).called(1);
  });
}
