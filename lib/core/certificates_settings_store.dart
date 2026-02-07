import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class CertificatesSettingsStore extends ChangeNotifier {
  CertificatesSettingsStore._();
  static final CertificatesSettingsStore instance =
      CertificatesSettingsStore._();

  static const _kAllowFoApproveKey = "cert_allow_fo_approve";

  bool _allowFoApprove = false;
  bool get allowFoApprove => _allowFoApprove;

  bool _loaded = false;

  Future<void> loadOnce() async {
    if (_loaded) return;
    _loaded = true;

    final prefs = await SharedPreferences.getInstance();
    _allowFoApprove = prefs.getBool(_kAllowFoApproveKey) ?? false;
    notifyListeners();
  }

  Future<void> setAllowFoApprove(bool value) async {
    _allowFoApprove = value;
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kAllowFoApproveKey, value);
  }
}
