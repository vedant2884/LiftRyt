import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:google_sign_in/google_sign_in.dart';
import 'package:mobile/core/error/failures.dart';
import 'package:mobile/core/error/result.dart';
import 'package:mobile/features/auth/data/datasources/auth_remote_datasource.dart';
import 'package:mobile/features/auth/domain/entities/app_user.dart';
import 'package:mobile/features/auth/domain/repositories/auth_repository.dart';

/// No local (Hive) caching here, unlike a typical offline-first feature —
/// Firebase Auth already persists the session natively, so there's no
/// `data/models/` for this feature: `_toEntity` below is the only mapping
/// needed, straight from the Firebase SDK type to the domain entity.
class AuthRepositoryImpl implements AuthRepository {
  const AuthRepositoryImpl(this._remoteDataSource);

  final AuthRemoteDataSource _remoteDataSource;

  @override
  Stream<AppUser?> get authStateChanges =>
      _remoteDataSource.authStateChanges.map(_toEntityOrNull);

  @override
  AppUser? get currentUser => _toEntityOrNull(_remoteDataSource.currentUser);

  @override
  Future<Result<AppUser>> signInWithGoogle() async {
    try {
      final user = await _remoteDataSource.signInWithGoogle();
      return Ok(_toEntity(user));
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        return const Err(AuthCancelledFailure());
      }
      return Err(ServerFailure(e.description ?? 'Google sign-in failed'));
    } on fb.FirebaseAuthException catch (e) {
      return Err(ServerFailure(e.message ?? 'Authentication failed'));
    } on Object catch (_) {
      return const Err(UnexpectedFailure());
    }
  }

  @override
  Future<Result<void>> signOut() async {
    try {
      await _remoteDataSource.signOut();
      return const Ok(null);
    } on Object catch (_) {
      return const Err(UnexpectedFailure('Could not sign out'));
    }
  }

  AppUser? _toEntityOrNull(fb.User? user) =>
      user == null ? null : _toEntity(user);

  AppUser _toEntity(fb.User user) => AppUser(
    uid: user.uid,
    email: user.email ?? '',
    displayName: user.displayName,
    photoUrl: user.photoURL,
  );
}
