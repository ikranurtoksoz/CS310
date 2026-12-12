import 'package:connectivity_plus/connectivity_plus.dart';

/// Reports whether the device has a network connection.
///
/// Note: a connection (Wi-Fi, mobile, …) does not guarantee internet access;
/// this only detects the "no network at all" case.
class ConnectivityService {
  ConnectivityService({Connectivity? connectivity})
      : _connectivity = connectivity ?? Connectivity();

  static final ConnectivityService instance = ConnectivityService();

  final Connectivity _connectivity;

  /// True when at least one connection type other than `none` is active.
  static bool isOnline(List<ConnectivityResult> results) =>
      results.any((r) => r != ConnectivityResult.none);

  /// Emits the current state first, then every change.
  Stream<bool> get onlineChanges async* {
    yield isOnline(await _connectivity.checkConnectivity());
    yield* _connectivity.onConnectivityChanged.map(isOnline);
  }
}
