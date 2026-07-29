import 'package:firebase_core/firebase_core.dart';
import 'package:mobile/core/di/core_providers.dart';
import 'package:mobile/core/error/failures.dart';
import 'package:mobile/core/error/result.dart';
import 'package:mobile/core/utils/weight_units.dart';
import 'package:mobile/features/auth/data/datasources/auth_api_datasource.dart';
import 'package:mobile/features/auth/data/datasources/auth_remote_datasource.dart';
import 'package:mobile/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:mobile/features/auth/data/repositories/user_profile_repository_impl.dart';
import 'package:mobile/features/auth/domain/entities/app_user.dart';
import 'package:mobile/features/auth/domain/entities/user_profile.dart';
import 'package:mobile/features/auth/domain/repositories/auth_repository.dart';
import 'package:mobile/features/auth/domain/repositories/user_profile_repository.dart';
import 'package:mobile/features/auth/domain/usecases/delete_account_usecase.dart';
import 'package:mobile/features/auth/domain/usecases/delete_avatar_usecase.dart';
import 'package:mobile/features/auth/domain/usecases/export_user_data_usecase.dart';
import 'package:mobile/features/auth/domain/usecases/get_profile_usecase.dart';
import 'package:mobile/features/auth/domain/usecases/sign_in_with_google_usecase.dart';
import 'package:mobile/features/auth/domain/usecases/sign_out_usecase.dart';
import 'package:mobile/features/auth/domain/usecases/update_unit_preference_usecase.dart';
import 'package:mobile/features/auth/domain/usecases/upload_avatar_usecase.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'auth_providers.g.dart';

@Riverpod(keepAlive: true)
AuthRemoteDataSource authRemoteDataSource(Ref ref) {
  return AuthRemoteDataSource(
    googleSignIn: ref.watch(googleSignInProvider),
    firebaseAuth: ref.watch(firebaseAuthProvider),
  );
}

@Riverpod(keepAlive: true)
AuthApiDataSource authApiDataSource(Ref ref) =>
    AuthApiDataSource(ref.watch(dioProvider));

@Riverpod(keepAlive: true)
AuthRepository authRepository(Ref ref) {
  return AuthRepositoryImpl(ref.watch(authRemoteDataSourceProvider));
}

@Riverpod(keepAlive: true)
UserProfileRepository userProfileRepository(Ref ref) {
  return UserProfileRepositoryImpl(ref.watch(authApiDataSourceProvider));
}

@Riverpod(keepAlive: true)
SignInWithGoogleUseCase signInWithGoogleUseCase(Ref ref) {
  return SignInWithGoogleUseCase(ref.watch(authRepositoryProvider));
}

@Riverpod(keepAlive: true)
SignOutUseCase signOutUseCase(Ref ref) =>
    SignOutUseCase(ref.watch(authRepositoryProvider));

@Riverpod(keepAlive: true)
GetProfileUseCase getProfileUseCase(Ref ref) =>
    GetProfileUseCase(ref.watch(userProfileRepositoryProvider));

@Riverpod(keepAlive: true)
UpdateUnitPreferenceUseCase updateUnitPreferenceUseCase(Ref ref) {
  return UpdateUnitPreferenceUseCase(ref.watch(userProfileRepositoryProvider));
}

@Riverpod(keepAlive: true)
UploadAvatarUseCase uploadAvatarUseCase(Ref ref) =>
    UploadAvatarUseCase(ref.watch(userProfileRepositoryProvider));

@Riverpod(keepAlive: true)
DeleteAvatarUseCase deleteAvatarUseCase(Ref ref) =>
    DeleteAvatarUseCase(ref.watch(userProfileRepositoryProvider));

@Riverpod(keepAlive: true)
ExportUserDataUseCase exportUserDataUseCase(Ref ref) =>
    ExportUserDataUseCase(ref.watch(userProfileRepositoryProvider));

@Riverpod(keepAlive: true)
DeleteAccountUseCase deleteAccountUseCase(Ref ref) =>
    DeleteAccountUseCase(ref.watch(userProfileRepositoryProvider));

/// The single source of truth for "is anyone signed in" — the router
/// redirect and every protected screen watch this, never Firebase directly.
///
/// Checks `Firebase.apps.isEmpty` first (a synchronous check that never
/// throws) rather than letting `FirebaseAuth.instance` throw its "no app"
/// error through the provider chain: `firebaseAuthProvider` is a plain
/// `Provider`, which doesn't get the automatic AsyncError-wrapping a
/// `Stream`/`Future` provider does, so an unconfigured Firebase project
/// would otherwise crash here in a way nothing downstream can gracefully
/// catch. With no project configured, this simply reports "signed out."
@Riverpod(keepAlive: true)
Stream<AppUser?> authState(Ref ref) {
  if (Firebase.apps.isEmpty) return Stream.value(null);
  return ref.watch(authRepositoryProvider).authStateChanges;
}

