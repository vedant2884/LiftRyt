import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:mobile/core/error/failures.dart';
import 'package:mobile/core/error/result.dart';
import 'package:mobile/features/auth/data/datasources/auth_remote_datasource.dart';
import 'package:mobile/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:mobile/features/auth/domain/entities/app_user.dart';
import 'package:mocktail/mocktail.dart';

class MockAuthRemoteDataSource extends Mock implements AuthRemoteDataSource {}

class MockFirebaseUser extends Mock implements fb.User {}

void main() {
  late MockAuthRemoteDataSource dataSource;
  late AuthRepositoryImpl repository;

  setUp(() {
    dataSource = MockAuthRemoteDataSource();
    repository = AuthRepositoryImpl(dataSource);
  });

  group('signInWithGoogle', () {
    test('maps a successful sign-in to Ok(AppUser)', () async {
      final user = MockFirebaseUser();
      when(() => user.uid).thenReturn('uid-1');
      when(() => user.email).thenReturn('athlete@example.com');
      when(() => user.displayName).thenReturn('Athlete');
      when(() => user.photoURL).thenReturn(null);
      when(() => dataSource.signInWithGoogle()).thenAnswer((_) async => user);

      final result = await repository.signInWithGoogle();

      expect(result, isA<Ok<AppUser>>());
      result.when(
        ok: (value) {
          expect(value.uid, 'uid-1');
          expect(value.email, 'athlete@example.com');
        },
        err: (_) => fail('expected Ok'),
      );
    });

    test('maps a cancelled Google sign-in to AuthCancelledFailure', () async {
      when(
        () => dataSource.signInWithGoogle(),
      ).thenThrow(
        const GoogleSignInException(code: GoogleSignInExceptionCode.canceled),
      );

      final result = await repository.signInWithGoogle();

      result.when(
        ok: (_) => fail('expected Err'),
        err: (failure) => expect(failure, isA<AuthCancelledFailure>()),
      );
    });

    test('maps other Google sign-in failures to ServerFailure', () async {
      when(() => dataSource.signInWithGoogle()).thenThrow(
        const GoogleSignInException(
          code: GoogleSignInExceptionCode.unknownError,
          description: 'boom',
        ),
      );

      final result = await repository.signInWithGoogle();

      result.when(
        ok: (_) => fail('expected Err'),
        err: (failure) => expect(failure, isA<ServerFailure>()),
      );
    });
  });

  group('signOut', () {
    test('returns Ok on success', () async {
      when(() => dataSource.signOut()).thenAnswer((_) async {});

      final result = await repository.signOut();

      expect(result, isA<Ok<void>>());
    });
  });
}
