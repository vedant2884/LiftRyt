import 'package:flutter/foundation.dart';

/// The backend-synced profile record — distinct from `AppUser`, which is
/// the Firebase identity used for route-gating. This is what
/// `GET /api/v1/auth/me` returns once the backend has auto-created/synced
/// the row, mapped from the wire format by `UserProfileModel.toEntity()`.
/// No Hive persistence — always fetched fresh once signed in.
@immutable
class UserProfile {
  const UserProfile({
    required this.id,
    required this.email,
    required this.displayName,
    required this.avatarUrl,
    required this.unitPreference,
    required this.createdAt,
  });

  final int id;
  final String email;
  final String? displayName;

  /// Either an absolute URL (the Google-synced photo) or a path relative
  /// to the API's origin (a custom upload, e.g. `/uploads/avatars/3.jpg`)
  /// — see `resolveAvatarUrl` for turning this into something an
  /// `Image` widget can load directly.
  final String? avatarUrl;

  /// Raw `'kg'`/`'lb'` from the API — see `WeightUnit.fromApiValue` for
  /// turning this into the typed enum the rest of the app uses.
  final String unitPreference;
  final DateTime createdAt;
}
