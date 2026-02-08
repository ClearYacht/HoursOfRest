import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../crew_list/crew_list_models.dart';
import 'crew_sign_in_out_models.dart';

class CrewSignInOutRepo extends ChangeNotifier {
  CrewSignInOutRepo._();
  static final instance = CrewSignInOutRepo._();

  final Map<String, CrewSignStatus> _statusByCrewId = {};
  final List<CrewSignEvent> _events = [];

  /// Keep 7 days history (Captain/FO/HOD views).
  static const _historyWindow = Duration(days: 7);

  // ---------- Standalone In/Out app: kiosk-only crew list ----------
  static const String _prefsKeyKioskCrew = 'kiosk_crew_v1';

  final List<CrewMember> _kioskCrew = [];
  bool _kioskLoaded = false;

  // ---------------- Kiosk crew persistence ----------------

  Future<void> ensureKioskLoaded() async {
    if (_kioskLoaded) return;
    _kioskLoaded = true;

    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsKeyKioskCrew);
    if (raw == null || raw.trim().isEmpty) return;

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return;

      _kioskCrew
        ..clear()
        ..addAll(
          decoded
              .whereType<Map>()
              .map((m) => Map<String, dynamic>.from(m))
              .map(_crewFromJson)
              .whereType<CrewMember>(),
        );

