import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class HoursOfRestSettingsRepo extends ChangeNotifier {
  HoursOfRestSettingsRepo._();
  static final HoursOfRestSettingsRepo instance = HoursOfRestSettingsRepo._();

  static const _kAllowFoApproval = "hor_allow_fo_approval";

  bool _loaded = false;
  bool _allowFirstOfficerApproval = false; // default = Captain only

  bool get loaded => _loaded;

  /// Default behaviour: Captain approves.
  /// If true: First Officer may approve as well.
  bool get allowFirstOfficerApproval => _allowFirstOfficerApproval;

  Future<void> load() async {
    if (_loaded) return;
    final prefs = await SharedPreferences.getInstance();
    _allowFirstOfficerApproval = prefs.getBool(_kAllowFoApproval) ?? false;
    _loaded = true;
    notifyListeners();
  }

  Future<void> setAllowFirstOfficerApproval(bool v) async {
    _allowFirstOfficerApproval = v;
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kAllowFoApproval, v);
  }
}
