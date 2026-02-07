// lib/core/current_user.dart

import '../modules/crew_list/crew_list_models.dart';
import 'build_flags.dart';

class CurrentUser {
  CurrentUser._();
  static final CurrentUser instance = CurrentUser._();

  String role = "Crew";
  String displayName = "Unnamed";

  /// Only needed for HOD scoping (watch planner + crew list permissions).
  /// Keep as nullable so it doesn't affect existing flows.
  Department? department;

  /// Convenience: HOD should have a department set, otherwise treat as unscoped.
  bool get hasDepartmentScope => department != null;

  // ---- Role helpers (keeps string roles but avoids typos everywhere) ----
  String get normalizedRole => role.trim();

  bool get isCaptain => normalizedRole == "Captain";
  bool get isFirstOfficer => normalizedRole == "First Officer";
  bool get isManagement => normalizedRole == "Management";
  bool get isAdmin => normalizedRole == "Admin";
  bool get isCrew => normalizedRole == "Crew";

  bool get isHod =>
      normalizedRole == "First Officer" || normalizedRole.contains("(HOD)");

  // ---- Dashboard mode ----
  bool get isReadOnlyOverview => isManagement;

  // ---- Certificates permissions ----
  // Upload: Crew can upload their own; HOD/FO/Capt can upload across scope.
  bool get canUploadCertificates =>
      isCaptain || isFirstOfficer || isHod || isCrew;

  // Verify: Captain/FO; and HOD for department-specific certs.
  bool get canVerifyCertificates => isCaptain || isFirstOfficer || isHod;

  /// TestFlight single-user mode: force a stable single user identity.
  /// Call this once during app startup (e.g. in main.dart init).
  void ensureDemoUser() {
    if (!BuildFlags.testFlightSingleUser) return;

    // One-user TestFlight build: no roles/approvals logic should matter.
    role = "Captain"; // keeps access to captain-only areas if any remain
    displayName = "Demo User"; // shows in signature settings + PDFs
    department = null; // avoid HOD scoping side-effects
  }
}
