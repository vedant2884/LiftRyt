import 'package:flutter/foundation.dart';

@immutable
class WeeklyProgressDay {
  const WeeklyProgressDay({required this.date, required this.completed});

  final DateTime date;
  final bool completed;
}
