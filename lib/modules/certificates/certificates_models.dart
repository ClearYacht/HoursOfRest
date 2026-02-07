import 'dart:typed_data';

enum CertificateCategory { crew, vessel, equipment }

enum CrewCertificateFolder { personal, passport, driversLicense }

enum CertificateApprovedRole { captain, firstOfficer }

enum CertificateStatus {
  pendingVerification,
  valid,
  expiring,
  expired,
  archived,
}

enum Department { deck, engineering, interior, galley, other }

class CertificateRecord {
  final String? verifiedBy;
  final DateTime? verifiedAt;
  final CertificateApprovedRole? approvedRole;
  final String id;
  final CertificateCategory category;
  final Department department;

  /// For crew certificates: who the cert belongs to (crew member name or ID)
  /// For vessel/equipment certificates: can be null.
  final String? ownerUserName;

  // NEW: stable link to crew member (preferred over name)
  final String? ownerCrewId;

  // NEW: for passport folder records (optional)
  final String? passportNumber;

  /// For crew certificates: which folder it should appear in for that person.
  /// personal = normal certs, passport, driversLicense
  final CrewCertificateFolder crewFolder;

  /// Display title, e.g. "ENG1 Medical", "Radio Licence"
  final String title;

  /// Optional: for lifetime / valid-until-revoked certificates
  final DateTime? expiryDate;

  /// Derived / stored status for quick dashboards
  final CertificateStatus status;

  // Scan artifacts (NOT persisted to disk/server yet)
  final Uint8List? scannedPdfBytes;
  final String? scannedExtractedText;

  /// Critical = linked to Safe Manning or vessel compliance critical.
  final bool isCritical;

  const CertificateRecord({
    required this.id,
    required this.category,
    required this.department,
    required this.title,
    required this.status,
    this.expiryDate,
    this.isCritical = false,
    this.ownerUserName,
    this.ownerCrewId,
    this.passportNumber,
    this.crewFolder = CrewCertificateFolder.personal,
    this.verifiedBy,
    this.verifiedAt,
    this.approvedRole,
    this.scannedPdfBytes,
    this.scannedExtractedText,
  });
}