      notifyListeners();
    } catch (_) {
      // If corrupted, ignore and start empty.
    }
  }

  Future<void> _saveKioskCrew() async {
    final prefs = await SharedPreferences.getInstance();
    final list = _kioskCrew.map(_crewToJson).toList(growable: false);
    await prefs.setString(_prefsKeyKioskCrew, jsonEncode(list));
  }

  int totalKioskCrewCount() => _kioskCrew.length;

  List<CrewMember> kioskOnLeaveCrew() {
    return _kioskCrew.where((c) => c.isOnLeave).toList(growable: false);
  }

  /// For kiosk app: only show manually-added crew, excluding on-leave.
  List<CrewMember> eligibleCrew() {
    return _kioskCrew
        .where((c) => c.isActive && c.isOnBoard && !c.isOnLeave)
        .toList(growable: false);
  }

  // ---------------- Status / events ----------------

  CrewSignStatus statusFor(String crewId) {
    return _statusByCrewId[crewId] ??
        CrewSignStatus(
          crewId: crewId,
          isSignedIn: false,
          updatedAt: DateTime.fromMillisecondsSinceEpoch(0),
        );
  }

  List<CrewSignEvent> recentEventsForCrew(String crewId) {
    _purgeOld();
    return List.unmodifiable(_events.where((e) => e.crewId == crewId));
  }

  List<CrewSignEvent> recentEventsAll() {
    _purgeOld();
    return List.unmodifiable(_events);
  }

  bool isSignedIn(String crewId) => statusFor(crewId).isSignedIn;

  void setSigned({
    required String crewId,
    required bool signedIn,
    required SignEventMethod method,
    required String performedByDisplayName,
  }) {
    final now = DateTime.now();

    _statusByCrewId[crewId] = CrewSignStatus(
      crewId: crewId,
      isSignedIn: signedIn,
      updatedAt: now,
    );

    _events.insert(
      0,
      CrewSignEvent(
        crewId: crewId,
        signedIn: signedIn,
        at: now,
        method: method,
        performedByDisplayName: performedByDisplayName,
      ),
    );

    _purgeOld();
    notifyListeners();
  }

  // ---------------- Kiosk crew APIs ----------------

  /// Add a crew member manually for kiosk-only use.
  /// (Called from the Setup screen.)
  Future<void> addKioskCrew({
    required String fullName,
    required String position,
  }) async {
    await ensureKioskLoaded();

    final name = fullName.trim();
    final pos = position.trim();
    if (name.isEmpty) return;

    final parts = name
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    final firstName = parts.isEmpty ? name : parts.first;
    final surname = parts.length <= 1 ? "" : parts.sublist(1).join(" ");

    final id = "kiosk_${DateTime.now().microsecondsSinceEpoch}";

    _kioskCrew.add(
      CrewMember(
        id: id,
        firstName: firstName,
        surname: surname,
        nationality: "",
        dateOfBirth: null,
        passportNumber: "",
        department: Department.deck,
        position: pos.isEmpty ? "Crew" : pos,
        certificateLevel: "",
        isActive: true,
        isOnBoard: true,
        isOnLeave: false,
        notes: "",
      ),
    );

    await _saveKioskCrew();
    notifyListeners();
  }

  /// Mark/unmark a kiosk crew member as "On Leave".
  Future<void> setKioskCrewOnLeave({
    required String crewId,
    required bool onLeave,
  }) async {
    await ensureKioskLoaded();

    final idx = _kioskCrew.indexWhere((c) => c.id == crewId);
    if (idx < 0) return;

    final c = _kioskCrew[idx];
    _kioskCrew[idx] = _copyCrew(
      c,
      isOnLeave: onLeave,
      isOnBoard: onLeave ? false : true,
    );

    await _saveKioskCrew();
    notifyListeners();
  }

  /// Reinstate a crew member (remove On Leave + bring back onboard)
  Future<void> reinstateKioskCrew(String crewId) async {
    await ensureKioskLoaded();

    final idx = _kioskCrew.indexWhere((c) => c.id == crewId);
    if (idx < 0) return;

    final c = _kioskCrew[idx];
    _kioskCrew[idx] = _copyCrew(
      c,
      isOnLeave: false,
      isOnBoard: true,
      isActive: true,
    );

    await _saveKioskCrew();
    notifyListeners();
  }

  /// Remove a kiosk crew member completely (and clear status/events for that id).
  Future<void> removeKioskCrewPermanently(String crewId) async {
    await ensureKioskLoaded();

    _kioskCrew.removeWhere((c) => c.id == crewId);

    _statusByCrewId.remove(crewId);
    _events.removeWhere((e) => e.crewId == crewId);

    await _saveKioskCrew();
    notifyListeners();
  }

  void _purgeOld() {
    final cutoff = DateTime.now().subtract(_historyWindow);
    _events.removeWhere((e) => e.at.isBefore(cutoff));
  }

  // ---------------- JSON helpers ----------------

  static Map<String, dynamic> _crewToJson(CrewMember c) {
    return {
      'id': c.id,
      'firstName': c.firstName,
      'surname': c.surname,
      'position': c.position,
      'department': c.department.name,
      'isActive': c.isActive,
      'isOnBoard': c.isOnBoard,
      'isOnLeave': c.isOnLeave,
    };
  }

  static CrewMember? _crewFromJson(Map<String, dynamic> m) {
    final id = (m['id'] as String?)?.trim();
    if (id == null || id.isEmpty) return null;

    final deptStr = (m['department'] as String?) ?? 'deck';
    final dept = Department.values.firstWhere(
      (d) => d.name == deptStr,
      orElse: () => Department.deck,
    );

    return CrewMember(
      id: id,
      firstName: (m['firstName'] as String?) ?? '',
      surname: (m['surname'] as String?) ?? '',
      nationality: '',
      dateOfBirth: null,
      passportNumber: (m['passportNumber'] as String?) ?? '',
      department: dept,
      position: (m['position'] as String?) ?? 'Crew',
      certificateLevel: '',
      isActive: (m['isActive'] as bool?) ?? true,
      isOnBoard: (m['isOnBoard'] as bool?) ?? true,
      isOnLeave: (m['isOnLeave'] as bool?) ?? false,
      notes: '',
    );
  }

  static CrewMember _copyCrew(
    CrewMember c, {
    bool? isActive,
    bool? isOnBoard,
    bool? isOnLeave,
    String? position,
  }) {
    return CrewMember(
      id: c.id,
      firstName: c.firstName,
      surname: c.surname,
      nationality: c.nationality,
      dateOfBirth: c.dateOfBirth,
      passportNumber: c.passportNumber,
      department: c.department,
      position: position ?? c.position,
      certificateLevel: c.certificateLevel,
      isActive: isActive ?? c.isActive,
      isOnBoard: isOnBoard ?? c.isOnBoard,
      isOnLeave: isOnLeave ?? c.isOnLeave,
      notes: c.notes,
    );
  }
}
