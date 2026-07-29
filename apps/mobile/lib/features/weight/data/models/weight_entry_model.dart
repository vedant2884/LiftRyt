import 'package:mobile/features/weight/domain/entities/weight_entry.dart';

class WeightEntryModel {
  const WeightEntryModel({
    required this.id,
    required this.weightKg,
    required this.loggedAt,
  });

  factory WeightEntryModel.fromJson(Map<String, dynamic> json) {
    return WeightEntryModel(
      id: json['id'] as int,
      weightKg: (json['weight_kg'] as num).toDouble(),
      loggedAt: DateTime.parse(json['logged_at'] as String),
    );
  }

  final int id;
  final double weightKg;
  final DateTime loggedAt;

  WeightEntry toEntity() =>
      WeightEntry(id: id, weightKg: weightKg, loggedAt: loggedAt);
}
