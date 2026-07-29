import 'package:hive_ce/hive.dart';
import 'package:mobile/core/utils/hive_json.dart';
import 'package:mobile/features/workout/data/models/active_workout_session_model.dart';

class PendingWorkoutLocalDataSource {
  const PendingWorkoutLocalDataSource(this._box);

  final Box<dynamic> _box;

  static const _key = 'pending';

  List<ActiveWorkoutSessionModel> getAll() {
    final raw = _box.get(_key) as List<dynamic>?;
    if (raw == null) return const [];
    return raw
        .map(
          (json) => ActiveWorkoutSessionModel.fromJson(
            normalizeHiveJson(json) as Map<String, dynamic>,
          ),
        )
        .toList();
  }

  Future<void> replaceAll(List<ActiveWorkoutSessionModel> sessions) {
    return _box.put(_key, sessions.map((s) => s.toJson()).toList());
  }

  Future<void> add(ActiveWorkoutSessionModel session) async {
    final current = getAll();
    await replaceAll([...current, session]);
  }
}
