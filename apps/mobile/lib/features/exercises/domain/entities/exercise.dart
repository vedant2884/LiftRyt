import 'package:flutter/foundation.dart';

@immutable
class Exercise {
  const Exercise({
    required this.id,
    required this.name,
    required this.primaryMuscle,
    required this.equipment,
    required this.movementType,
    required this.isCustom,
    required this.isFavorite,
  });

  final int id;
  final String name;
  final String primaryMuscle;
  final String equipment;
  final String movementType;

  /// `true` only for a custom exercise owned by the current user — never a
  /// global (admin-curated) one. Drives the Edit/Archive affordances and
  /// the "yours" badge that disambiguates same-named custom/global entries.
  final bool isCustom;
  final bool isFavorite;

  Exercise copyWith({bool? isFavorite}) {
    return Exercise(
      id: id,
      name: name,
      primaryMuscle: primaryMuscle,
      equipment: equipment,
      movementType: movementType,
      isCustom: isCustom,
      isFavorite: isFavorite ?? this.isFavorite,
    );
  }
}
