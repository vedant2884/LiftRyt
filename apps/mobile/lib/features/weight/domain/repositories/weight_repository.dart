import 'package:mobile/core/error/result.dart';
import 'package:mobile/features/weight/domain/entities/weight_entry.dart';
import 'package:mobile/features/weight/domain/entities/weight_summary.dart';

abstract interface class WeightRepository {
  /// Requires connectivity — a `NetworkFailure` rather than silently
  /// failing when offline. Every write in this feature (log/edit/delete/
  /// goal) shares this online-only shape; it's a low-frequency feature
  /// where the complexity of an offline write queue isn't justified yet.
  Future<Result<WeightEntry>> logWeight({
    required double weightKg,
    required DateTime loggedAt,
  });

  /// Fetch-cache-fallback, matching `InsightsRepositoryImpl` — a slightly
  /// stale weight history is far better than a blank screen offline.
  Future<Result<WeightSummary>> getSummary();

  Future<Result<WeightEntry>> updateEntry(
    int entryId, {
    required double weightKg,
    required DateTime loggedAt,
  });

  Future<Result<void>> deleteEntry(int entryId);

  /// `null` clears the goal.
  Future<Result<double?>> setGoal(double? goalWeightKg);
}
