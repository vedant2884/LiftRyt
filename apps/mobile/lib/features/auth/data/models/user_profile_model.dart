import 'package:mobile/features/auth/domain/entities/user_profile.dart';

/// The JSON DTO for `GET /api/v1/auth/me` — parses the wire format only;
/// `toEntity()` is the one place it becomes the domain `UserProfile` the
/// rest of the app (usecases, providers, screens) actually depends on.
class UserProfileModel {
  const UserProfileModel({
    required this.id,
    required this.email,
    required this.displayName,
    required this.avatarUrl,
    required this.unitPreference,
    required this.createdAt,
  });

  factory UserProfileModel.fromJson(Map<String, dynamic> json) {
    return UserProfileModel(
      id: json['id'] as int,
      email: json['email'] as String,
      displayName: json['display_name'] as String?,
      avatarUrl: json['avatar_url'] as String?,
      unitPreference: json['unit_preference'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  final int id;
  final String email;
  final String? displayName;
  final String? avatarUrl;
  final String unitPreference;
  final DateTime createdAt;

  UserProfile toEntity() => UserProfile(
    id: id,
    email: email,
    displayName: displayName,
    avatarUrl: avatarUrl,
    unitPreference: unitPreference,
    createdAt: createdAt,
  );
}
