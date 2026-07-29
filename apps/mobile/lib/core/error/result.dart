import 'package:mobile/core/error/failures.dart';

/// Hand-rolled `Either`-equivalent built on Dart 3 sealed classes. Every
/// repository method returns `Result<T>` instead of throwing, so callers
/// handle both branches with an exhaustive `switch` — no try/catch required
/// at the call site, and no third-party functional-programming dependency.
sealed class Result<T> {
  const Result();
}

class Ok<T> extends Result<T> {
  const Ok(this.value);

  final T value;
}

class Err<T> extends Result<T> {
  const Err(this.failure);

  final Failure failure;
}

extension ResultX<T> on Result<T> {
  R when<R>({
    required R Function(T value) ok,
    required R Function(Failure failure) err,
  }) {
    return switch (this) {
      Ok<T>(:final value) => ok(value),
      Err<T>(:final failure) => err(failure),
    };
  }
}
