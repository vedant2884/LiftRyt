/// Build-time configuration, injected via `--dart-define`. Never hardcode
/// environment-specific values (API URLs, keys) elsewhere in the app.
abstract final class Env {
  /// `10.0.2.2` is the Android emulator's alias for the host machine's
  /// `localhost`, matching the backend's default `docker compose` port.
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8000',
  );

  /// Which environment this build was made for — `development`,
  /// `staging`, or `production`, set via `--dart-define=APP_ENV=...`
  /// alongside `API_BASE_URL`. Not read by any app behavior today; it
  /// exists so environment is a real, named concept (matching the
  /// backend's own `ENV` setting) that future code has a single place to
  /// check, instead of guessing from `apiBaseUrl`'s contents.
  static const String name = String.fromEnvironment(
    'APP_ENV',
    defaultValue: 'development',
  );
}
