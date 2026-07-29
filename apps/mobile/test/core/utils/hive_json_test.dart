import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/utils/hive_json.dart';

void main() {
  test('deep-converts nested maps and lists to proper JSON types', () {
    // Mimics what Hive actually returns: only the outer container is a
    // real Map, everything nested is Map<dynamic, dynamic> — casting the
    // outer value alone (`Map<String, dynamic>.from(raw as Map)`) leaves
    // these nested maps broken, which is exactly the bug this guards.
    final raw = {
      'today_workout': <dynamic, dynamic>{'id': 1, 'name': 'Push Day'},
      'weekly_progress': <dynamic>[
        <dynamic, dynamic>{'date': '2026-07-01', 'completed': true},
      ],
    };

    final result = normalizeHiveJson(raw) as Map<String, dynamic>;

    final today = result['today_workout'];
    expect(today, isA<Map<String, dynamic>>());
    expect((today as Map<String, dynamic>)['name'], 'Push Day');

    final weekly = result['weekly_progress'] as List<dynamic>;
    expect(weekly.single, isA<Map<String, dynamic>>());
  });

  test('leaves primitives and null untouched', () {
    expect(normalizeHiveJson(5), 5);
    expect(normalizeHiveJson('x'), 'x');
    expect(normalizeHiveJson(null), isNull);
  });
}
