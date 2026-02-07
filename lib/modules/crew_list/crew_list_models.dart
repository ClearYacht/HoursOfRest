// lib/modules/crew_list/crew_list_models.dart

import 'package:flutter/foundation.dart';

enum Department { deck, engineering, interior, galley, other }

extension DepartmentLabel on Department {
  String get label {
    switch (this) {
      case Department.deck:
        return "Deck";
      case Department.engineering:
        return "Engineering";
      case Department.interior:
        return "Interior";
      case Department.galley:
        return "Galley";
      case Department.other:
        return "Other";
    }
  }
}

@immutable
class CrewMember {
  final String id;

  // NEW: split name fields
  final String firstName;
  final String surname;

  // NEW: extra fields for printing
  final String nationality;
  final DateTime? dateOfBirth;

  // NEW: passport number (for Crew List PDF)
  final String passportNumber;

  final Department department;

  /// e.g. "Captain", "First Officer", "Chief Engineer", etc.
  final String position;

  final String certificateLevel;

  final bool isActive;
  final bool isOnBoard;
  final bool isOnLeave;

  /// Single PIN for the crew member (used for sign-out + watch confirmation)
  final String pin;

  /// Eligibility toggle for watch rotations / assignments
  final bool watchEligible;

  final String notes;

  const CrewMember({
    required this.id,
    required this.firstName,
    required this.surname,
    required this.nationality,
    required this.dateOfBirth,
    required this.passportNumber,
    required this.department,
    required this.position,
    required this.certificateLevel,
    required this.isActive,
    required this.isOnBoard,
    required this.isOnLeave,
    required this.notes,
    this.pin = "",
    this.watchEligible = true,
  }) : assert(
         !(isOnBoard && isOnLeave),
         'CrewMember cannot be both onboard and on leave.',
       );

  // Keeps old usage working (crew list tiles, etc.)
  String get fullName => ("$firstName $surname").trim();

  bool get hasPin => pin.trim().isNotEmpty;

  CrewMember copyWith({
    String? id,
    String? firstName,
    String? surname,
    String? nationality,
    DateTime? dateOfBirth,
    String? passportNumber,
    bool clearDateOfBirth = false, // NEW helper for nullable field
    Department? department,
    String? position,
    String? certificateLevel,
    bool? isActive,
    bool? isOnBoard,
    bool? isOnLeave,
    String? notes,
    String? pin,
    bool? watchEligible,
  }) {
    return CrewMember(
      id: id ?? this.id,
      firstName: firstName ?? this.firstName,
      surname: surname ?? this.surname,
      nationality: nationality ?? this.nationality,
      dateOfBirth: clearDateOfBirth ? null : (dateOfBirth ?? this.dateOfBirth),
      passportNumber: passportNumber ?? this.passportNumber,
      department: department ?? this.department,
      position: position ?? this.position,
      certificateLevel: certificateLevel ?? this.certificateLevel,
      isActive: isActive ?? this.isActive,
      isOnBoard: isOnBoard ?? this.isOnBoard,
      isOnLeave: isOnLeave ?? this.isOnLeave,
      notes: notes ?? this.notes,
      pin: pin ?? this.pin,
      watchEligible: watchEligible ?? this.watchEligible,
    );
  }

  static bool isValidPin(String v) => v.length == 4 && int.tryParse(v) != null;
}
