import 'certificates_models.dart';
import '../../core/notification_service.dart';
import 'package:flutter/foundation.dart';
import '../../core/certificates_settings_store.dart';
import '../../core/current_user.dart';

class CertificatesRepo extends ChangeNotifier {
  CertificatesRepo._();
  static final CertificatesRepo instance = CertificatesRepo._();

  final List<CertificateRecord> _certificates = [];

  List<CertificateRecord> get all => List.unmodifiable(_certificates);

  CertificateRecord? getById(String id) {
    final idx = _certificates.indexWhere((c) => c.id == id);
    if (idx == -1) return null;
    return _certificates[idx];
  }

  void add(CertificateRecord record) {
    _certificates.add(record);
    notifyListeners();
  }

  /// Update editable fields for a certificate while it is still pending verification.
  /// Returns true if update succeeded.
  bool updatePendingCertificate(CertificateRecord updated) {
    final idx = _certificates.indexWhere((c) => c.id == updated.id);
    if (idx == -1) return false;

    final current = _certificates[idx];

    // Only allow editing while pending
    if (current.status != CertificateStatus.pendingVerification) return false;

    // Preserve verification fields (should be null anyway while pending)
    final merged = CertificateRecord(
      id: current.id,
      category: current.category,
      department: current.department,
      ownerUserName: current.ownerUserName,
      ownerCrewId: current.ownerCrewId,

      // ✅ IMPORTANT: preserve crew folder (passport/personal/etc)
      crewFolder: current.crewFolder,

      // Allow edits:
      title: updated.title,
      expiryDate: updated.expiryDate,
      isCritical: updated.isCritical,

      // ✅ NEW: keep passportNumber editable while pending
      passportNumber: updated.passportNumber ?? current.passportNumber,

      // Keep pending status
      status: CertificateStatus.pendingVerification,

      // Preserve scan artifacts
      scannedPdfBytes: updated.scannedPdfBytes ?? current.scannedPdfBytes,
      scannedExtractedText:
          updated.scannedExtractedText ?? current.scannedExtractedText,

      // Preserve verify metadata
      verifiedBy: current.verifiedBy,
      verifiedAt: current.verifiedAt,
    );

    _certificates[idx] = merged;
    notifyListeners();
    return true;
  }

  Future<void> verifyCertificate({
    required String certificateId,
    required String verifiedBy,
    required CertificateApprovedRole approvedRole,
  }) async {
    final idx = _certificates.indexWhere((c) => c.id == certificateId);
    if (idx == -1) return;

    final current = _certificates[idx];

    // Enforce: First Officer can only approve if Captain toggle is ON.
    if (approvedRole == CertificateApprovedRole.firstOfficer) {
      await CertificatesSettingsStore.instance.loadOnce();

      final allowed = CertificatesSettingsStore.instance.allowFoApprove;

      // Extra safety: only FO role can claim FO approval stamp
      final user = CurrentUser.instance;
      final isActuallyFo = user.normalizedRole == "First Officer";

      if (!allowed || !isActuallyFo) {
        return; // silently block (UI should prevent too)
      }
    }

    // Captain approval is always allowed.
    // Also blocks anyone else from spoofing Captain approval stamp.
    if (approvedRole == CertificateApprovedRole.captain) {
      final user = CurrentUser.instance;
      if (!user.isCaptain) return;
    }

    // Only verify pending certificates
    if (current.status != CertificateStatus.pendingVerification) return;

    final nowRaw = DateTime.now();
    final now = DateTime(nowRaw.year, nowRaw.month, nowRaw.day);
    final expiry = current.expiryDate;

    CertificateStatus newStatus = CertificateStatus.valid;

    if (expiry != null) {
      final daysLeft = expiry.difference(now).inDays;
      if (daysLeft < 0) {
        newStatus = CertificateStatus.expired;
      } else if (daysLeft <= 30) {
        newStatus = CertificateStatus.expiring;
      }
    }

    // Cancel any previous alerts (safety)
    await _cancelExpiryAlerts(certificateId);

    final updated = CertificateRecord(
      id: current.id,
      category: current.category,
      department: current.department,
      ownerUserName: current.ownerUserName,
      ownerCrewId: current.ownerCrewId,
      crewFolder: current.crewFolder,
      passportNumber: current.passportNumber,
      title: current.title,
      expiryDate: current.expiryDate,
      status: newStatus,
      isCritical: current.isCritical,
      verifiedBy: verifiedBy,
      approvedRole: approvedRole,
      verifiedAt: now,
      scannedPdfBytes: current.scannedPdfBytes,
      scannedExtractedText: current.scannedExtractedText,
    );

    _certificates[idx] = updated;
    notifyListeners();

    // Schedule new alerts AFTER verification
    await _scheduleExpiryAlerts(updated);
  }

