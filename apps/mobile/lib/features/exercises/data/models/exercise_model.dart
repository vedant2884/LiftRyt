import 'package:mobile/features/exercises/domain/entities/exercise.dart';

class ExerciseModel {
  const ExerciseModel({
    required this.id,
    required this.name,
    required this.primaryMuscle,
    required this.equipment,
    required this.movementType,
    required this.isCustom,
    required this.isFavorite,
  });

  factory ExerciseModel.fromJson(Map<String, dynamic> json) {
    return ExerciseModel(
      id: json['id'] as int,
      name: json['name'] as String,
      primaryMuscle: json['primary_muscle'] as String,
      equipment: json['equipment'] as String,
      movementType: json['movement_type'] as String,
      isCustom: json['is_custom'] as bool,
      isFavorite: json['is_favorite'] as bool,
    );
  }

  final int id;
  final String name;
  final String primaryMuscle;
  final String equipment;
  final String movementType;
  final bool isCustom;
  final bool isFavorite;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'primary_muscle': primaryMuscle,
    'equipment': equipment,
    'movement_type': movementType,
    'is_custom': isCustom,
    'is_favorite': isFavorite,
  };

  Exercise toEntity() => Exercise(
    id: id,
    name: name,
    primaryMuscle: primaryMuscle,
    equipment: equipment,
    movementType: movementType,
    isCustom: isCustom,
    isFavorite: isFavorite,
  );
}
