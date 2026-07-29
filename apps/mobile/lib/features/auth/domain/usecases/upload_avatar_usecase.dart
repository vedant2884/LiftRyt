import 'package:mobile/core/error/result.dart';
import 'package:mobile/features/auth/domain/entities/user_profile.dart';
import 'package:mobile/features/auth/domain/repositories/user_profile_repository.dart';

class UploadAvatarUseCase {
  const UploadAvatarUseCase(this._repository);

  final UserProfileRepository _repository;

  Future<Result<UserProfile>> call(String filePath) =>
      _repository.uploadAvatar(filePath);
}
