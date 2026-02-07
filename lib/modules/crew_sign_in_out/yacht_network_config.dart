import 'package:shared_preferences/shared_preferences.dart';

class YachtNetworkConfig {
  YachtNetworkConfig._();
  static final instance = YachtNetworkConfig._();

  static const _kSsid = "yacht_network_ssid_v1";
  static const _kHost = "yacht_archive_host_v1";
  static const _kPort = "yacht_archive_port_v1";
  static const String devTestingSsid = "DEV_YACHT_WIFI";

  Future<void> ensureTemporaryDefaultsForTesting() async {
  final existingHost = await getArchiveHost();
  final existingPort = await getArchivePort();

  if (existingHost != null && existingPort != null) {
    return; // already configured, do nothing
  }

  await setArchiveEndpoint(
    host: "192.168.0.1",
    port: 80,
  );

    // TEMP: SSID placeholder so isConfigured() passes during development
  final existingSsid = await getSsid();
  if (existingSsid == null) {
    await setSsid("DEV_YACHT_WIFI");
  }
}

  Future<String?> getSsid() async {
    final prefs = await SharedPreferences.getInstance();
    final v = prefs.getString(_kSsid);
    return (v == null || v.trim().isEmpty) ? null : v.trim();
  }

  Future<void> setSsid(String ssid) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kSsid, ssid.trim());
  }

  Future<String?> getArchiveHost() async {
    final prefs = await SharedPreferences.getInstance();
    final v = prefs.getString(_kHost);
    return (v == null || v.trim().isEmpty) ? null : v.trim();
  }

  Future<int?> getArchivePort() async {
    final prefs = await SharedPreferences.getInstance();
    final v = prefs.getInt(_kPort);
    return v;
  }

  Future<void> setArchiveEndpoint({required String host, required int port}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kHost, host.trim());
    await prefs.setInt(_kPort, port);
  }

    Future<bool> isDevTestingMode() async {
    final ssid = await getSsid();
    return ssid == devTestingSsid;
  }

  Future<bool> isConfigured() async {
    final ssid = await getSsid();
    final host = await getArchiveHost();
    final port = await getArchivePort();
    return ssid != null && host != null && port != null;
  }

    Future<void> ensureDevDefaultsForTesting() async {
    // Only seed if not already configured
    final ssid = await getSsid();
    final host = await getArchiveHost();
    final port = await getArchivePort();

    if (ssid != null && host != null && port != null) return;

    await setSsid("DEV_YACHT_WIFI"); // DEV flag
    await setArchiveEndpoint(host: "192.168.0.1", port: 80);
  }

  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kSsid);
    await prefs.remove(_kHost);
    await prefs.remove(_kPort);
  }
}