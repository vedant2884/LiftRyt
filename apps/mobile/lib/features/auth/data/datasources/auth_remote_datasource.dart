import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:google_sign_in/google_sign_in.dart';
import 'package:mobile/core/error/exceptions.dart';

/// Wraps the two external SDKs (`firebase_auth`, `google_sign_in`) — this is
/// the only file in the app allowed to import them directly.
class AuthRemoteDataSource {
  AuthRemoteDataSource({
    required this._googleSignIn,
    required this._firebaseAuth,
  });

  final GoogleSignIn _googleSignIn;
  final fb.FirebaseAuth _firebaseAuth;
  bool _googleSignInInitialized = false;

  Stream<fb.User?> get authStateChanges => _firebaseAuth.authStateChanges();

  fb.User? get currentUser => _firebaseAuth.currentUser;

  Future<void> _ensureGoogleSignInInitialized() async {
    if (_googleSignInInitialized) return;
    await _googleSignIn.initialize();
    _googleSignInInitialized = true;
  }

  /// Throws [GoogleSignInException] (including on user cancellation) or
  /// [fb.FirebaseAuthException] — the repository is what translates those
  /// into `Result`/`Failure`, not this class.
  Future<fb.User> signInWithGoogle() async {
    await _ensureGoogleSignInInitialized();
    final account = await _googleSignIn.authenticate();

    final idToken = account.authentication.idToken;
    if (idToken == null) {
      throw const ServerException('Google did not return an ID token');
    }

    final credential = fb.GoogleAuthProvider.credential(idToken: idToken);
    final userCredential = await _firebaseAuth.signInWithCredential(credential);
    final user = userCredential.user;
    if (user == null) {
      throw const ServerException('Firebase sign-in did not return a user');
    }
    return user;
  }

  Future<void> signOut() async {
    await Future.wait([_firebaseAuth.signOut(), _googleSignIn.signOut()]);
  }
}
