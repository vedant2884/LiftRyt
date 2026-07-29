import 'package:mobile/core/config/env.dart';

/// The backend returns either an absolute URL (a Google-synced photo) or a
/// path relative to its own origin (a custom upload, e.g.
/// `/uploads/avatars/3.jpg`) — this is the one place that distinction gets
/// resolved into something an `Image` widget can load directly, so no
/// screen has to remember which kind it might be looking at.
String? resolveAvatarUrl(String? avatarUrl) {
  if (avatarUrl == null) return null;
  if (avatarUrl.startsWith('http://') || avatarUrl.startsWith('https://')) {
    return avatarUrl;
  }
  return '${Env.apiBaseUrl}$avatarUrl';
}
