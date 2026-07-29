import 'package:mobile/core/error/result.dart';
import 'package:mobile/features/auth/domain/entities/user_profile.dart';
import 'package:mobile/features/auth/domain/repositories/user_profile_repository.dart';

class DeleteAvatarUseCase {
  const DeleteAvatarUseCase(this._repository);

  final UserProfileRepository _repository;

  Future<Result<UserProfile>> call() => _repository.deleteAvatar();
}
