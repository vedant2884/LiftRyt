import 'package:hive_ce/hive.dart';
import 'package:mobile/core/utils/hive_json.dart';
import 'package:mobile/features/weight/data/models/weight_summary_model.dart';

class WeightLocalDataSource {
  const WeightLocalDataSource(this._box);

  final Box<dynamic> _box;

  static const _key = 'weight_summary';

  WeightSummaryModel? getCached() {
    final raw = _box.get(_key);
    if (raw == null) return null;
    return WeightSummaryModel.fromJson(
      normalizeHiveJson(raw) as Map<String, dynamic>,
    );
  }

  Future<void> cache(WeightSummaryModel model) =>
      _box.put(_key, model.toJson());
}
