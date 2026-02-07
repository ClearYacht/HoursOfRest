// lib/modules/crew_list/crew_list_repo.dart

import 'dart:math';
import 'package:flutter/foundation.dart';
import 'crew_list_models.dart';

class CrewListRepo extends ChangeNotifier {
  CrewListRepo._();
  static final CrewListRepo instance = CrewListRepo._();

  final List<CrewMember> _crew = [];

  List<CrewMember> getAll({bool includeInactive = true}) {
    if (includeInactive) return List.unmodifiable(_crew);
    return List.unmodifiable(
      _crew.where((c) => c.isActive).toList(growable: false),
    );
  }

  List<CrewMember> getByDepartment(
    Department dept, {
    bool includeInactive = true,
  }) {
    final base = getAll(includeInactive: includeInactive);
    return base.where((c) => c.department == dept).toList(growable: false);
  }

  /// Used by sign in/out + watch planner eligibility lists
  List<CrewMember> getActiveOnboardNotOnLeave() {
    return List.unmodifiable(
      _crew
          .where((c) => c.isActive && c.isOnBoard && !c.isOnLeave)
          .toList(growable: false),
    );
  }

  /// Old helper some modules rely on
  List<CrewMember> getEligibleForSignInBoard() => getActiveOnboardNotOnLeave();

  CrewMember? getById(String id) {
    final idx = _crew.indexWhere((c) => c.id == id);
    if (idx == -1) return null;
    return _crew[idx];
  }

  bool setPin(String crewId, String pin) {
    if (!CrewMember.isValidPin(pin)) return false;
    final c = getById(crewId);
    if (c == null) return false;
    update(c.copyWith(pin: pin));
    return true;
  }

  bool verifyPin(String crewId, String pin) {
    final c = getById(crewId);
    return c != null && c.pin == pin;
  }

  void ensureSeeded() {
    if (_crew.isNotEmpty) return;

    _crew.addAll([
      // =========================================================
      // DECK
      // =========================================================
      CrewMember(
        id: _newId(),
        firstName: "Ed",
        surname: "Norton",
        nationality: "",
        dateOfBirth: null,
        passportNumber: "",
        department: Department.deck,
        position: "Captain",
        certificateLevel: "",
        isActive: true,
        isOnBoard: true,
        isOnLeave: false,
        notes: "",
      ),
      CrewMember(
        id: _newId(),
        firstName: "Tom",
        surname: "Jones",
        nationality: "",
        dateOfBirth: null,
        passportNumber: "",
        department: Department.deck,
        position: "First Officer",
        certificateLevel: "",
        isActive: true,
        isOnBoard: true,
        isOnLeave: false,
        notes: "",
      ),
      CrewMember(
        id: _newId(),
        firstName: "Ben",
        surname: "Hurr",
        nationality: "",
        dateOfBirth: null,
        passportNumber: "",
        department: Department.deck,
        position: "Bosun",
        certificateLevel: "",
        isActive: true,
        isOnBoard: true,
        isOnLeave: false,
        notes: "",
      ),
      CrewMember(
        id: _newId(),
        firstName: "Jack",
        surname: 'Nickelson',
        nationality: "",
        dateOfBirth: null,
        passportNumber: "",
        department: Department.deck,
        position: "Deckhand",
        certificateLevel: "",
        isActive: true,
        isOnBoard: true,
        isOnLeave: false,
        notes: "",
      ),
      CrewMember(
        id: _newId(),
        firstName: "Sam",
        surname: "Tarley",
        nationality: "",
        dateOfBirth: null,
        passportNumber: "",
        department: Department.deck,
        position: "Deckhand",
        certificateLevel: "",
        isActive: true,
        isOnBoard: true,
        isOnLeave: false,
        notes: "",
      ),
      CrewMember(
        id: _newId(),
        firstName: "Luke",
        surname: "Skywalker",
        nationality: "",
        dateOfBirth: null,
        passportNumber: "",
        department: Department.deck,
        position: "Deckhand",
        certificateLevel: "",
        isActive: true,
        isOnBoard: true,
        isOnLeave: false,
        notes: "",
      ),

      // =========================================================
      // ENGINEERING
      // =========================================================
      CrewMember(
        id: _newId(),
        firstName: "Nathan",
        surname: "Banister",
        nationality: "",
        dateOfBirth: null,
        passportNumber: "",
        department: Department.engineering,
        position: "Chief Engineer",
        certificateLevel: "",
        isActive: true,
        isOnBoard: true,
        isOnLeave: false,
        notes: "",
      ),
      CrewMember(
        id: _newId(),
        firstName: "Rich",
        surname: "Rolling",
        nationality: "",
        dateOfBirth: null,
        passportNumber: "",
        department: Department.engineering,
        position: "Second Engineer",
        certificateLevel: "",
        isActive: true,
        isOnBoard: true,
        isOnLeave: false,
        notes: "",
      ),

      // =========================================================
      // INTERIOR
      // =========================================================
      CrewMember(
        id: _newId(),
        firstName: "Immogen",
        surname: "Thomas",
        nationality: "",
        dateOfBirth: null,
        passportNumber: "",
        department: Department.interior,
        position: "Chief Stewardess",
        certificateLevel: "",
        isActive: true,
        isOnBoard: true,
        isOnLeave: false,
        notes: "",
      ),
      CrewMember(
        id: _newId(),
        firstName: "Sophie",
        surname: "Baxter",
        nationality: "",
        dateOfBirth: null,
        passportNumber: "",
        department: Department.interior,
        position: "Second Stewardess",
        certificateLevel: "",
        isActive: true,
        isOnBoard: true,
        isOnLeave: false,
        notes: "",
      ),
      CrewMember(
        id: _newId(),
        firstName: "Ella",
        surname: "Freebird",
        nationality: "",
        dateOfBirth: null,
        passportNumber: "",
        department: Department.interior,
        position: "Stewardess",
        certificateLevel: "",
        isActive: true,
        isOnBoard: true,
        isOnLeave: false,
        notes: "",
      ),
      CrewMember(
        id: _newId(),
        firstName: "Mia",
        surname: "Wallace",
        nationality: "",
        dateOfBirth: null,
        passportNumber: "",
        department: Department.interior,
        position: "Stewardess",
        certificateLevel: "",
        isActive: true,
        isOnBoard: true,
        isOnLeave: false,
        notes: "",
      ),

      // =========================================================
      // GALLEY
      // =========================================================
      CrewMember(
        id: _newId(),
        firstName: "Dave",
        surname: "Davidson",
        nationality: "",
        dateOfBirth: null,
        passportNumber: "",
        department: Department.galley,
        position: "Chef",
        certificateLevel: "",
        isActive: true,
        isOnBoard: true,
        isOnLeave: false,
        notes: "",
      ),
    ]);

    notifyListeners();
  }

  void add(CrewMember member) {
    _crew.add(member);
    notifyListeners();
  }

  void update(CrewMember updated) {
    final idx = _crew.indexWhere((c) => c.id == updated.id);
    if (idx == -1) return;
    _crew[idx] = updated;
    notifyListeners();
  }

  void deactivate(String id) {
    final member = getById(id);
    if (member == null) return;
    update(member.copyWith(isActive: false));
  }

  void delete(String id) {
    _crew.removeWhere((c) => c.id == id);
    notifyListeners();
  }

  static String _newId() {
    final r = Random();
    final t = DateTime.now().microsecondsSinceEpoch.toRadixString(16);
    final x = r.nextInt(1 << 32).toRadixString(16);
    return "$t$x";
  }
}
