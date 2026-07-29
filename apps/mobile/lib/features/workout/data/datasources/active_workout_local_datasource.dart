import 'package:hive_ce/hive.dart';
import 'package:mobile/core/utils/hive_json.dart';
import 'package:mobile/features/workout/data/models/active_workout_session_model.dart';

class ActiveWorkoutLocalDataSource {
  const ActiveWorkoutLocalDataSource(this._box);

  final Box<dynamic> _box;

  static const _key = 'session';

  ActiveWorkoutSessionModel? get() {
    final raw = _box.get(_key);
    if (raw == null) return null;
    return ActiveWorkoutSessionModel.fromJson(
      normalizeHiveJson(raw) as Map<String, dynamic>,
    );
  }

  Future<void> put(ActiveWorkoutSessionModel model) =>
      _box.put(_key, model.toJson());

  Future<void> clear() => _box.delete(_key);
}
