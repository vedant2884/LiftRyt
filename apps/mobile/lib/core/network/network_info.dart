import 'package:connectivity_plus/connectivity_plus.dart';

/// Abstracts connectivity checks behind an interface so offline-first
/// repositories (and their tests) don't depend on `connectivity_plus`
/// directly.
abstract interface class NetworkInfo {
  Future<bool> get isConnected;
}

class NetworkInfoImpl implements NetworkInfo {
  const NetworkInfoImpl(this._connectivity);

  final Connectivity _connectivity;

  @override
  Future<bool> get isConnected async {
    final results = await _connectivity.checkConnectivity();
    return results.any((result) => result != ConnectivityResult.none);
  }
}
