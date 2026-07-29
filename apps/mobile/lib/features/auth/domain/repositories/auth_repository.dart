import 'package:mobile/core/error/result.dart';
import 'package:mobile/features/auth/domain/entities/app_user.dart';

abstract interface class AuthRepository {
  /// Emits the current user on every sign-in/sign-out — Firebase persists
  /// the session natively, so this also drives "stay signed in" on restart.
  Stream<AppUser?> get authStateChanges;

  AppUser? get currentUser;

  Future<Result<AppUser>> signInWithGoogle();

  Future<Result<void>> signOut();
}
