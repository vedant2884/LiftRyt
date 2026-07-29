import 'package:hive_ce/hive.dart';
import 'package:mobile/core/utils/hive_json.dart';
import 'package:mobile/features/insights/data/models/insights_summary_model.dart';

class InsightsLocalDataSource {
  const InsightsLocalDataSource(this._box);

  final Box<dynamic> _box;

  static const _key = 'insights_summary';

  InsightsSummaryModel? getCached() {
    final raw = _box.get(_key);
    if (raw == null) return null;
    return InsightsSummaryModel.fromJson(
      normalizeHiveJson(raw) as Map<String, dynamic>,
    );
  }

  Future<void> cache(InsightsSummaryModel model) =>
      _box.put(_key, model.toJson());
}
