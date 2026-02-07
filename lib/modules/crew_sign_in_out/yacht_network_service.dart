import 'dart:async';
import 'dart:io';

import 'yacht_network_config.dart';

class YachtNetworkService {
  YachtNetworkService._();
  static final instance = YachtNetworkService._();

  Duration timeout = const Duration(seconds: 2);
  Duration pollInterval = const Duration(seconds: 10);

  bool _isMonitoring = false;
  Timer? _timer;

  bool _isReachable = false;
  bool get isReachable => _isReachable;

  final StreamController<bool> _changes = StreamController<bool>.broadcast();
  Stream<bool> get changes => _changes.stream;

  /// Returns false if not configured yet.
  Future<bool> checkOnce() async {
    final host = await YachtNetworkConfig.instance.getArchiveHost();
    final port = await YachtNetworkConfig.instance.getArchivePort();

    if (host == null || port == null) return false;

    try {
      final socket = await Socket.connect(host, port, timeout: timeout);
      socket.destroy();
      return true;
    } catch (_) {
      return false;
    }
  }

  void start() {
    if (_isMonitoring) return;
    _isMonitoring = true;

    _tick(); // run immediately
    _timer = Timer.periodic(pollInterval, (_) => _tick());
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
    _isMonitoring = false;
  }

  Future<void> _tick() async {
    final next = await checkOnce();
    if (next == _isReachable) return;

    _isReachable = next;
    _changes.add(_isReachable);
  }

  void dispose() {
    stop();
    _changes.close();
  }
}