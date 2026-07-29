import 'package:hive_ce/hive.dart';
import 'package:mobile/core/constants/hive_boxes.dart';
import 'package:mobile/core/utils/hive_json.dart';
import 'package:mobile/features/dashboard/data/models/dashboard_summary_model.dart';

class DashboardLocalDataSource {
  const DashboardLocalDataSource(this._box);

  final Box<dynamic> _box;

  static const _key = 'dashboard_summary';

  DashboardSummaryModel? getCached() {
    final raw = _box.get(_key);
    if (raw == null) return null;
    return DashboardSummaryModel.fromJson(
      normalizeHiveJson(raw) as Map<String, dynamic>,
    );
  }

  Future<void> cache(DashboardSummaryModel model) =>
      _box.put(_key, model.toJson());
}

/// Convenience for `core/di` to open the already-initialized cache box.
Box<dynamic> dashboardCacheBox() => Hive.box<dynamic>(HiveBoxes.cache);