  bool _isPrivateCrewDoc(CertificateRecord c) {
    if (c.category != CertificateCategory.crew) return false;
    return c.crewFolder == CrewCertificateFolder.passport ||
        c.crewFolder == CrewCertificateFolder.driversLicense;
  }

  List<CertificateRecord> visibleForRole({
    required String role,
    required String userName,
  }) {
    final normalized = role.trim();

    final isCaptain = normalized == "Captain";
    final isFirstOfficer = normalized == "First Officer";
    final isManagement = normalized == "Management";
    final isHod = normalized.contains("(HOD)");
    final isCrew = normalized == "Crew";

    // Captain: everything (including passport/driversLicense)
    if (isCaptain) return all;

    // First Officer: everything EXCEPT passport/driversLicense (per your new rule)
    if (isFirstOfficer) {
      return all.where((c) => !_isPrivateCrewDoc(c)).toList();
    }

    // Management: everything EXCEPT passport/driversLicense (privacy)
    if (isManagement) {
      return all.where((c) => !_isPrivateCrewDoc(c)).toList();
    }

    // Crew: only their own crew certs
    if (isCrew) {
      return all
          .where(
            (c) =>
                c.category == CertificateCategory.crew &&
                (c.ownerUserName ?? "") == userName,
          )
          .toList();
    }

    // HOD: vessel certs + dept equipment + dept crew certs
    // BUT passport/driversLicense only for crew in their own department
    if (isHod) {
      final dept = _departmentFromRole(normalized);
      return all.where((c) {
        if (c.category == CertificateCategory.vessel) return true;

        if (c.department != dept) return false;

        if (c.category == CertificateCategory.equipment) return true;

        if (c.category == CertificateCategory.crew) {
          // HOD can see dept crew certs, including passport/DL (dept-limited)
          return true;
        }

        return false;
      }).toList();
    }

    // Default fall-back: nothing
    return const [];
  }

  int countPendingForRole({required String role, required String userName}) {
    final visible = visibleForRole(role: role, userName: userName);
    return visible
        .where((c) => c.status == CertificateStatus.pendingVerification)
        .length;
  }

  Department _departmentFromRole(String role) {
    // NOTE: your enum is Department.engineering (not engine)
    if (role.startsWith("Engineer") || role.startsWith("Engineering")) {
      return Department.engineering;
    }
    if (role.startsWith("Interior")) return Department.interior;
    if (role.startsWith("Chef") || role.startsWith("Galley"))
      return Department.galley;
    if (role.startsWith("Deck") ||
        role == "First Officer" ||
        role.startsWith("Bosun") ||
        role.startsWith("Mate")) {
      return Department.deck;
    }
    return Department.other;
  }

  int countExpiredCritical() {
    return _certificates
        .where((c) => c.isCritical && c.status == CertificateStatus.expired)
        .length;
  }

  /// Temporary seed data so the dashboard has something to show.
  /// We'll delete this once real upload/verify flows are built.
  void seedTestData() {
    if (_certificates.isNotEmpty) return;

    _certificates.addAll([
      CertificateRecord(
        id: "crew-eng1-john",
        category: CertificateCategory.crew,
        department: Department.deck,
        ownerUserName: "John",
        title: "ENG1 Medical",
        status: CertificateStatus.expired,
        expiryDate: DateTime.now().subtract(const Duration(days: 5)),
        isCritical: true,
      ),
      CertificateRecord(
        id: "crew-stcw-sam",
        category: CertificateCategory.crew,
        department: Department.engineering,
        ownerUserName: "Sam",
        title: "STCW III/1",
        status: CertificateStatus.valid,
        expiryDate: DateTime.now().add(const Duration(days: 300)),
        isCritical: true,
      ),
      CertificateRecord(
        id: "vessel-radio",
        category: CertificateCategory.vessel,
        department: Department.other,
        title: "Radio Licence",
        status: CertificateStatus.valid,
        expiryDate: DateTime.now().add(const Duration(days: 200)),
        isCritical: true,
      ),
      CertificateRecord(
        id: "equipment-rafts",
        category: CertificateCategory.equipment,
        department: Department.deck,
        title: "Liferaft Service Certificate",
        status: CertificateStatus.expiring,
        expiryDate: DateTime.now().add(const Duration(days: 25)),
        isCritical: false,
      ),
    ]);
    notifyListeners();
  }

  int _notifId(String certificateId, String key) {
    // Stable deterministic ID, unique per certificate+key
    return NotificationService.instance.idFromKey("cert:$certificateId:$key");
  }

