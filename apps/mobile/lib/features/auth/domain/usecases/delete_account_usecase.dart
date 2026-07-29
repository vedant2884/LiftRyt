import 'package:mobile/core/error/result.dart';
import 'package:mobile/features/auth/domain/repositories/user_profile_repository.dart';

class DeleteAccountUseCase {
  const DeleteAccountUseCase(this._repository);

  final UserProfileRepository _repository;

  Future<Result<void>> call() => _repository.deleteAccount();
}
