import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class BoatParticularsRepo extends ChangeNotifier {
  BoatParticularsRepo._();
  static final BoatParticularsRepo instance = BoatParticularsRepo._();

  static const _kVesselName = "boat_particulars.vessel_name";
  static const _kImo = "boat_particulars.imo";
  static const _kPort = "boat_particulars.port_registry";
  static const _kFlag = "boat_particulars.flag_state";

  String _vesselName = "";
  String _imo = "";
  String _portOfRegistry = "";
  String _flagState = "";

  String get vesselName => _vesselName;
  String get imo => _imo;
  String get portOfRegistry => _portOfRegistry;
  String get flagState => _flagState;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _vesselName = prefs.getString(_kVesselName) ?? "";
    _imo = prefs.getString(_kImo) ?? "";
    _portOfRegistry = prefs.getString(_kPort) ?? "";
    _flagState = prefs.getString(_kFlag) ?? "";
    notifyListeners();
  }

  Future<void> setVesselName(String v) async {
    final prefs = await SharedPreferences.getInstance();
    _vesselName = v.trim();
    await prefs.setString(_kVesselName, _vesselName);
    notifyListeners();
  }

  Future<void> setImo(String v) async {
    final prefs = await SharedPreferences.getInstance();
    _imo = v.trim();
    await prefs.setString(_kImo, _imo);
    notifyListeners();
  }

  Future<void> setPortOfRegistry(String v) async {
    final prefs = await SharedPreferences.getInstance();
    _portOfRegistry = v.trim();
    await prefs.setString(_kPort, _portOfRegistry);
    notifyListeners();
  }

  Future<void> setFlagState(String v) async {
    final prefs = await SharedPreferences.getInstance();
    _flagState = v.trim();
    await prefs.setString(_kFlag, _flagState);
    notifyListeners();
  }

  Future<void> clearAll() async {
    await setVesselName("");
    await setImo("");
    await setPortOfRegistry("");
    await setFlagState("");
  }
}