/// The backend-synced profile, fetched (and the row auto-created) once
/// someone is signed in. Re-fetches whenever [authState] changes, and
/// whenever a profile mutation (preferences, avatar) invalidates it.
@riverpod
Future<UserProfile> me(Ref ref) async {
  final user = ref.watch(authStateProvider).value;
  if (user == null) {
    throw StateError('me was requested while signed out');
  }
  final result = await ref.watch(getProfileUseCaseProvider).call();
  return result.when(ok: (profile) => profile, err: (failure) => throw failure);
}

/// Derived from [me] — defaults to kg while loading, erroring, or signed
/// out, matching the backend column's own default rather than needing a
/// third "unknown" state every call site would have to handle.
@riverpod
WeightUnit unitPreference(Ref ref) {
  final profile = ref.watch(meProvider).value;
  if (profile == null) return WeightUnit.kg;
  return WeightUnit.fromApiValue(profile.unitPreference);
}

/// Drives the login screen's button: loading while signing in, an error to
/// display on failure, and silent on cancellation (see [AuthCancelledFailure]).
@Riverpod(keepAlive: true)
class SignInController extends _$SignInController {
  @override
  FutureOr<void> build() {}

  Future<void> signInWithGoogle() async {
    state = const AsyncLoading();
    final result = await ref.read(signInWithGoogleUseCaseProvider).call();
    if (!ref.mounted) return;
    state = result.when(
      ok: (_) => const AsyncData(null),
      err: (failure) => failure is AuthCancelledFailure
          ? const AsyncData(null)
          : AsyncError(failure, StackTrace.current),
    );
  }
}

/// Drives the Profile screen's unit-preference toggle.
@Riverpod(keepAlive: true)
class UpdateUnitPreferenceController extends _$UpdateUnitPreferenceController {
  @override
  FutureOr<void> build() {}

  Future<bool> save(WeightUnit unit) async {
    state = const AsyncLoading();
    final result = await ref
        .read(updateUnitPreferenceUseCaseProvider)
        .call(unit.apiValue);
    if (!ref.mounted) return false;
    return result.when(
      ok: (_) {
        ref.invalidate(meProvider);
        state = const AsyncData(null);
        return true;
      },
      err: (failure) {
        state = AsyncError(failure, StackTrace.current);
        return false;
      },
    );
  }
}

/// Drives the Profile screen's avatar picker — upload and remove share one
/// controller since they're mutually exclusive actions on the same field.
@Riverpod(keepAlive: true)
class AvatarController extends _$AvatarController {
  @override
  FutureOr<void> build() {}

  Future<bool> upload(String filePath) async {
    state = const AsyncLoading();
    final result = await ref.read(uploadAvatarUseCaseProvider).call(filePath);
    if (!ref.mounted) return false;
    return _handle(result);
  }

  Future<bool> remove() async {
    state = const AsyncLoading();
    final result = await ref.read(deleteAvatarUseCaseProvider).call();
    if (!ref.mounted) return false;
    return _handle(result);
  }

  bool _handle(Result<UserProfile> result) {
    return result.when(
      ok: (_) {
        ref.invalidate(meProvider);
        state = const AsyncData(null);
        return true;
      },
      err: (failure) {
        state = AsyncError(failure, StackTrace.current);
        return false;
      },
    );
  }
}

/// Drives the Profile screen's "Export my data" action — returns the
/// exported JSON on success so the screen can hand it straight to the OS
/// share sheet without a second round-trip through provider state.
@Riverpod(keepAlive: true)
class ExportDataController extends _$ExportDataController {
  @override
  FutureOr<void> build() {}

  Future<String?> export() async {
    state = const AsyncLoading();
    final result = await ref.read(exportUserDataUseCaseProvider).call();
    if (!ref.mounted) return null;
    return result.when(
      ok: (json) {
        state = const AsyncData(null);
        return json;
      },
      err: (failure) {
        state = AsyncError(failure, StackTrace.current);
        return null;
      },
    );
  }
}

/// Drives the Profile screen's destructive "Delete account" action.
@Riverpod(keepAlive: true)
class DeleteAccountController extends _$DeleteAccountController {
  @override
  FutureOr<void> build() {}

  Future<bool> delete() async {
    state = const AsyncLoading();
    final result = await ref.read(deleteAccountUseCaseProvider).call();
    if (!ref.mounted) return false;
    return result.when(
      ok: (_) {
        state = const AsyncData(null);
        return true;
      },
      err: (failure) {
        state = AsyncError(failure, StackTrace.current);
        return false;
      },
    );
  }
}
