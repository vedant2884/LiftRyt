import 'package:flutter/foundation.dart';

/// The signed-in identity, as far as the rest of the app needs to know it —
/// deliberately independent of Firebase's own `User` type, so no layer above
/// `data/` ever imports `firebase_auth`.
@immutable
class AppUser {
  const AppUser({
    required this.uid,
    required this.email,
    this.displayName,
    this.photoUrl,
  });

  final String uid;
  final String email;
  final String? displayName;
  final String? photoUrl;

  @override
  bool operator ==(Object other) => other is AppUser && other.uid == uid;

  @override
  int get hashCode => uid.hashCode;
}
