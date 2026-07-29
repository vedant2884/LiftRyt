import 'package:mobile/core/error/result.dart';
import 'package:mobile/features/auth/domain/repositories/user_profile_repository.dart';

class ExportUserDataUseCase {
  const ExportUserDataUseCase(this._repository);

  final UserProfileRepository _repository;

  Future<Result<String>> call() => _repository.exportData();
}
