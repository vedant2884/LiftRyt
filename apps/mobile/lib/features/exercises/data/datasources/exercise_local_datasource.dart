import 'package:hive_ce/hive.dart';
import 'package:mobile/core/utils/hive_json.dart';
import 'package:mobile/features/exercises/data/models/exercise_model.dart';

class ExerciseLocalDataSource {
  const ExerciseLocalDataSource(this._box);

  final Box<dynamic> _box;

  static const _key = 'exercises';

  List<ExerciseModel>? getCached() {
    final raw = _box.get(_key) as List<dynamic>?;
    if (raw == null) return null;
    return raw
        .map(
          (json) => ExerciseModel.fromJson(
            normalizeHiveJson(json) as Map<String, dynamic>,
          ),
        )
        .toList();
  }

  Future<void> cache(List<ExerciseModel> exercises) {
    return _box.put(_key, exercises.map((e) => e.toJson()).toList());
  }

  /// Called after any mutation (create/update/archive/favorite toggle) so
  /// the next search re-fetches fresh data instead of serving a stale
  /// list — simpler and safer than trying to patch the cached list
  /// in place for every mutation shape.
  Future<void> clear() => _box.delete(_key);

  static String _detailKey(int exerciseId) => 'exercise_detail_$exerciseId';

  /// The raw `GET /exercises/{id}` response, cached per exercise so
  /// Exercise Detail (including its Exercise Intelligence section) can
  /// still render — slightly stale — when offline, matching every other
  /// read-heavy screen in the app.
  Map<String, dynamic>? getCachedDetail(int exerciseId) {
    final raw = _box.get(_detailKey(exerciseId));
    if (raw == null) return null;
    return normalizeHiveJson(raw) as Map<String, dynamic>;
  }

  Future<void> cacheDetail(int exerciseId, Map<String, dynamic> json) {
    return _box.put(_detailKey(exerciseId), json);
  }

  Future<void> clearDetail(int exerciseId) =>
      _box.delete(_detailKey(exerciseId));
}
