import 'package:flutter/foundation.dart';

@immutable
class WeightEntry {
  const WeightEntry({
    required this.id,
    required this.weightKg,
    required this.loggedAt,
  });

  final int id;
  final double weightKg;
  final DateTime loggedAt;
}
