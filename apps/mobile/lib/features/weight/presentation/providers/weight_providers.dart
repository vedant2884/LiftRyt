import 'package:hive_ce/hive.dart';
import 'package:mobile/core/constants/hive_boxes.dart';
import 'package:mobile/core/di/core_providers.dart';
import 'package:mobile/core/error/result.dart';
import 'package:mobile/features/weight/data/datasources/weight_local_datasource.dart';
import 'package:mobile/features/weight/data/datasources/weight_remote_datasource.dart';
import 'package:mobile/features/weight/data/repositories/weight_repository_impl.dart';
import 'package:mobile/features/weight/domain/entities/weight_summary.dart';
import 'package:mobile/features/weight/domain/repositories/weight_repository.dart';
import 'package:mobile/features/weight/domain/usecases/delete_weight_entry_usecase.dart';
import 'package:mobile/features/weight/domain/usecases/get_weight_summary_usecase.dart';
import 'package:mobile/features/weight/domain/usecases/log_weight_usecase.dart';
import 'package:mobile/features/weight/domain/usecases/set_weight_goal_usecase.dart';
import 'package:mobile/features/weight/domain/usecases/update_weight_entry_usecase.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'weight_providers.g.dart';

@Riverpod(keepAlive: true)
WeightRemoteDataSource weightRemoteDataSource(Ref ref) {
  return WeightRemoteDataSource(ref.watch(dioProvider));
}

@Riverpod(keepAlive: true)
WeightLocalDataSource weightLocalDataSource(Ref ref) {
  return WeightLocalDataSource(Hive.box<dynamic>(HiveBoxes.cache));
}

@Riverpod(keepAlive: true)
WeightRepository weightRepository(Ref ref) {
  return WeightRepositoryImpl(
    ref.watch(weightRemoteDataSourceProvider),
    ref.watch(weightLocalDataSourceProvider),
    ref.watch(networkInfoProvider),
  );
}

@Riverpod(keepAlive: true)
LogWeightUseCase logWeightUseCase(Ref ref) {
  return LogWeightUseCase(ref.watch(weightRepositoryProvider));
}

@Riverpod(keepAlive: true)
GetWeightSummaryUseCase getWeightSummaryUseCase(Ref ref) {
  return GetWeightSummaryUseCase(ref.watch(weightRepositoryProvider));
}

@Riverpod(keepAlive: true)
UpdateWeightEntryUseCase updateWeightEntryUseCase(Ref ref) {
  return UpdateWeightEntryUseCase(ref.watch(weightRepositoryProvider));
}

@Riverpod(keepAlive: true)
DeleteWeightEntryUseCase deleteWeightEntryUseCase(Ref ref) {
  return DeleteWeightEntryUseCase(ref.watch(weightRepositoryProvider));
}

@Riverpod(keepAlive: true)
SetWeightGoalUseCase setWeightGoalUseCase(Ref ref) {
  return SetWeightGoalUseCase(ref.watch(weightRepositoryProvider));
}

/// Powers the Weight History screen and pull-to-refresh.
@riverpod
Future<WeightSummary> weightSummary(Ref ref) async {
  final result = await ref.watch(getWeightSummaryUseCaseProvider).call();
  return result.when(ok: (value) => value, err: (failure) => throw failure);
}

/// Drives the log/edit-weight sheet's submit button. A null `entryId`
/// means log a new reading; non-null means edit an existing one — one
/// controller, one form, both flows, mirroring
/// `SaveCustomExerciseController`.
@Riverpod(keepAlive: true)
class LogWeightController extends _$LogWeightController {
  @override
  FutureOr<void> build() {}

  Future<bool> submit({
    required double weightKg,
    required DateTime loggedAt,
    int? entryId,
  }) async {
    state = const AsyncLoading();
    final result = entryId == null
        ? await ref
              .read(logWeightUseCaseProvider)
              .call(weightKg: weightKg, loggedAt: loggedAt)
        : await ref
              .read(updateWeightEntryUseCaseProvider)
              .call(entryId, weightKg: weightKg, loggedAt: loggedAt);
    if (!ref.mounted) return false;
    return result.when(
      ok: (_) {
        ref.invalidate(weightSummaryProvider);
        state = const AsyncData(null);
        return true;
      },
      err: (failure) {
        state = AsyncError(failure, StackTrace.current);
        return false;
      },
    );
  }
}

/// Drives the swipe-to-delete-with-undo flow on the Weight History list —
/// the actual delete only fires once the undo window (owned by the
/// screen's `Timer`) passes, matching `StartWorkoutScreen`'s pattern.
@Riverpod(keepAlive: true)
class DeleteWeightEntryController extends _$DeleteWeightEntryController {
  @override
  FutureOr<void> build() {}

  Future<void> delete(int entryId) async {
    await ref.read(deleteWeightEntryUseCaseProvider).call(entryId);
    if (!ref.mounted) return;
    ref.invalidate(weightSummaryProvider);
  }
}

/// Drives the goal-weight edit sheet.
@Riverpod(keepAlive: true)
class SetWeightGoalController extends _$SetWeightGoalController {
  @override
  FutureOr<void> build() {}

  Future<bool> save(double? goalWeightKg) async {
    state = const AsyncLoading();
    final result = await ref
        .read(setWeightGoalUseCaseProvider)
        .call(goalWeightKg);
    if (!ref.mounted) return false;
    return result.when(
      ok: (_) {
        ref.invalidate(weightSummaryProvider);
        state = const AsyncData(null);
        return true;
      },
      err: (failure) {
        state = AsyncError(failure, StackTrace.current);
        return false;
      },
    );
  }
}
