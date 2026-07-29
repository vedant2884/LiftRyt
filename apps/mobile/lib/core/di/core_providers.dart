import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:mobile/core/network/dio_client.dart';
import 'package:mobile/core/network/network_info.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'core_providers.g.dart';

/// Single app-wide [Dio] instance, wired to attach the current Firebase ID
/// token to every request. `keepAlive: true` because every feature's remote
/// data source depends on this — it should never be disposed.
@Riverpod(keepAlive: true)
Dio dio(Ref ref) {
  final auth = ref.watch(firebaseAuthProvider);

  Future<String?> getIdToken() async {
    final user = auth.currentUser;
    return user?.getIdToken();
  }

  return buildDioClient(getIdToken: getIdToken);
}

@Riverpod(keepAlive: true)
NetworkInfo networkInfo(Ref ref) => NetworkInfoImpl(Connectivity());

/// The Firebase Auth SDK singleton, exposed as a provider so it's the one
/// place features and tests reach through — never `FirebaseAuth.instance`
/// directly outside `core/`.
@Riverpod(keepAlive: true)
FirebaseAuth firebaseAuth(Ref ref) => FirebaseAuth.instance;

@Riverpod(keepAlive: true)
GoogleSignIn googleSignIn(Ref ref) => GoogleSignIn.instance;
