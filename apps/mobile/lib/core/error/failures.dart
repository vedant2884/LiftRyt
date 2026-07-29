/// Domain-level error type. Repositories return `Result<T>` (see result.dart)
/// with a [Failure] on the error branch instead of throwing, so the
/// presentation layer can exhaustively `switch` on what went wrong.
///
/// Implements [Exception] purely so a `FutureProvider` can `throw` one to
/// surface it as `AsyncValue.error` (Riverpod's idiom for a failed load) —
/// it's still never thrown as control flow inside a repository.
sealed class Failure implements Exception {
  const Failure(this.message);

  final String message;
}

class ServerFailure extends Failure {
  const ServerFailure([super.message = 'Something went wrong on our end']);
}

class CacheFailure extends Failure {
  const CacheFailure([super.message = 'Could not read local data']);
}

class NetworkFailure extends Failure {
  const NetworkFailure([super.message = 'No internet connection']);
}

class UnexpectedFailure extends Failure {
  const UnexpectedFailure([super.message = 'An unexpected error occurred']);
}

/// The user dismissed a sign-in flow themselves — not an error, so the UI
/// should stay silent rather than show an error banner for it.
class AuthCancelledFailure extends Failure {
  const AuthCancelledFailure([super.message = 'Sign-in was cancelled']);
}

/// A create/update was rejected because it collides with something that
/// already exists (e.g. a duplicate custom exercise name) — distinguished
/// from other failures so the UI can point at the specific field rather
/// than showing a generic error banner.
class ConflictFailure extends Failure {
  const ConflictFailure([super.message = 'This already exists']);
}
