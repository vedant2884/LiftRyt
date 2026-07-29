import 'package:flutter/foundation.dart';

@immutable
class TodayWorkout {
  const TodayWorkout({
    required this.id,
    required this.name,
    required this.performedAt,
  });

  final int id;
  final String name;
  final DateTime performedAt;
}
