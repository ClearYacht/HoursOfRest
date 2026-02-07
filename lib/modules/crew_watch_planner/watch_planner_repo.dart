// lib/modules/crew_watch_planner/watch_planner_repo.dart
//
// Compatibility shim for older imports that still reference `lib/modules/...`.
// Canonical implementation lives under `lib/modules/...` (lowercase).

import 'package:flutter/foundation.dart';

// IMPORTANT: point to the canonical (lowercase) module.
import '../../modules/crew_watch_planner/planner_models.dart';
import '../../modules/crew_watch_planner/planner_repo.dart';

class WatchPlannerRepo extends ChangeNotifier {
  WatchPlannerRepo._() {
    // Relay PlannerRepo changes to legacy listeners.
    PlannerRepo.instance.addListener(_relay);
  }

  static final instance = WatchPlannerRepo._();

  void _relay() => notifyListeners();

  @override
  void dispose() {
    PlannerRepo.instance.removeListener(_relay);
    super.dispose();
  }

  // ---- Read-only forwarding ----
  List<PlannerPeriod> get periods => PlannerRepo.instance.periods;

  List<DepartmentPlan> deptPlansFor(String periodId) =>
      PlannerRepo.instance.deptPlansFor(periodId);

  List<PlannerShift> shiftsForDeptPlan(String deptPlanId) =>
      PlannerRepo.instance.shiftsForDeptPlan(deptPlanId);

  // ---- Action forwarding ----
  void createPeriod({
    required PlannerMode mode,
    required DateTime start,
    required DateTime end,
    required String createdBy,
  }) {
    PlannerRepo.instance.createPeriod(
      mode: mode,
      start: start,
      end: end,
      createdBy: createdBy,
    );
  }

  void approvePeriod(String periodId) {
    // Canonical PlannerRepo.approvePeriod(periodId) has NO approvedBy param.
    PlannerRepo.instance.approvePeriod(periodId);
  }

  void addShift({
    required String departmentPlanId,
    required DateTime start,
    required DateTime end,
    required String label,
    required List<String> crewIds,
  }) {
    // Canonical PlannerRepo uses addShift(...)
    PlannerRepo.instance.addShift(
      departmentPlanId: departmentPlanId,
      start: start,
      end: end,
      label: label,
      crewIds: crewIds,
    );
  }

  // ---- Captain summary (simple + stable) ----
  int pendingAttentionCountForCaptain() {
    return PlannerRepo.instance.periods
        .where((p) => p.status != PlannerStatus.approved)
        .length;
  }

  String summaryForCaptain() {
    final ps = PlannerRepo.instance.periods;
    if (ps.isEmpty) return "";

    final p = ps.first;
    return "Latest period: ${p.mode.label} • "
        "${_fmtDate(p.start)} → ${_fmtDate(p.end)} • ${p.status.name}";
  }

  static String _fmtDate(DateTime d) =>
      "${d.year.toString().padLeft(4, '0')}-"
      "${d.month.toString().padLeft(2, '0')}-"
      "${d.day.toString().padLeft(2, '0')}";
}
