import 'package:mobile/core/error/result.dart';
import 'package:mobile/features/auth/domain/entities/user_profile.dart';

abstract interface class UserProfileRepository {
  Future<Result<UserProfile>> getProfile();

  Future<Result<UserProfile>> updateUnitPreference(String unitPreference);

  Future<Result<UserProfile>> uploadAvatar(String filePath);

  Future<Result<UserProfile>> deleteAvatar();

  /// The full data export, ready to hand to the OS share sheet.
  Future<Result<String>> exportData();

  /// Permanently deletes the account and everything associated with it —
  /// online-only, and deliberately not offline-queueable: a delete that
  /// silently "succeeds" locally while offline and then fails once synced
  /// would be actively misleading for a destructive action like this one.
  Future<Result<void>> deleteAccount();
}
