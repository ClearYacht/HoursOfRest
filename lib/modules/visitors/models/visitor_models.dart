import 'package:flutter/foundation.dart';

enum VisitorStatus { expected, onboard, completed }

@immutable
class ExpectedVisitor {
  final String id; // uuid
  final String fullName;
  final String company;
  final String purpose;
  final DateTime expectedFrom;
  final DateTime expectedTo;

  /// Responsible crew member display name (Captain or HOD)
  final String responsibleDisplayName;

  /// Optional doc fields (filled on arrival)
  final String? documentNumber;
  final String? nationality;
  final String? idImagePath; // local file path to saved ID image

  final VisitorStatus status;

  const ExpectedVisitor({
    required this.id,
    required this.fullName,
    required this.company,
    required this.purpose,
    required this.expectedFrom,
    required this.expectedTo,
    required this.responsibleDisplayName,
    required this.status,
    this.idImagePath,
    this.documentNumber,
    this.nationality,
  });

  ExpectedVisitor copyWith({
    String? fullName,
    String? company,
    String? purpose,
    DateTime? expectedFrom,
    DateTime? expectedTo,
    String? responsibleDisplayName,
    String? documentNumber,
    String? nationality,
    String? idImagePath,
    VisitorStatus? status,
  }) {
    return ExpectedVisitor(
      id: id,
      fullName: fullName ?? this.fullName,
      company: company ?? this.company,
      purpose: purpose ?? this.purpose,
      expectedFrom: expectedFrom ?? this.expectedFrom,
      expectedTo: expectedTo ?? this.expectedTo,
      responsibleDisplayName:
          responsibleDisplayName ?? this.responsibleDisplayName,
      documentNumber: documentNumber ?? this.documentNumber,
      nationality: nationality ?? this.nationality,
      idImagePath: idImagePath ?? this.idImagePath,
      status: status ?? this.status,
    );
  }
}
