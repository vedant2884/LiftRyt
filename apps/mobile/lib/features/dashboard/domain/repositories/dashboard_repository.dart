import 'package:mobile/core/error/result.dart';
import 'package:mobile/features/dashboard/domain/entities/dashboard_summary.dart';

abstract interface class DashboardRepository {
  /// Offline-first: fetches and caches when online; serves the last cached
  /// summary when offline (or when a fetch fails). Returns [Err] only when
  /// there is no cached data to fall back to.
  Future<Result<DashboardSummary>> getDashboard();
}