  Future<void> _cancelExpiryAlerts(String certificateId) async {
    await NotificationService.instance.cancelById(
      _notifId(certificateId, "m6"),
    );
    await NotificationService.instance.cancelById(
      _notifId(certificateId, "m3"),
    );
    await NotificationService.instance.cancelById(
      _notifId(certificateId, "m1"),
    );
  }

  Future<void> _scheduleExpiryAlerts(CertificateRecord c) async {
    final expiry = c.expiryDate;
    if (expiry == null) return;

    // Schedule alerts at 6/3/1 months before expiry (approx by days)
    // If the calculated date is in the past, we skip it.
    final nowRaw = DateTime.now();
    final now = DateTime(nowRaw.year, nowRaw.month, nowRaw.day);

    Future<void> scheduleIfFuture({
      required String key,
      required DateTime when,
      required String title,
      required String body,
    }) async {
      if (!when.isAfter(now)) return;

      await NotificationService.instance.scheduleAt(
        id: _notifId(c.id, key),
        whenLocal: when,
        channelId: "cert_expiry",
        channelName: "Certificate expiry",
        channelDescription: "Certificate expiry reminders",
        title: title,
        body: body,
      );
    }

    final title = "Certificate expiring: ${c.title}";
    final expiryStr = expiry.toLocal().toString().split(' ').first;

    await scheduleIfFuture(
      key: "m6",
      when: expiry.subtract(const Duration(days: 183)),
      title: title,
      body: "Expires on $expiryStr (6 months reminder).",
    );

    await scheduleIfFuture(
      key: "m3",
      when: expiry.subtract(const Duration(days: 92)),
      title: title,
      body: "Expires on $expiryStr (3 months reminder).",
    );

    await scheduleIfFuture(
      key: "m1",
      when: expiry.subtract(const Duration(days: 31)),
      title: title,
      body: "Expires on $expiryStr (1 month reminder).",
    );
  }

  // ---------------------------------------------------------------------------
  // PASSPORT NUMBER LOOKUP (Crew) — STABLE (crewId first)
  // ---------------------------------------------------------------------------
  String passportNumberForCrewId(String crewId) {
    final id = crewId.trim();
    if (id.isEmpty) return "";

    final cert = _certificates.cast<CertificateRecord?>().firstWhere(
      (c) =>
          c != null &&
          c.category == CertificateCategory.crew &&
          c.crewFolder == CrewCertificateFolder.passport &&
          (c.ownerCrewId ?? "").trim() == id,
      orElse: () => null,
    );

    if (cert == null) return "";

    // Prefer stored passport number if present
    final stored = (cert.passportNumber ?? "").trim();
    if (stored.isNotEmpty) return stored;

    // Fall back to OCR-extracted text if present
    final text = (cert.scannedExtractedText ?? "").trim();
    if (text.isEmpty) return "";

    return _extractPassportNumber(text);
  }

  /// Fallback only (legacy): match using ownerUserName.
  /// Use this only when crewId is not available.
  String passportNumberForCrewName(String crewName) {
    final name = crewName.trim();
    if (name.isEmpty) return "";

    final cert = _certificates.cast<CertificateRecord?>().firstWhere(
      (c) =>
          c != null &&
          c.category == CertificateCategory.crew &&
          c.crewFolder == CrewCertificateFolder.passport &&
          (c.ownerUserName ?? "").trim() == name,
      orElse: () => null,
    );

    if (cert == null) return "";

    final stored = (cert.passportNumber ?? "").trim();
    if (stored.isNotEmpty) return stored;

    final text = (cert.scannedExtractedText ?? "").trim();
    if (text.isEmpty) return "";

    return _extractPassportNumber(text);
  }

  // ---------------------------------------------------------------------------
  // OCR PASSPORT EXTRACTION (best-effort, OCR-tolerant)
  // ---------------------------------------------------------------------------
  String _extractPassportNumber(String text) {
    final normalized = text.toUpperCase();

    // Common passport formats:
    // - 6–9 alphanumeric characters
    // - Often prefixed by "Passport", "P<", or "No"
    final regexes = [
      RegExp(r'PASSPORT\s*NO[:\s]*([A-Z0-9]{6,9})'),
      RegExp(r'PASSPORT\s*NUMBER[:\s]*([A-Z0-9]{6,9})'),
      RegExp(r'\bP<([A-Z0-9]{6,9})'),
      RegExp(r'\b([A-Z]{1,2}[0-9]{6,7})\b'), // very common EU/UK style
    ];

    for (final r in regexes) {
      final match = r.firstMatch(normalized);
      if (match != null && match.groupCount >= 1) {
        return match.group(1) ?? "";
      }
    }

    return "";
  }
}
