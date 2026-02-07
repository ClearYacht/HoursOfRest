// lib/modules/crew_watch_planner/planner_repo.dart

import 'dart:math';
import 'package:flutter/foundation.dart';

import '../crew_list/crew_list_models.dart';
import '../crew_list/crew_list_repo.dart';
import 'planner_models.dart';

/// Optional integration hook (e.g. Hours of Rest auto-population).
/// Keeps modules decoupled: Planner does NOT import HoR.
typedef OnPlannerPeriodApproved = void Function(PlannerPeriod period);

@immutable
class CharterGenerationIssue {
  final String periodId;
  final String deptPlanId;
  final String dateKey; // yyyy-mm-dd (start day of the slot)
  final CharterSlotType slotType;
  final String slotLabel;
  final int requiredCrew;
  final int assignedCrew;

  const CharterGenerationIssue({
    required this.periodId,
    required this.deptPlanId,
    required this.dateKey,
    required this.slotType,
    required this.slotLabel,
    required this.requiredCrew,
    required this.assignedCrew,
  });
}

/// Simple interval model for export (HoR can consume this easily)
@immutable
class PlannerWorkInterval {
  final DateTime start;
  final DateTime end;

  const PlannerWorkInterval({required this.start, required this.end});
}

// ---------------------------------------------------------------------------
// OFF-CHARTER: Cover requests + manual edits (repo-level)
// ---------------------------------------------------------------------------

enum OffCharterCoverStatus { pending, approved, rejected }

@immutable
class OffCharterCoverRequest {
  final String id;
  final String periodId;
  final String dateKey; // yyyy-mm-dd

  /// The original person who was assigned the watch (who still keeps the tile)
  final String originalCrewId;

  /// The person offering to cover (who will get an extra tile if approved)
  final String coveringCrewId;

  final String reason;

  final OffCharterCoverStatus status;
  final DateTime createdAt;
  final String createdByCrewId;

  final DateTime? decidedAt;
  final String? decidedByCrewId;

  const OffCharterCoverRequest({
    required this.id,
    required this.periodId,
    required this.dateKey,
    required this.originalCrewId,
    required this.coveringCrewId,
    required this.reason,
    required this.status,
    required this.createdAt,
    required this.createdByCrewId,
    this.decidedAt,
    this.decidedByCrewId,
  });

  OffCharterCoverRequest copyWith({
    OffCharterCoverStatus? status,
    DateTime? decidedAt,
    String? decidedByCrewId,
  }) {
    return OffCharterCoverRequest(
      id: id,
      periodId: periodId,
      dateKey: dateKey,
      originalCrewId: originalCrewId,
      coveringCrewId: coveringCrewId,
      reason: reason,
      status: status ?? this.status,
      createdAt: createdAt,
      createdByCrewId: createdByCrewId,
      decidedAt: decidedAt ?? this.decidedAt,
      decidedByCrewId: decidedByCrewId ?? this.decidedByCrewId,
    );
  }
}

@immutable
class PlannerRepoEvent {
  final String type; // e.g. "offcharter_cover_requested"
  final String title;
  final String message;
  final List<String> targetCrewIds;

  const PlannerRepoEvent({
    required this.type,
    required this.title,
    required this.message,
    required this.targetCrewIds,
  });
}

class PlannerRepo extends ChangeNotifier {
  PlannerRepo._();
  static final PlannerRepo instance = PlannerRepo._();

  OnPlannerPeriodApproved? onPeriodApproved;

  void Function(PlannerRepoEvent event)? onEvent;

  final List<PlannerPeriod> _periods = [];
  final List<DepartmentPlan> _deptPlans = [];
  final List<PlannerShift> _shifts = [];

  // ---------------------------------------------------------------------------
  // ON-CHARTER: Manual overrides (tap-to-add/remove blocks)
  // deptPlanId -> crewId -> dateKey -> List<PlannerWorkInterval>
  // ---------------------------------------------------------------------------
  final Map<String, Map<String, Map<String, List<PlannerWorkInterval>>>>
  _manualCharterBlocksByDeptPlan =
      <String, Map<String, Map<String, List<PlannerWorkInterval>>>>{};

  // ---------------------------------------------------------------------------
  // CAPTAIN SETTINGS (global defaults)
  // ---------------------------------------------------------------------------

  /// Captain-only setting:
  /// If true, newly created off-charter periods default to separate engineering rota.
  bool _captainOffCharterSeparateEngineering = false;

  bool get captainOffCharterSeparateEngineering =>
      _captainOffCharterSeparateEngineering;

  void setCaptainOffCharterSeparateEngineering(
    bool v, {
    bool applyToExistingPeriods = true,
  }) {
    _captainOffCharterSeparateEngineering = v;

    if (applyToExistingPeriods) {
      // Apply to ALL existing off-charter weekly plans and regenerate
      for (final p in _periods) {
        if (p.mode != PlannerMode.offCharterWeekly) continue;

        final plan = _offCharterPlans[p.id];
        if (plan == null) continue;

        _offCharterPlans[p.id] = OffCharterWatchPlan(
          id: plan.id,
          startDate: plan.startDate,
          endDate: plan.endDate,
          includeCaptain: plan.includeCaptain,
          separateEngineeringWatch: v,
          rollingOrderCrewIds: plan.rollingOrderCrewIds,
          assignedMainWatchByDate: plan.assignedMainWatchByDate,
          assignedEngineeringWatchByDate: v
              ? plan.assignedEngineeringWatchByDate
              : const {},
          createdAt: plan.createdAt,
          createdByName: plan.createdByName,
        );

        // If turning ON and we don't have an engineering pool order yet, seed it
        if (v && (_offEngineeringPoolOrderByPeriod[p.id] ?? const []).isEmpty) {
          final engineers = _eligibleEngineeringCrewIds(
            includeCaptain: plan.includeCaptain,
          );
          _offEngineeringPoolOrderByPeriod[p.id] = engineers;
        }

        regenerateOffCharter(p.id);
      }
    }

    notifyListeners();
  }

  /// Captain-only setting:
  /// If true, newly created off-charter periods default to include Captain in rota.
  bool _captainOffCharterIncludeCaptain = false;

  bool get captainOffCharterIncludeCaptain => _captainOffCharterIncludeCaptain;

  void setCaptainOffCharterIncludeCaptain(
    bool v, {
    bool applyToExistingPeriods = true,
  }) {
    _captainOffCharterIncludeCaptain = v;

    if (applyToExistingPeriods) {
      for (final p in _periods) {
        if (p.mode != PlannerMode.offCharterWeekly) continue;

        // setOffIncludeCaptain updates plan + regenerates
        setOffIncludeCaptain(p.id, v);
      }
    }

    notifyListeners();
  }

  /// Captain setting:
  /// If true, FO can approve watch cover requests (otherwise Captain only).
  bool _captainAllowFOApproveWatchCover = false;
  bool get captainAllowFOApproveWatchCover => _captainAllowFOApproveWatchCover;

  void setCaptainAllowFOApproveWatchCover(bool v) {
    _captainAllowFOApproveWatchCover = v;
    notifyListeners();
  }

  /// Captain setting:
  /// If true, off-charter schedules can be edited (Captain always; FO only if approved per period too).
  bool _captainAllowOffCharterEdits = false;
  bool get captainAllowOffCharterEdits => _captainAllowOffCharterEdits;

  void setCaptainAllowOffCharterEdits(bool v) {
    _captainAllowOffCharterEdits = v;
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // ON-CHARTER DAY TEMPLATES (per department plan)
  // ---------------------------------------------------------------------------

  final Map<String, CharterDayTemplate> _charterTemplatesByDeptPlan = {};

  // deptPlanId -> generator config
  final Map<String, CharterGeneratorConfig> _charterGenConfigByDeptPlan = {};

  // deptPlanId -> last generation issues (shortages) for on-charter generation
  final Map<String, List<CharterGenerationIssue>> _charterGenIssuesByDeptPlan =
      {};

  List<CharterGenerationIssue> generationIssuesForDeptPlan(String deptPlanId) {
    return List.unmodifiable(
      _charterGenIssuesByDeptPlan[deptPlanId] ?? const [],
    );
  }

  void clearGenerationIssuesForDeptPlan(String deptPlanId) {
    _charterGenIssuesByDeptPlan.remove(deptPlanId);
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // SUBMISSION + APPROVAL STATE (per period)
  // ---------------------------------------------------------------------------

  // periodId -> set of departments submitted to captain
  final Map<String, Set<Department>> _submittedDeptsByPeriod = {};

  // periodId -> set of departments approved by captain
  final Map<String, Set<Department>> _approvedDeptsByPeriod = {};

  // periodId -> off-charter submitted/approved flags
  final Set<String> _offCharterSubmittedPeriods = {};
  final Set<String> _offCharterApprovedPeriods = {};

  // periodId -> set of departments rejected by captain
  final Map<String, Set<Department>> _rejectedDeptsByPeriod = {};

  // periodId -> optional captain rejection note per dept (latest)
  final Map<String, Map<Department, String>> _deptRejectionNoteByPeriod = {};

  // off-charter rejected flags + note (latest)
  final Set<String> _offCharterRejectedPeriods = {};
  final Map<String, String> _offCharterRejectionNoteByPeriod = {};

  bool isDeptApproved(String periodId, Department dept) =>
      _approvedDeptsByPeriod[periodId]?.contains(dept) ?? false;

  bool isDeptRejected(String periodId, Department dept) =>
      _rejectedDeptsByPeriod[periodId]?.contains(dept) ?? false;

  String? deptRejectionNote(String periodId, Department dept) =>
      _deptRejectionNoteByPeriod[periodId]?[dept];

  bool isOffCharterRejected(String periodId) =>
      _offCharterRejectedPeriods.contains(periodId);

  String? offCharterRejectionNote(String periodId) =>
      _offCharterRejectionNoteByPeriod[periodId];

  void submitDeptPlanToCaptain({
    required String periodId,
    required Department dept,
  }) {
    final set = _submittedDeptsByPeriod.putIfAbsent(
      periodId,
      () => <Department>{},
    );
    set.add(dept);
    notifyListeners();
  }

  void approveDeptPlan({
    required String periodId,
    required Department dept,
    String? decidedByCrewId, // optional
  }) {
    // approving clears any rejection state
    _rejectedDeptsByPeriod[periodId]?.remove(dept);
    _deptRejectionNoteByPeriod[periodId]?.remove(dept);

    final set = _approvedDeptsByPeriod.putIfAbsent(
      periodId,
      () => <Department>{},
    );
    set.add(dept);

    // ---------------------------------------------------------------------------
    // PUBLISH NOTIFICATIONS (used when Captain approves)
    // - These go to ALL crew who are on the approved watch list
    // - They feed NotificationStore (7-day inbox) via main.dart PlannerRepo.onEvent
    // ---------------------------------------------------------------------------

    _emitHodNotification(
      type: "oncharter_dept_approved",
      title: "Department plan approved",
      message: "${dept.label} plan approved for period $periodId.",
      dept: dept,
    );

    // ✅ PUBLISH to everyone assigned in this department plan
    final targets = _assignedCrewIdsForOnCharterDept(
      periodId: periodId,
      dept: dept,
    );

    _emitSchedulePublished(
      type: "oncharter_schedule_published",
      title: "Watch schedule published",
      message: "${dept.label} schedule approved. Check 'My planned schedule'.",
      targetCrewIds: targets,
    );

    notifyListeners();
  }

  void rejectDeptPlan({
    required String periodId,
    required Department dept,
    required String note,
    String? decidedByCrewId, // optional
  }) {
    // rejecting clears approval state
    _approvedDeptsByPeriod[periodId]?.remove(dept);

    final rej = _rejectedDeptsByPeriod.putIfAbsent(
      periodId,
      () => <Department>{},
    );
    rej.add(dept);

    final notes = _deptRejectionNoteByPeriod.putIfAbsent(
      periodId,
      () => <Department, String>{},
    );
    notes[dept] = note.trim();

    // IMPORTANT: allow dept to edit again by clearing submission
    final cur = Map<Department, bool>.from(
      _deptSubmittedByPeriod[periodId] ??
          {for (final d in Department.values) d: false},
    );
    cur[dept] = false;
    _deptSubmittedByPeriod[periodId] = cur;

    _emitHodNotification(
      type: "oncharter_dept_rejected",
      title: "Department plan rejected",
      message:
          "${dept.label} plan rejected for period $periodId. Note: ${note.trim()}",
      dept: dept,
    );

    notifyListeners();
  }

  bool isOffCharterSubmitted(String periodId) =>
      _offCharterSubmittedPeriods.contains(periodId);
  bool isOffCharterApproved(String periodId) =>
      _offCharterApprovedPeriods.contains(periodId);

  void submitOffCharterToCaptain(String periodId) {
    _offCharterSubmittedPeriods.add(periodId);
    notifyListeners();
  }

  void approveOffCharter(String periodId, {String? decidedByCrewId}) {
    _offCharterRejectedPeriods.remove(periodId);
    _offCharterRejectionNoteByPeriod.remove(periodId);

    _offCharterApprovedPeriods.add(periodId);

    // ✅ REMOVE LOCK AFTER APPROVAL:
    // Clear "submitted" so Captain/FO can keep editing easily.
    _offCharterSubmittedPeriods.remove(periodId);

    // notify all HoDs
    for (final d in Department.values) {
      _emitHodNotification(
        type: "offcharter_approved",
        title: "Off-charter watch approved",
        message: "Off-charter watch approved for period $periodId.",
        dept: d,
      );
    }

    // ✅ PUBLISH to everyone on the off-charter watch list
    final targets = _assignedCrewIdsForOffCharter(periodId: periodId);

    _emitSchedulePublished(
      type: "offcharter_schedule_published",
      title: "Watch schedule published",
      message: "Off-charter schedule approved. Check 'My planned schedule'.",
      targetCrewIds: targets,
    );

    notifyListeners();
  }

  void rejectOffCharter(
    String periodId, {
    required String note,
    String? decidedByCrewId,
  }) {
    _offCharterApprovedPeriods.remove(periodId);

    _offCharterRejectedPeriods.add(periodId);
    _offCharterRejectionNoteByPeriod[periodId] = note.trim();

    // unlock editing again by clearing “submitted”
    _offCharterSubmittedPeriods.remove(periodId);

    // notify all HoDs
    for (final d in Department.values) {
      _emitHodNotification(
        type: "offcharter_rejected",
        title: "Off-charter watch rejected",
        message:
            "Off-charter watch rejected for period $periodId. Note: ${note.trim()}",
        dept: d,
      );
    }

    notifyListeners();
  }

  // Convenience for Captain Dashboard tile chips
  Set<Department> submittedDeptsForPeriod(String periodId) =>
      Set<Department>.from(_submittedDeptsByPeriod[periodId] ?? const {});
  Set<Department> approvedDeptsForPeriod(String periodId) =>
      Set<Department>.from(_approvedDeptsByPeriod[periodId] ?? const {});

  // ---------------------------------------------------------------------------
  // OFF-CHARTER STORAGE (weekly watch)
  // ---------------------------------------------------------------------------

  /// periodId -> OffCharterWatchPlan snapshot (assignments by dateKey)
  final Map<String, OffCharterWatchPlan> _offCharterPlans = {};

  /// periodId -> dateKey -> [crewId, crewId, ...] punishment watches
  final Map<String, Map<String, List<String>>> _offPunishmentsByPeriod = {};

  /// periodId -> ordered crewIds for engineering pool rotation (only used when separateEngineeringWatch = true)
  final Map<String, List<String>> _offEngineeringPoolOrderByPeriod = {};

  // periodId -> ordered crewIds for MAIN watch rotation (custom order)
  final Map<String, List<String>> _offMainPoolOrderByPeriod = {};

  // periodId -> weekend rotation enabled?
  final Map<String, bool> _offWeekendRotationEnabledByPeriod = {};

  // periodId -> crewId that should be assigned on the FIRST weekend day of this period
  final Map<String, String?> _offWeekendStartCrewIdByPeriod = {};

  // periodId -> ordered crewIds for WEEKEND main watch rotation (custom order)
  final Map<String, List<String>> _offWeekendMainPoolOrderByPeriod = {};

  // periodId -> Captain has approved FO to reassign via drag/drop for this period
  final Map<String, bool> _offCaptainApprovedFOReassignByPeriod = {};

  // periodId -> Captain has approved FO to edit off-charter schedules for this period
  final Map<String, bool> _offCaptainApprovedFOEditsByPeriod = {};

  // periodId -> dateKey -> manual override for MAIN watch (non-cascading)
  final Map<String, Map<String, String>> _offManualMainOverrideByPeriod = {};

  // periodId -> dateKey -> manual override for ENGINEERING watch (non-cascading)
  final Map<String, Map<String, String>> _offManualEngineeringOverrideByPeriod =
      {};

  // periodId -> cover requests
  final Map<String, List<OffCharterCoverRequest>> _offCoverRequestsByPeriod =
      {};

  List<String> offEngineeringPoolOrder(String periodId) {
    return List<String>.from(
      _offEngineeringPoolOrderByPeriod[periodId] ?? const <String>[],
    );
  }

  void setOffEngineeringPoolForPeriod({
    required String periodId,
    required List<String> orderedCrewIds,
  }) {
    _offEngineeringPoolOrderByPeriod[periodId] = List<String>.from(
      orderedCrewIds,
    );
    notifyListeners();
  }

  // periodId -> ordered crewIds for WEEKEND rotation pool
  final Map<String, List<String>> _offWeekendPoolOrderByPeriod = {};

  bool offWeekendRotationEnabled(String periodId) =>
      _offWeekendRotationEnabledByPeriod[periodId] ?? false;

  String? offWeekendStartCrewId(String periodId) =>
      _offWeekendStartCrewIdByPeriod[periodId];

  void setOffWeekendStartCrewId({
    required String periodId,
    required String? crewId,
  }) {
    if (crewId == null || crewId.trim().isEmpty) {
      _offWeekendStartCrewIdByPeriod.remove(periodId);
    } else {
      _offWeekendStartCrewIdByPeriod[periodId] = crewId.trim();
    }
    regenerateOffCharter(periodId);
    notifyListeners();
  }

  List<String> offWeekendPoolOrder(String periodId) =>
      List<String>.from(_offWeekendPoolOrderByPeriod[periodId] ?? const []);

  void setOffWeekendRotationEnabled(String periodId, bool v) {
    _offWeekendRotationEnabledByPeriod[periodId] = v;
    regenerateOffCharter(periodId);
    notifyListeners();
  }

  void setOffWeekendPoolForPeriod({
    required String periodId,
    required List<String> orderedCrewIds,
  }) {
    _offWeekendPoolOrderByPeriod[periodId] = List<String>.from(orderedCrewIds);
    regenerateOffCharter(periodId);
    notifyListeners();
  }

  // ============================================================================
  // Off-charter • Engineering custom order
  // ============================================================================

  List<String> offEngineeringCustomOrder(String periodId) {
    return List<String>.from(
      _offEngineeringPoolOrderByPeriod[periodId] ?? const <String>[],
    );
  }

  void setOffEngineeringCustomOrder(String periodId, List<String> crewIds) {
    _offEngineeringPoolOrderByPeriod[periodId] = List<String>.from(crewIds);
    notifyListeners();
  }

  /// Engineering eligible crewIds for THIS period (respects includeCaptain + onboard/leave/watchEligible)
  List<String> offEligibleEngineeringCrewIdsForPeriod(String periodId) {
    final includeCaptain = offIncludeCaptain(periodId);

    final crewAll = CrewListRepo.instance.getAll(includeInactive: true);

    bool isCaptain(CrewMember c) {
      final p = c.position.trim().toLowerCase();
      return p == "captain" || p.contains("captain");
    }

    bool eligibleBase(CrewMember c) {
      if (!c.isActive) return false;
      if (!c.isOnBoard) return false;
      if (c.isOnLeave) return false;
      if (!c.watchEligible) return false;
      if (!includeCaptain && isCaptain(c)) return false;
      return true;
    }

    final eng = crewAll
        .where((c) => c.department == Department.engineering)
        .where(eligibleBase)
        .map((c) => c.id)
        .toList();

    return eng;
  }

  // ---------------------------------------------------------------------------
  // ON-CHARTER SUBMISSIONS (HoD -> Captain)
  // periodId -> department -> submitted?
  // ---------------------------------------------------------------------------
  final Map<String, Map<Department, bool>> _deptSubmittedByPeriod = {};

  // ---------------------------------------------------------------------------
  // PERIODS + SHIFTS
  // ---------------------------------------------------------------------------

  /// Always return a sorted COPY (newest first).
  /// Never call sort() on an unmodifiable list.
  List<PlannerPeriod> get periods {
    final copy = List<PlannerPeriod>.from(_periods);
    copy.sort((a, b) => b.start.compareTo(a.start));
    return List.unmodifiable(copy);
  }

  List<DepartmentPlan> deptPlansFor(String periodId) {
    return _deptPlans
        .where((d) => d.periodId == periodId)
        .toList(growable: false);
  }

  List<PlannerShift> shiftsForDeptPlan(String deptPlanId) {
    final copy = _shifts
        .where((s) => s.departmentPlanId == deptPlanId)
        .toList();
    copy.sort((a, b) => a.start.compareTo(b.start));
    return List.unmodifiable(copy);
  }

  // ===========================================================================
  // DEPARTMENT SUBMISSION STATE (HoD → Captain)
  // ===========================================================================

  /// Returns a map like: { Department.deck: true, Department.interior: false }
  Map<Department, bool> deptSubmissionsForPeriod(String periodId) {
    final stored = _deptSubmittedByPeriod[periodId];
    if (stored == null) {
      return {for (final d in Department.values) d: false};
    }
    return Map<Department, bool>.from(stored);
  }

  /// Has THIS department submitted for THIS period?
  bool isDeptSubmitted(String periodId, Department dept) {
    return _deptSubmittedByPeriod[periodId]?[dept] ?? false;
  }

  /// Mark a department as submitted
  void submitDeptPlan({required String periodId, required Department dept}) {
    final current = Map<Department, bool>.from(
      _deptSubmittedByPeriod[periodId] ??
          {for (final d in Department.values) d: false},
    );

    current[dept] = true;
    _deptSubmittedByPeriod[periodId] = current;

    notifyListeners();
  }

  /// All shifts that overlap the given period window (across all dept plans).
  List<PlannerShift> shiftsForPeriod(String periodId) {
    final period = _periods.firstWhere(
      (p) => p.id == periodId,
      orElse: () => throw StateError("Period not found: $periodId"),
    );

    final list = _shifts.where((s) {
      return s.start.isBefore(period.end) && s.end.isAfter(period.start);
    }).toList();

    list.sort((a, b) => a.start.compareTo(b.start));
    return List.unmodifiable(list);
  }

  void createPeriod({
    required PlannerMode mode,
    required DateTime start,
    required DateTime end,
    required String createdBy,
  }) {
    final periodId = _newId();

    final normalizedStart = (mode == PlannerMode.onCharter)
        ? DateTime(start.year, start.month, start.day) // 00:00
        : start;

    final normalizedEnd = (mode == PlannerMode.onCharter)
        ? DateTime(end.year, end.month, end.day, 23, 59, 59, 999) // end of day
        : end;

    _periods.add(
      PlannerPeriod(
        id: periodId,
        mode: mode,
        start: normalizedStart,
        end: normalizedEnd,
        status: PlannerStatus.draft,
        createdBy: createdBy,
      ),
    );

    // Dept plans only relevant for on-charter department shift planning
    if (mode == PlannerMode.onCharter) {
      for (final d in Department.values) {
        _deptPlans.add(
          DepartmentPlan(id: _newId(), periodId: periodId, department: d),
        );
      }
    }

    // Seed submission state for this period (all not submitted)
    _deptSubmittedByPeriod[periodId] = {
      for (final d in Department.values) d: false,
    };

    // Seed an off-charter plan snapshot so screens can query it immediately
    if (mode == PlannerMode.offCharterWeekly) {
      _ensureOffCharterPlanExists(
        periodId: periodId,
        createdByName: createdBy,
        includeCaptain: _captainOffCharterIncludeCaptain,
        separateEngineering: _captainOffCharterSeparateEngineering,
      );
      regenerateOffCharter(periodId);
    }

    notifyListeners();
  }

  void approvePeriod(String periodId) {
    final idx = _periods.indexWhere((p) => p.id == periodId);
    if (idx == -1) return;

    final approved = _periods[idx].copyWith(status: PlannerStatus.approved);
    _periods[idx] = approved;

    try {
      // ✅ Notify external modules (HoR) without importing them.
      onPeriodApproved?.call(approved);
    } catch (e, st) {
      debugPrint("❌ approvePeriod -> onPeriodApproved crashed: $e\n$st");
    }

    notifyListeners();
  }

  /// UI helper: reassign a shift so it is assigned to exactly ONE crew member.
  /// Used by the department calendar tap-to-assign UI.
  void reassignShiftSingleCrew({
    required String shiftId,
    required String crewId,
  }) {
    final idx = _shifts.indexWhere((s) => s.id == shiftId);
    if (idx == -1) return;

    final old = _shifts[idx];

    _shifts[idx] = PlannerShift(
      id: old.id,
      departmentPlanId: old.departmentPlanId,
      start: old.start,
      end: old.end,
      label: old.label,
      assignedCrewIds: <String>[crewId],
    );

    notifyListeners();
  }

  void addShift({
    required String departmentPlanId,
    required DateTime start,
    required DateTime end,
    required String label,
    required List<String> crewIds,
  }) {
    _shifts.add(
      PlannerShift(
        id: _newId(),
        departmentPlanId: departmentPlanId,
        start: start,
        end: end,
        label: label,
        assignedCrewIds: List<String>.from(crewIds),
      ),
    );

    notifyListeners();
  }

  void deleteShiftsForDeptPlanInRange({
    required String deptPlanId,
    required DateTime start,
    required DateTime end,
  }) {
    _shifts.removeWhere((s) {
      if (s.departmentPlanId != deptPlanId) return false;
      final overlaps = s.start.isBefore(end) && s.end.isAfter(start);
      return overlaps;
    });
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // ON-CHARTER DAY TEMPLATE API
  // ---------------------------------------------------------------------------

  CharterDayTemplate getOrCreateCharterTemplate({
    required DepartmentPlan deptPlan,
  }) {
    final existing = _charterTemplatesByDeptPlan[deptPlan.id];
    if (existing != null) return existing;

    final created = CharterDayTemplate(
      id: _newId(),
      departmentPlanId: deptPlan.id,
      slots: const [],
    );

    _charterTemplatesByDeptPlan[deptPlan.id] = created;
    return created;
  }

  void upsertCharterTemplate({
    required String deptPlanId,
    required CharterDayTemplate template,
  }) {
    _charterTemplatesByDeptPlan[deptPlanId] = template;
  }

  CharterGeneratorConfig getOrCreateCharterGeneratorConfig({
    required DepartmentPlan deptPlan,
  }) {
    final existing = _charterGenConfigByDeptPlan[deptPlan.id];
    if (existing != null) return existing;

    final config = CharterGeneratorConfig(
      deptPlanId: deptPlan.id,
      includedCrewIds: const [],
      rotateEnabled: true,
      rotateEveryDays: 1,
      nightRotationEnabled: false,
      nightRotateEveryDays: 1,
      nightWatchCrewId: null,
      minDutyHoursPerDay: 8,
      strategy: CharterRotationStrategy.rotateAllEvenly,
      headcount: 0,
      generateUnassignedOnly: false,
    );

    _charterGenConfigByDeptPlan[deptPlan.id] = config;
    notifyListeners();
    return config;
  }

  void upsertCharterGeneratorConfig({
    required String deptPlanId,
    required CharterGeneratorConfig config,
  }) {
    _charterGenConfigByDeptPlan[deptPlanId] = config;
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // ON-CHARTER GENERATION (Rest-aware + PHASE-STABLE DUTIES)
  // ---------------------------------------------------------------------------

  /// Rest rule (your requirement):
  /// - must have at least one continuous 8h rest gap in any rolling 24h window
  ///
  /// We enforce this as:
  /// - must have at least one continuous 8h gap in ANY rolling 24h window
  ///
  /// IMPORTANT CHANGE (your request):
  /// - Crew are fixed to the SAME slot type for a whole PHASE (phaseLengthDays)
  /// - Night crew are fixed for the ENTIRE period
  /// - We DO NOT swap people day-by-day to “make it work”. If fixed crew can't staff due to rest,
  ///   we record a shortage instead.
  ///
  /// Returns true only if the schedule was fully staffed.
  bool generateOnCharterSuggestedSchedule({
    required String periodId,
    required String deptPlanId,
  }) {
    final period = _periods.firstWhere(
      (p) => p.id == periodId,
      orElse: () => throw StateError("Period not found: $periodId"),
    );
    if (period.mode != PlannerMode.onCharter) return false;

    final template = _charterTemplatesByDeptPlan[deptPlanId];
    if (template == null || template.slots.isEmpty) return false;

    final config = _charterGenConfigByDeptPlan[deptPlanId];
    if (config == null || config.includedCrewIds.isEmpty) return false;

    // Validate crew IDs still exist
    final crewRepo = CrewListRepo.instance.getAll(includeInactive: true);
    final existingIds = crewRepo.map((c) => c.id).toSet();
    final fullPool = config.includedCrewIds
        .where(existingIds.contains)
        .toList();

    final pool = (config.headcount > 0 && config.headcount < fullPool.length)
        ? fullPool.take(config.headcount).toList()
        : fullPool;
    if (pool.isEmpty) return false;

    // Reset previous issues for this dept plan
    _charterGenIssuesByDeptPlan[deptPlanId] = <CharterGenerationIssue>[];

    // Clear existing shifts for this dept plan within the charter period
    deleteShiftsForDeptPlanInRange(
      deptPlanId: deptPlanId,
      start: period.start,
      end: period.end,
    );

    final startDay = DateTime(
      period.start.year,
      period.start.month,
      period.start.day,
    );
    final endDay = DateTime(period.end.year, period.end.month, period.end.day);

    final bool hasNightTemplate = template.slots.any(
      (s) => s.type == CharterSlotType.night && s.requiredCrew > 0,
    );

    // ------------------------------------------------------------------
    // HARD RULES (your requirements)
    // ------------------------------------------------------------------
    const int minContinuousRestMinutes = 8 * 60; // 8h straight break in any 24h
    const int maxWorkChunkMinutes = 6 * 60; // max continuous work chunk
    const int minBreakMinutes = 60; // minimum break between chunks

    // ---- rest tracking (interval based) ----
    final Map<String, List<_Interval>> intervalsByCrew = {
      for (final id in pool) id: <_Interval>[],
    };
    final Map<String, int> totalAssignedMinutesByCrew = {
      for (final id in pool) id: 0,
    };

    int _overlapMinutes(
      DateTime aStart,
      DateTime aEnd,
      DateTime bStart,
      DateTime bEnd,
    ) {
      final s = aStart.isAfter(bStart) ? aStart : bStart;
      final e = aEnd.isBefore(bEnd) ? aEnd : bEnd;
      if (!e.isAfter(s)) return 0;
      return e.difference(s).inMinutes;
    }

    bool _respectsHardRules(
      String crewId,
      DateTime shiftStart,
      DateTime shiftEnd, {
      required CharterSlotType candidateType,
    }) {
      final existing = intervalsByCrew[crewId] ?? const <_Interval>[];
      final candidate = _Interval(shiftStart, shiftEnd, candidateType);

      // Combine
      final all = <_Interval>[...existing, candidate]
        ..sort((a, b) => a.start.compareTo(b.start));

      // Merge intervals BUT treat gaps < 1h as "no real break"
      // This enforces: breaks must be >= 1h.
      final merged = <_Interval>[];
      for (final it in all) {
        if (merged.isEmpty) {
          merged.add(it);
        } else {
          final last = merged.last;

          final gapMinutes = it.start.difference(last.end).inMinutes;

          // If overlapping OR break is too short (< 1h), merge into one continuous work chunk
          if (!it.start.isAfter(last.end) || gapMinutes < minBreakMinutes) {
            final newEnd = it.end.isAfter(last.end) ? it.end : last.end;
            merged[merged.length - 1] = _Interval(
              last.start,
              newEnd,
              last.type,
            );
          } else {
            merged.add(it);
          }
        }
      }

      // Hard rule: no continuous work chunk > 6h
      for (final it in merged) {
        final dur = it.end.difference(it.start).inMinutes;
        if (dur > maxWorkChunkMinutes) return false;
      }

      // Hard rule: must have >= 8h continuous rest in ANY rolling 24h window.
      // We check a few relevant windows around the candidate start/end.
      final checkStarts = <DateTime>{
        candidate.start.subtract(const Duration(hours: 24)),
        candidate.start,
        candidate.end.subtract(const Duration(hours: 24)),
        candidate.end,
      };

      for (final windowStart in checkStarts) {
        final windowEnd = windowStart.add(const Duration(hours: 24));

        // Clip work to the window
        final work = <_Interval>[];
        for (final it in merged) {
          final s = it.start.isAfter(windowStart) ? it.start : windowStart;
          final e = it.end.isBefore(windowEnd) ? it.end : windowEnd;
          if (e.isAfter(s)) work.add(_Interval(s, e, it.type));
        }
        work.sort((a, b) => a.start.compareTo(b.start));

        // Scan for a continuous rest gap >= 8h
        DateTime cursor = windowStart;
        bool hasRest = false;

        for (final it in work) {
          final gap = it.start.difference(cursor).inMinutes;
          if (gap >= minContinuousRestMinutes) {
            hasRest = true;
            break;
          }
          cursor = it.end;
        }

        if (!hasRest) {
          final tailGap = windowEnd.difference(cursor).inMinutes;
          if (tailGap >= minContinuousRestMinutes) hasRest = true;
        }

        if (!hasRest) return false;
      }

      return true;
    }

    void _applyInterval(
      String crewId,
      DateTime shiftStart,
      DateTime shiftEnd,
      CharterSlotType type,
    ) {
      final mins = shiftEnd.difference(shiftStart).inMinutes;
      if (mins <= 0) return;
      intervalsByCrew
          .putIfAbsent(crewId, () => <_Interval>[])
          .add(_Interval(shiftStart, shiftEnd, type));
      totalAssignedMinutesByCrew[crewId] =
          (totalAssignedMinutesByCrew[crewId] ?? 0) + mins;
    }

    int _minutesWorkedOnDay(String crewId, DateTime dayStart) {
      final dayEndExclusive = dayStart.add(const Duration(days: 1));
      final list = intervalsByCrew[crewId] ?? const <_Interval>[];

      int mins = 0;
      for (final it in list) {
        final s = it.start.isAfter(dayStart) ? it.start : dayStart;
        final e = it.end.isBefore(dayEndExclusive) ? it.end : dayEndExclusive;
        if (e.isAfter(s)) mins += e.difference(s).inMinutes;
      }
      return mins;
    }

    Set<String> _crewWorkingDuringNight(DateTime start, DateTime end) {
      final working = <String>{};
      for (final entry in intervalsByCrew.entries) {
        final crewId = entry.key;
        for (final it in entry.value) {
          if (it.type != CharterSlotType.night) continue;
          if (_overlapMinutes(it.start, it.end, start, end) > 0) {
            working.add(crewId);
            break;
          }
        }
      }
      return working;
    }

    List<MapEntry<DateTime, DateTime>> _splitIntoSegments(
      DateTime start,
      DateTime end,
    ) {
      final out = <MapEntry<DateTime, DateTime>>[];
      var s = start;

      while (s.isBefore(end)) {
        var e = s.add(const Duration(minutes: maxWorkChunkMinutes));
        if (e.isAfter(end)) e = end;
        out.add(MapEntry(s, e));
        s = e;
      }
      return out;
    }

    List<String> _sortedByFairness(Iterable<String> ids) {
      final list = ids.toList();
      list.sort((a, b) {
        final ma = totalAssignedMinutesByCrew[a] ?? 0;
        final mb = totalAssignedMinutesByCrew[b] ?? 0;
        return ma.compareTo(mb);
      });
      return list;
    }

    // slot ordering (night first, then by strategy)
    List<CharterTimeSlot> orderedSlots() {
      final slots = List<CharterTimeSlot>.from(template.slots);

      int weight(CharterTimeSlot s) {
        if (s.type == CharterSlotType.night) return -100;
        if (config.strategy != CharterRotationStrategy.busyPriority) return 0;

        switch (s.type) {
          case CharterSlotType.busy:
            return 0;
          case CharterSlotType.quiet:
            return 1;
          case CharterSlotType.normal:
            return 2;
          case CharterSlotType.night:
            return -100;
        }
      }

      int rank(CharterSlotType t) {
        switch (t) {
          case CharterSlotType.night:
            return 0;
          case CharterSlotType.busy:
            return 1;
          case CharterSlotType.quiet:
            return 2;
          case CharterSlotType.normal:
            return 3;
        }
      }

      slots.sort((a, b) {
        final wa = weight(a);
        final wb = weight(b);
        if (wa != wb) return wa.compareTo(wb);
        final sm = a.startMinutes.compareTo(b.startMinutes);
        if (sm != 0) return sm;
        return rank(a.type).compareTo(rank(b.type));
      });

      return slots;
    }

    // -----------------------------
    // ✅ PHASE ASSIGNMENTS (FIXED)
    // -----------------------------

    final slotsByType = <CharterSlotType, int>{
      for (final t in CharterSlotType.values) t: 0,
    };
    for (final s in template.slots) {
      final need = s.requiredCrew.clamp(0, 99);
      if (need > (slotsByType[s.type] ?? 0)) {
        slotsByType[s.type] = need;
      }
    }

    final phaseDays = (config.rotateEnabled ? config.rotateEveryDays : 9999)
        .clamp(1, 3650);

    // ✅ New rules
    const int minBlockMinutes = 4 * 60; // 4h
    final int minDutyPerDayMinutes =
        (config.minDutyHoursPerDay.clamp(0, 24)) * 60;

    // phaseIndex -> fixed assignment list per type
    final Map<int, Map<CharterSlotType, List<String>>> phaseAssignments = {};

    // Helper: your two dropdown selections (phase1/phase2)
    List<String> _fixedNightCrew() {
      final selected = config.nightWatchCrewId;
      if (selected != null && pool.contains(selected)) {
        return <String>[selected];
      }
      return const <String>[];
    }

    Map<CharterSlotType, List<String>> _buildPhaseAssignment(int phaseIndex) {
      // Rotate start point per phase to make phases differ
      final rotated = List<String>.from(pool);
      if (rotated.isNotEmpty) {
        final offset = phaseIndex % rotated.length;
        final head = rotated.sublist(offset);
        final tail = rotated.sublist(0, offset);
        rotated
          ..clear()
          ..addAll(head)
          ..addAll(tail);
      }

      // Reserve fixed night crew for this phase
      final fixedNight = _fixedNightCrew();
      final reserved = fixedNight.toSet();

      // Fill each type with a fixed list for this phase (same people every day in that phase)
      List<String> takeFromRotated(int n, {required Set<String> exclude}) {
        final out = <String>[];
        for (final id in rotated) {
          if (out.length >= n) break;
          if (exclude.contains(id)) continue;
          if (out.contains(id)) continue;
          out.add(id);
        }
        return out;
      }

      final needNight = min(
        1,
        (slotsByType[CharterSlotType.night] ?? 0).clamp(0, 99),
      );
      final needBusy = (slotsByType[CharterSlotType.busy] ?? 0).clamp(0, 99);
      final needQuiet = (slotsByType[CharterSlotType.quiet] ?? 0).clamp(0, 99);
      final needNormal = (slotsByType[CharterSlotType.normal] ?? 0).clamp(
        0,
        99,
      );

      // Night: use selected crew first, then top-up from rotated if needed
      final night = <String>[
        ...fixedNight.take(needNight),
        ...takeFromRotated(
          (needNight - fixedNight.length).clamp(0, 99),
          exclude: reserved,
        ),
      ].take(needNight).toList(growable: false);

      final excludeForDay = <String>{...night};

      final busy = takeFromRotated(needBusy, exclude: excludeForDay);
      excludeForDay.addAll(busy);

      final quiet = takeFromRotated(needQuiet, exclude: excludeForDay);
      excludeForDay.addAll(quiet);

      final normal = takeFromRotated(needNormal, exclude: excludeForDay);

      return {
        CharterSlotType.night: night,
        CharterSlotType.busy: busy,
        CharterSlotType.quiet: quiet,
        CharterSlotType.normal: normal,
      };
    }

    bool shortage = false;

    DateTime day = startDay;
    int dayCount = 0;

    while (!day.isAfter(endDay)) {
      final phaseIndex = (dayCount ~/ phaseDays);

      final assignment = phaseAssignments.putIfAbsent(
        phaseIndex,
        () => _buildPhaseAssignment(phaseIndex),
      );

      for (final slot in orderedSlots()) {
        final slotStart = DateTime(
          day.year,
          day.month,
          day.day,
        ).add(Duration(minutes: slot.startMinutes));
        var slotEnd = DateTime(
          day.year,
          day.month,
          day.day,
        ).add(Duration(minutes: slot.endMinutes));

        if (slot.spansMidnight) {
          slotEnd = slotEnd.add(const Duration(days: 1));
        }

        final shiftStart = slotStart.isBefore(period.start)
            ? period.start
            : slotStart;
        final shiftEnd = slotEnd.isAfter(period.end) ? period.end : slotEnd;
        if (!shiftEnd.isAfter(shiftStart)) continue;

        final neededTotal = slot.requiredCrew.clamp(0, 99);
        if (neededTotal == 0) continue;

        // ✅ Split the slot into <= 6h segments
        final segments = _splitIntoSegments(shiftStart, shiftEnd);

        // We will create shifts per segment (not one big shift)
        for (final seg in segments) {
          final segStart = seg.key;
          final segEnd = seg.value;
          if (!segEnd.isAfter(segStart)) continue;

          // Night overlap rule: already covered by night workers
          final alreadyInPool =
              (hasNightTemplate && slot.type != CharterSlotType.night)
              ? _crewWorkingDuringNight(
                  segStart,
                  segEnd,
                ).where(pool.contains).toSet()
              : <String>{};

          final remainingNeeded = (neededTotal - alreadyInPool.length).clamp(
            0,
            99,
          );
          final newlyAssigned = <String>[];

          if (remainingNeeded > 0) {
            // FIXED phase assignment first
            final fixedRaw = (assignment[slot.type] ?? const <String>[])
                .where(pool.contains)
                .toList(growable: false);

            // ✅ Fairness order: lowest minutes first
            final fixed = _sortedByFairness(fixedRaw);

            for (final id in fixed) {
              if (newlyAssigned.length >= remainingNeeded) break;
              if (alreadyInPool.contains(id)) continue;
              if (newlyAssigned.contains(id)) continue;

              if (_respectsHardRules(
                id,
                segStart,
                segEnd,
                candidateType: slot.type,
              )) {
                newlyAssigned.add(id);
                _applyInterval(id, segStart, segEnd, slot.type);
              }
            }

            // Top-up from remaining pool (excluding reserved night crew for day slots)
            final reservedNight =
                (assignment[CharterSlotType.night] ?? const <String>[]).toSet();

            // ✅ Fairness order: lowest minutes first
            final poolSorted = _sortedByFairness(pool);

            for (final c in poolSorted) {
              if (newlyAssigned.length >= remainingNeeded) break;
              if (alreadyInPool.contains(c)) continue;
              if (newlyAssigned.contains(c)) continue;

              if (slot.type != CharterSlotType.night &&
                  reservedNight.contains(c)) {
                continue;
              }

              if (_respectsHardRules(
                c,
                segStart,
                segEnd,
                candidateType: slot.type,
              )) {
                newlyAssigned.add(c);
                _applyInterval(c, segStart, segEnd, slot.type);
              }
            }
          }

          final effectiveAssignedCount =
              alreadyInPool.length + newlyAssigned.length;

          if (effectiveAssignedCount < neededTotal) {
            shortage = true;

            final issueLabel =
                "${slot.type.label} • ${_fmtHm(slot.startMinutes)}–${_fmtHm(slot.endMinutes)}"
                "${slot.spansMidnight ? " (next day)" : ""}";

            final issueDayKey = dateKey(
              DateTime(segStart.year, segStart.month, segStart.day),
            );

            final list =
                _charterGenIssuesByDeptPlan[deptPlanId] ??
                <CharterGenerationIssue>[];

            list.add(
              CharterGenerationIssue(
                periodId: periodId,
                deptPlanId: deptPlanId,
                dateKey: issueDayKey,
                slotType: slot.type,
                slotLabel: issueLabel,
                requiredCrew: neededTotal,
                assignedCrew: effectiveAssignedCount,
              ),
            );
            _charterGenIssuesByDeptPlan[deptPlanId] = list;

            // Still create the segment shift(s) for whoever we *did* assign
            // (optional: if you prefer not to, remove this and just continue)
          }

          final label =
              "${slot.type.label} • ${_fmtHm(slot.startMinutes)}–${_fmtHm(slot.endMinutes)}"
              "${slot.spansMidnight ? " (next day)" : ""}";

          final combinedCrew = <String>{
            ...alreadyInPool,
            ...newlyAssigned,
          }.toList(growable: false);

          if (config.generateUnassignedOnly) {
            addShift(
              departmentPlanId: deptPlanId,
              start: segStart,
              end: segEnd,
              label: label,
              crewIds: const [],
            );
          } else {
            for (final crewId in combinedCrew) {
              addShift(
                departmentPlanId: deptPlanId,
                start: segStart,
                end: segEnd,
                label: label,
                crewIds: <String>[crewId],
              );
            }
          }
        }
      }

      // ------------------------------------------------------------------
      // ✅ DAILY TOP-UP PASS
      // Ensure each crew member gets at least 8h duty per day,
      // using blocks of >= 4h. Oversubscription is allowed.
      // ------------------------------------------------------------------
      final dayStart = DateTime(day.year, day.month, day.day);
      final dayEndExclusive = dayStart.add(const Duration(days: 1));

      // Start times for extra 4h blocks (simple + predictable)
      final topUpStarts = <int>[8 * 60, 12 * 60, 16 * 60, 20 * 60];

      for (final crewId in pool) {
        var worked = _minutesWorkedOnDay(crewId, dayStart);
        if (worked >= minDutyPerDayMinutes) continue;

        for (final startMin in topUpStarts) {
          if (worked >= minDutyPerDayMinutes) break;

          final extraStart = dayStart.add(Duration(minutes: startMin));
          final extraEnd = extraStart.add(
            const Duration(minutes: minBlockMinutes),
          );

          if (minDutyPerDayMinutes > 0) {
            // existing top-up code here
          }

          // Keep within the day boundary
          if (extraEnd.isAfter(dayEndExclusive)) continue;

          // Still enforce your 8h continuous rest rule
          if (!_respectsHardRules(
            crewId,
            extraStart,
            extraEnd,
            candidateType: CharterSlotType.normal,
          )) {
            continue;
          }

          // Apply interval + create a shift (per-crew)
          _applyInterval(crewId, extraStart, extraEnd, CharterSlotType.normal);

          addShift(
            departmentPlanId: deptPlanId,
            start: extraStart,
            end: extraEnd,
            label:
                "Extra duty • ${_fmtHm(startMin)}–${_fmtHm(startMin + minBlockMinutes)}",
            crewIds: <String>[crewId],
          );

          worked = _minutesWorkedOnDay(crewId, dayStart);
        }
      }

      day = day.add(const Duration(days: 1));
      dayCount++;
    }

    notifyListeners();
    return !shortage;
  }

  static String _fmtHm(int minutes) {
    final h = (minutes ~/ 60).clamp(0, 23);
    final m = (minutes % 60).clamp(0, 59);
    return "${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}";
  }

  /// All shifts assigned to a crew member within a specific period.
  /// (Across all department plans.)
  List<PlannerShift> shiftsForCrewInPeriod({
    required String periodId,
    required String crewId,
  }) {
    final period = _periods.firstWhere(
      (p) => p.id == periodId,
      orElse: () => throw StateError("Period not found: $periodId"),
    );

    final list = _shifts.where((s) {
      if (!s.assignedCrewIds.contains(crewId)) return false;
      // overlap with period window
      return s.start.isBefore(period.end) && s.end.isAfter(period.start);
    }).toList();

    list.sort((a, b) => a.start.compareTo(b.start));
    return List.unmodifiable(list);
  }

  /// Export work intervals for a crew member during a period.
  /// Optionally merges overlapping/touching intervals into clean blocks.
  List<PlannerWorkInterval> workIntervalsForCrewInPeriod({
    required String periodId,
    required String crewId,
    bool mergeOverlaps = true,
  }) {
    final shifts = shiftsForCrewInPeriod(periodId: periodId, crewId: crewId);

    final intervals =
        shifts
            .map((s) => PlannerWorkInterval(start: s.start, end: s.end))
            .where((it) => it.end.isAfter(it.start))
            .toList()
          ..sort((a, b) => a.start.compareTo(b.start));

    if (!mergeOverlaps || intervals.isEmpty) {
      return List.unmodifiable(intervals);
    }

    final merged = <PlannerWorkInterval>[];
    for (final it in intervals) {
      if (merged.isEmpty) {
        merged.add(it);
        continue;
      }
      final last = merged.last;
      // overlap or touching
      if (!it.start.isAfter(last.end)) {
        final end = it.end.isAfter(last.end) ? it.end : last.end;
        merged[merged.length - 1] = PlannerWorkInterval(
          start: last.start,
          end: end,
        );
      } else {
        merged.add(it);
      }
    }
    return List.unmodifiable(merged);
  }

  /// Group exported work intervals by day key (yyyy-mm-dd), useful for daily HoR entries.
  Map<String, List<PlannerWorkInterval>> workIntervalsByDayForCrewInPeriod({
    required String periodId,
    required String crewId,
  }) {
    final intervals = workIntervalsForCrewInPeriod(
      periodId: periodId,
      crewId: crewId,
    );

    final out = <String, List<PlannerWorkInterval>>{};
    for (final it in intervals) {
      // split at midnight boundaries
      DateTime cursor = it.start;
      while (cursor.isBefore(it.end)) {
        final dayStart = DateTime(cursor.year, cursor.month, cursor.day);
        final nextDayStart = dayStart.add(const Duration(days: 1));

        final segStart = cursor;
        final segEnd = it.end.isBefore(nextDayStart) ? it.end : nextDayStart;

        final key = dateKey(dayStart);
        out
            .putIfAbsent(key, () => <PlannerWorkInterval>[])
            .add(PlannerWorkInterval(start: segStart, end: segEnd));

        cursor = segEnd;
      }
    }

    // Sort each day's intervals
    for (final e in out.entries) {
      e.value.sort((a, b) => a.start.compareTo(b.start));
    }
    return out;
  }

  /// Toggle a manual charter block for a crew member.
  /// - If a matching block (same start/end) exists for that day, remove it.
  /// - Otherwise add it.
  /// Notes:
  /// - This does NOT delete generated shifts; it adds/removes extra blocks that UI can render.
  /// - UI should merge these blocks into the calendar view (recommended).
  void toggleManualCharterBlock({
    required String deptPlanId,
    required String crewId,
    required DateTime blockStart,
    required DateTime blockEnd,
    required CharterSlotType type,
  }) {
    if (!blockEnd.isAfter(blockStart)) return;

    final dayKey = dateKey(
      DateTime(blockStart.year, blockStart.month, blockStart.day),
    );

    final deptMap = _manualCharterBlocksByDeptPlan.putIfAbsent(
      deptPlanId,
      () => <String, Map<String, List<PlannerWorkInterval>>>{},
    );
    final crewMap = deptMap.putIfAbsent(
      crewId,
      () => <String, List<PlannerWorkInterval>>{},
    );
    final list = List<PlannerWorkInterval>.from(crewMap[dayKey] ?? const []);

    final idx = list.indexWhere(
      (it) =>
          it.start.isAtSameMomentAs(blockStart) &&
          it.end.isAtSameMomentAs(blockEnd),
    );

    if (idx != -1) {
      list.removeAt(idx);
    } else {
      list.add(PlannerWorkInterval(start: blockStart, end: blockEnd));
      list.sort((a, b) => a.start.compareTo(b.start));
    }

    if (list.isEmpty) {
      crewMap.remove(dayKey);
      if (crewMap.isEmpty) deptMap.remove(crewId);
    } else {
      crewMap[dayKey] = list;
    }

    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // OFF-CHARTER PUBLIC API (used by screens)
  // ---------------------------------------------------------------------------

  /// yyyy-mm-dd for date-only keys.
  static String dateKey(DateTime d) =>
      "${d.year.toString().padLeft(4, '0')}-"
      "${d.month.toString().padLeft(2, '0')}-"
      "${d.day.toString().padLeft(2, '0')}";

  OffCharterWatchPlan? offCharterPlanForPeriod(String periodId) =>
      _offCharterPlans[periodId];

  // ---------------------------------------------------------------------------
  // ON-CHARTER: Read manual override blocks for a single day
  // ---------------------------------------------------------------------------
  List<PlannerWorkInterval> manualCharterBlocksForDay({
    required String deptPlanId,
    required String crewId,
    required DateTime day,
  }) {
    final dayKey = dateKey(DateTime(day.year, day.month, day.day));

    final list =
        _manualCharterBlocksByDeptPlan[deptPlanId]?[crewId]?[dayKey] ??
        const [];

    return List.unmodifiable(list);
  }

  // ---------------------------------------------------------------------------
  // OFF-CHARTER: Captain per-period approvals (for FO actions)
  // ---------------------------------------------------------------------------

  bool offCaptainApprovedFOReassign(String periodId) =>
      _offCaptainApprovedFOReassignByPeriod[periodId] ?? false;

  bool offCaptainApprovedFOEdits(String periodId) =>
      _offCaptainApprovedFOEditsByPeriod[periodId] ?? false;

  void setOffCaptainApprovedFOReassign({
    required String periodId,
    required bool approved,
    required String decidedByCrewId, // captain id
  }) {
    _offCaptainApprovedFOReassignByPeriod[periodId] = approved;

    onEvent?.call(
      PlannerRepoEvent(
        type: "offcharter_fo_reassign_permission_changed",
        title: "Off-charter permissions updated",
        message: approved
            ? "FO may reassign off-charter watches for this period."
            : "FO reassign permission removed for this period.",
        targetCrewIds: const [],
      ),
    );

    notifyListeners();
  }

  void setOffCaptainApprovedFOEdits({
    required String periodId,
    required bool approved,
    required String decidedByCrewId, // captain id
  }) {
    _offCaptainApprovedFOEditsByPeriod[periodId] = approved;

    onEvent?.call(
      PlannerRepoEvent(
        type: "offcharter_fo_edit_permission_changed",
        title: "Off-charter permissions updated",
        message: approved
            ? "FO may edit off-charter schedules for this period."
            : "FO edit permission removed for this period.",
        targetCrewIds: const [],
      ),
    );

    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // OFF-CHARTER: Effective assignments (baseline + manual overrides)
  // ---------------------------------------------------------------------------

  String? offEffectiveMainAssignment({
    required String periodId,
    required DateTime day,
  }) {
    final key = dateKey(DateTime(day.year, day.month, day.day));
    final override = _offManualMainOverrideByPeriod[periodId]?[key];
    if (override != null && override.trim().isNotEmpty) return override;

    final plan = _offCharterPlans[periodId];
    return plan?.assignedMainWatchByDate[key];
  }

  String? offEffectiveEngineeringAssignment({
    required String periodId,
    required DateTime day,
  }) {
    final key = dateKey(DateTime(day.year, day.month, day.day));
    final override = _offManualEngineeringOverrideByPeriod[periodId]?[key];
    if (override != null && override.trim().isNotEmpty) return override;

    final plan = _offCharterPlans[periodId];
    return plan?.assignedEngineeringWatchByDate[key];
  }

  Map<String, String> offManualMainOverrides(String periodId) =>
      Map<String, String>.from(_offManualMainOverrideByPeriod[periodId] ?? {});

  Map<String, String> offManualEngineeringOverrides(String periodId) =>
      Map<String, String>.from(
        _offManualEngineeringOverrideByPeriod[periodId] ?? {},
      );

  /// Non-cascading manual set (this is what drag/drop should call)
  /// - Does NOT change the generated rota for future days
  /// - Triggers a repo event so UI can notify Captain + affected crew
  void setOffManualMainOverride({
    required String periodId,
    required DateTime day,
    required String crewId,
    required String changedByCrewId,
  }) {
    final key = dateKey(DateTime(day.year, day.month, day.day));
    final map = Map<String, String>.from(
      _offManualMainOverrideByPeriod[periodId] ?? const <String, String>{},
    );

    final previous = offEffectiveMainAssignment(periodId: periodId, day: day);
    map[key] = crewId;
    _offManualMainOverrideByPeriod[periodId] = map;

    onEvent?.call(
      PlannerRepoEvent(
        type: "offcharter_watch_reassigned",
        title: "Watch reassigned",
        message: "Main watch on $key changed.",
        targetCrewIds: <String>{
          if (previous != null) previous,
          crewId,
        }.toList(growable: false),
      ),
    );

    notifyListeners();
  }

  void clearOffManualMainOverride({
    required String periodId,
    required DateTime day,
    required String changedByCrewId,
  }) {
    final key = dateKey(DateTime(day.year, day.month, day.day));
    final map = Map<String, String>.from(
      _offManualMainOverrideByPeriod[periodId] ?? const <String, String>{},
    );
    if (!map.containsKey(key)) return;

    map.remove(key);
    _offManualMainOverrideByPeriod[periodId] = map;

    onEvent?.call(
      PlannerRepoEvent(
        type: "offcharter_manual_override_cleared",
        title: "Manual change removed",
        message: "Main watch override cleared for $key.",
        targetCrewIds: const [],
      ),
    );

    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // OFF-CHARTER: Watch cover requests (cover tile in addition to original)
  // ---------------------------------------------------------------------------

  List<OffCharterCoverRequest> offCoverRequests(String periodId) {
    final list = _offCoverRequestsByPeriod[periodId] ?? const [];
    return List.unmodifiable(list);
  }

  List<OffCharterCoverRequest> offApprovedCoversForDay({
    required String periodId,
    required DateTime day,
  }) {
    final key = dateKey(DateTime(day.year, day.month, day.day));
    final list = _offCoverRequestsByPeriod[periodId] ?? const [];
    return List.unmodifiable(
      list.where(
        (r) => r.dateKey == key && r.status == OffCharterCoverStatus.approved,
      ),
    );
  }

  /// Called by the COVERING person.
  /// UI decides who to notify (Captain always, FO if captainAllowFOApproveWatchCover).
  String requestOffCharterWatchCover({
    required String periodId,
    required DateTime day,
    required String coveringCrewId,
    required String reason,
    required String requestedByCrewId,
  }) {
    final key = dateKey(DateTime(day.year, day.month, day.day));

    final original = offEffectiveMainAssignment(periodId: periodId, day: day);
    if (original == null || original.trim().isEmpty) {
      return ""; // no assignment to cover
    }

    final req = OffCharterCoverRequest(
      id: _newId(),
      periodId: periodId,
      dateKey: key,
      originalCrewId: original,
      coveringCrewId: coveringCrewId,
      reason: reason.trim(),
      status: OffCharterCoverStatus.pending,
      createdAt: DateTime.now(),
      createdByCrewId: requestedByCrewId,
    );

    final list = List<OffCharterCoverRequest>.from(
      _offCoverRequestsByPeriod[periodId] ?? const [],
    )..add(req);

    _offCoverRequestsByPeriod[periodId] = list;

    onEvent?.call(
      PlannerRepoEvent(
        type: "offcharter_cover_requested",
        title: "Watch cover requested",
        message: "Cover requested for $key.",
        targetCrewIds: <String>{
          original,
          coveringCrewId,
        }.toList(growable: false),
      ),
    );

    notifyListeners();
    return req.id;
  }

  void approveOffCharterWatchCover({
    required String periodId,
    required String requestId,
    required String decidedByCrewId, // captain or FO (if allowed)
  }) {
    final list = List<OffCharterCoverRequest>.from(
      _offCoverRequestsByPeriod[periodId] ?? const [],
    );

    final idx = list.indexWhere((r) => r.id == requestId);
    if (idx == -1) return;

    final r = list[idx];
    if (r.status != OffCharterCoverStatus.pending) return;

    list[idx] = r.copyWith(
      status: OffCharterCoverStatus.approved,
      decidedAt: DateTime.now(),
      decidedByCrewId: decidedByCrewId,
    );

    _offCoverRequestsByPeriod[periodId] = list;

    onEvent?.call(
      PlannerRepoEvent(
        type: "offcharter_cover_approved",
        title: "Watch cover approved",
        message: "Cover approved for ${r.dateKey}.",
        targetCrewIds: <String>{
          r.originalCrewId,
          r.coveringCrewId,
        }.toList(growable: false),
      ),
    );

    notifyListeners();
  }

  void rejectOffCharterWatchCover({
    required String periodId,
    required String requestId,
    required String decidedByCrewId,
  }) {
    final list = List<OffCharterCoverRequest>.from(
      _offCoverRequestsByPeriod[periodId] ?? const [],
    );

    final idx = list.indexWhere((r) => r.id == requestId);
    if (idx == -1) return;

    final r = list[idx];
    if (r.status != OffCharterCoverStatus.pending) return;

    list[idx] = r.copyWith(
      status: OffCharterCoverStatus.rejected,
      decidedAt: DateTime.now(),
      decidedByCrewId: decidedByCrewId,
    );

    _offCoverRequestsByPeriod[periodId] = list;

    onEvent?.call(
      PlannerRepoEvent(
        type: "offcharter_cover_rejected",
        title: "Watch cover rejected",
        message: "Cover rejected for ${r.dateKey}.",
        targetCrewIds: <String>{
          r.originalCrewId,
          r.coveringCrewId,
        }.toList(growable: false),
      ),
    );

    notifyListeners();
  }

  bool offIncludeCaptain(String periodId) =>
      _offCharterPlans[periodId]?.includeCaptain ?? false;

  bool offSeparateEngineering(String periodId) =>
      _offCharterPlans[periodId]?.separateEngineeringWatch ?? false;

  Map<String, String> offMainAssignments(String periodId) =>
      Map<String, String>.from(
        _offCharterPlans[periodId]?.assignedMainWatchByDate ??
            const <String, String>{},
      );

  Map<String, String> offEngineeringAssignments(String periodId) =>
      Map<String, String>.from(
        _offCharterPlans[periodId]?.assignedEngineeringWatchByDate ??
            const <String, String>{},
      );

  Map<String, List<String>> offPunishments(String periodId) =>
      Map<String, List<String>>.from(
        _offPunishmentsByPeriod[periodId] ?? const <String, List<String>>{},
      );

  List<String> offMainPoolOrder(String periodId) =>
      List<String>.from(_offMainPoolOrderByPeriod[periodId] ?? const []);

  List<String> offWeekendMainPoolOrder(String periodId) =>
      List<String>.from(_offWeekendMainPoolOrderByPeriod[periodId] ?? const []);

  void setOffWeekendMainPoolForPeriod({
    required String periodId,
    required List<String> orderedCrewIds,
  }) {
    _offWeekendMainPoolOrderByPeriod[periodId] = List<String>.from(
      orderedCrewIds,
    );
    regenerateOffCharter(periodId);
  }

  void setOffMainPoolForPeriod({
    required String periodId,
    required List<String> orderedCrewIds,
  }) {
    _offMainPoolOrderByPeriod[periodId] = List<String>.from(orderedCrewIds);
    regenerateOffCharter(periodId);
  }

  /// Assign punishment watch on [punishmentDay] for [punishmentCrewId],
  /// then bump ALL subsequent *main watch* assignments down by 1 day (cascade).
  ///
  /// - No restriction: can be run multiple times, any day, any crew.
  /// - Stores punishment marker (red) AND updates main assignment map.
  /// - Returns affected dateKeys (useful for notifications/UI refresh).
  List<String> assignPunishmentAndBumpOffCharter({
    required String periodId,
    required DateTime punishmentDay,
    required String punishmentCrewId,
  }) {
    final plan = _offCharterPlans[periodId];
    if (plan == null) return const [];

    // Ensure we have a baseline assignment map (if not, generate it first)
    if (plan.assignedMainWatchByDate.isEmpty) {
      regenerateOffCharter(periodId);
    }

    final currentPlan = _offCharterPlans[periodId];
    if (currentPlan == null) return const [];

    final periodStart = _dateOnly(currentPlan.startDate);
    final periodEnd = _dateOnly(currentPlan.endDate);

    var startDay = _dateOnly(punishmentDay);
    if (startDay.isBefore(periodStart)) startDay = periodStart;
    if (startDay.isAfter(periodEnd)) return const [];

    // Build list of affected days from punishment day to end of period
    final days = <DateTime>[];
    var d = startDay;
    while (!d.isAfter(periodEnd)) {
      days.add(d);
      d = d.add(const Duration(days: 1));
    }
    if (days.isEmpty) return const [];

    // Old snapshot (source of truth for bump)
    final oldMain = Map<String, String>.from(
      currentPlan.assignedMainWatchByDate,
    );

    // New map we will write back
    final newMain = Map<String, String>.from(oldMain);

    final key0 = dateKey(days.first);

    // Record punishment marker (allow multiple punishments same day)
    final punishByDate = Map<String, List<String>>.from(
      _offPunishmentsByPeriod[periodId] ?? {},
    );
    final list = List<String>.from(punishByDate[key0] ?? const []);
    if (!list.contains(punishmentCrewId)) list.add(punishmentCrewId);
    punishByDate[key0] = list;
    _offPunishmentsByPeriod[periodId] = punishByDate;

    // Cascade bump:
    // day0 becomes punishmentCrewId; whoever WAS on day0 moves to day1; etc.
    String carry = oldMain[key0] ?? "";
    newMain[key0] = punishmentCrewId;

    for (int i = 1; i < days.length; i++) {
      final k = dateKey(days[i]);
      final nextCarry = oldMain[k] ?? "";

      if (carry.isNotEmpty) {
        newMain[k] = carry;
      }
      carry = nextCarry;
    }

    // Write updated plan back
    _offCharterPlans[periodId] = OffCharterWatchPlan(
      id: currentPlan.id,
      startDate: currentPlan.startDate,
      endDate: currentPlan.endDate,
      includeCaptain: currentPlan.includeCaptain,
      separateEngineeringWatch: currentPlan.separateEngineeringWatch,
      rollingOrderCrewIds: currentPlan.rollingOrderCrewIds,
      assignedMainWatchByDate: newMain,
      assignedEngineeringWatchByDate:
          currentPlan.assignedEngineeringWatchByDate,
      createdAt: currentPlan.createdAt,
      createdByName: currentPlan.createdByName,
    );

    notifyListeners();

    return days.map(dateKey).toList(growable: false);
  }

  void setOffIncludeCaptain(String periodId, bool v) {
    final plan = _offCharterPlans[periodId];
    if (plan == null) return;

    _offCharterPlans[periodId] = OffCharterWatchPlan(
      id: plan.id,
      startDate: plan.startDate,
      endDate: plan.endDate,
      includeCaptain: v,
      separateEngineeringWatch: plan.separateEngineeringWatch,
      rollingOrderCrewIds: plan.rollingOrderCrewIds,
      assignedMainWatchByDate: plan.assignedMainWatchByDate,
      assignedEngineeringWatchByDate: plan.assignedEngineeringWatchByDate,
      createdAt: plan.createdAt,
      createdByName: plan.createdByName,
    );

    regenerateOffCharter(periodId);
  }

  void setOffSeparateEngineering(String periodId, bool v) {
    final plan = _offCharterPlans[periodId];
    if (plan == null) return;

    _offCharterPlans[periodId] = OffCharterWatchPlan(
      id: plan.id,
      startDate: plan.startDate,
      endDate: plan.endDate,
      includeCaptain: plan.includeCaptain,
      separateEngineeringWatch: v,
      rollingOrderCrewIds: plan.rollingOrderCrewIds,
      assignedMainWatchByDate: plan.assignedMainWatchByDate,
      assignedEngineeringWatchByDate: v
          ? plan.assignedEngineeringWatchByDate
          : const {},
      createdAt: plan.createdAt,
      createdByName: plan.createdByName,
    );

    if (v && (_offEngineeringPoolOrderByPeriod[periodId] ?? const []).isEmpty) {
      final engineers = _eligibleEngineeringCrewIds(
        includeCaptain: plan.includeCaptain,
      );
      _offEngineeringPoolOrderByPeriod[periodId] = engineers;
    }

    regenerateOffCharter(periodId);
  }

  void setOffMainAssignment({
    required String periodId,
    required DateTime date,
    required String crewId,
  }) {
    final plan = _offCharterPlans[periodId];
    if (plan == null) return;

    final key = dateKey(date);
    final next = Map<String, String>.from(plan.assignedMainWatchByDate);
    next[key] = crewId;

    _offCharterPlans[periodId] = OffCharterWatchPlan(
      id: plan.id,
      startDate: plan.startDate,
      endDate: plan.endDate,
      includeCaptain: plan.includeCaptain,
      separateEngineeringWatch: plan.separateEngineeringWatch,
      rollingOrderCrewIds: plan.rollingOrderCrewIds,
      assignedMainWatchByDate: next,
      assignedEngineeringWatchByDate: plan.assignedEngineeringWatchByDate,
      createdAt: plan.createdAt,
      createdByName: plan.createdByName,
    );

    notifyListeners();
  }

  void setOffEngineeringAssignment({
    required String periodId,
    required DateTime date,
    required String crewId,
  }) {
    final plan = _offCharterPlans[periodId];
    if (plan == null) return;
    if (!plan.separateEngineeringWatch) return;

    final key = dateKey(date);
    final next = Map<String, String>.from(plan.assignedEngineeringWatchByDate);
    next[key] = crewId;

    _offCharterPlans[periodId] = OffCharterWatchPlan(
      id: plan.id,
      startDate: plan.startDate,
      endDate: plan.endDate,
      includeCaptain: plan.includeCaptain,
      separateEngineeringWatch: plan.separateEngineeringWatch,
      rollingOrderCrewIds: plan.rollingOrderCrewIds,
      assignedMainWatchByDate: plan.assignedMainWatchByDate,
      assignedEngineeringWatchByDate: next,
      createdAt: plan.createdAt,
      createdByName: plan.createdByName,
    );

    notifyListeners();
  }

  // Punishment watches
  void addPunishmentWatch({
    required String periodId,
    required DateTime day,
    required String crewId,
  }) {
    final key = dateKey(day);
    final byDate = _offPunishmentsByPeriod.putIfAbsent(
      periodId,
      () => <String, List<String>>{},
    );
    final list = byDate.putIfAbsent(key, () => <String>[]);
    if (!list.contains(crewId)) list.add(crewId);
    notifyListeners();
  }

  void removePunishmentWatch({
    required String periodId,
    required DateTime day,
    required String crewId,
  }) {
    final key = dateKey(day);
    final byDate = _offPunishmentsByPeriod[periodId];
    if (byDate == null) return;
    final list = byDate[key];
    if (list == null) return;
    list.remove(crewId);
    if (list.isEmpty) byDate.remove(key);
    notifyListeners();
  }

  /// Removes a punishment watch AND fully reverses its rota bump by:
  /// 1) regenerating the baseline rota
  /// 2) replaying all remaining punishments in chronological order
  void removePunishmentAndRebuildOffCharter({
    required String periodId,
    required DateTime day,
    required String crewId,
  }) {
    final key = dateKey(day);

    final byDate = _offPunishmentsByPeriod[periodId];
    if (byDate == null) return;

    final list = byDate[key];
    if (list == null || list.isEmpty) return;

    final didRemove = list.remove(crewId);
    if (!didRemove) return;

    if (list.isEmpty) {
      byDate.remove(key);
    }

    // If all punishments are now gone, we still need to restore baseline rota.
    _rebuildOffCharterFromPunishments(periodId);
  }

  void _rebuildOffCharterFromPunishments(String periodId) {
    // Snapshot remaining punishments in a stable chronological order.
    final existing = _offPunishmentsByPeriod[periodId] ?? const {};

    final entries = <_PunishmentEntry>[];
    final keys = existing.keys.toList()..sort(); // yyyy-mm-dd sorts correctly

    for (final k in keys) {
      final crewList = List<String>.from(existing[k] ?? const []);
      if (crewList.isEmpty) continue;

      final parsedDay = DateTime.parse(k);
      final dayOnly = DateTime(parsedDay.year, parsedDay.month, parsedDay.day);

      // Preserve the stored list order for same-day multiple punishments.
      for (final cid in crewList) {
        entries.add(_PunishmentEntry(dayOnly, cid));
      }
    }

    // Clear punishments before rebuilding, so replay is clean.
    _offPunishmentsByPeriod[periodId] = {};

    // Rebuild baseline rota (no punishments applied).
    regenerateOffCharter(periodId);

    // Replay remaining punishments in order (this reapplies bumps + markers).
    for (final e in entries) {
      assignPunishmentAndBumpOffCharter(
        periodId: periodId,
        punishmentDay: e.day,
        punishmentCrewId: e.crewId,
      );
    }

    // Note: regenerateOffCharter + assignPunishment... already notifyListeners().
  }

  /// Toggle punishment marker for a crew member on a day.
  /// Returns true if punishment is now ON, false if it was removed.
  bool togglePunishmentWatch({
    required String periodId,
    required DateTime day,
    required String crewId,
  }) {
    final key = dateKey(day);
    final byDate = _offPunishmentsByPeriod.putIfAbsent(periodId, () => {});
    final list = byDate.putIfAbsent(key, () => <String>[]);

    if (list.contains(crewId)) {
      list.remove(crewId);
      if (list.isEmpty) byDate.remove(key);
      notifyListeners();
      return false;
    } else {
      list.add(crewId);
      notifyListeners();
      return true;
    }
  }

  // Engineering pool editing
  void setEngineeringPoolForPeriod({
    required String periodId,
    required List<String> orderedCrewIds,
  }) {
    _offEngineeringPoolOrderByPeriod[periodId] = List<String>.from(
      orderedCrewIds,
    );
    regenerateOffCharter(periodId);
  }

  void reorderEngineeringPool({
    required String periodId,
    required int oldIndex,
    required int newIndex,
  }) {
    final ids = List<String>.from(
      _offEngineeringPoolOrderByPeriod[periodId] ?? const [],
    );
    if (ids.isEmpty) return;

    if (newIndex > oldIndex) newIndex -= 1;
    if (oldIndex < 0 || oldIndex >= ids.length) return;
    if (newIndex < 0 || newIndex > ids.length) return;

    final item = ids.removeAt(oldIndex);
    ids.insert(newIndex, item);

    _offEngineeringPoolOrderByPeriod[periodId] = ids;
    regenerateOffCharter(periodId);
  }

  // Regenerate off-charter rotation
  void regenerateOffCharter(String periodId) {
    final period = _periods.firstWhere(
      (p) => p.id == periodId,
      orElse: () => throw StateError("Period not found: $periodId"),
    );

    if (period.mode != PlannerMode.offCharterWeekly) return;

    final existing = _offCharterPlans[periodId];
    if (existing == null) {
      _ensureOffCharterPlanExists(
        periodId: periodId,
        createdByName: period.createdBy,
        includeCaptain: _captainOffCharterIncludeCaptain,
        separateEngineering: _captainOffCharterSeparateEngineering,
      );
    }

    final current = _offCharterPlans[periodId]!;
    final startDate = _dateOnly(period.start);
    final endDate = _dateOnly(period.end);

    final eligibleNow = _eligibleMainCrewIds(
      includeCaptain: current.includeCaptain,
      separateEngineering: current.separateEngineeringWatch,
    );

    final eligibleSet = eligibleNow.toSet();

    // Stored custom order (may include crew who are no longer eligible)
    final stored = _offMainPoolOrderByPeriod[periodId] ?? const <String>[];

    // Keep stored order first, but ONLY if still eligible
    final customFiltered = stored
        .where(eligibleSet.contains)
        .toList(growable: false);
    final customFilteredSet = customFiltered.toSet();

    // Append any newly-eligible crew that aren’t already in stored list
    final remainder = eligibleNow
        .where((id) => !customFilteredSet.contains(id))
        .toList(growable: false);

    // ✅ final main pool order used for rotation
    final mainPool = <String>[...customFiltered, ...remainder];

    if (mainPool.isEmpty) {
      _offCharterPlans[periodId] = OffCharterWatchPlan(
        id: current.id,
        startDate: startDate,
        endDate: endDate,
        includeCaptain: current.includeCaptain,
        separateEngineeringWatch: current.separateEngineeringWatch,
        rollingOrderCrewIds: const [],
        assignedMainWatchByDate: const {},
        assignedEngineeringWatchByDate: current.separateEngineeringWatch
            ? const {}
            : const {},
        createdAt: current.createdAt,
        createdByName: current.createdByName,
      );
      notifyListeners();
      return;
    }

    final lastCrewIdBefore = _lastAssignedMainCrewBefore(periodId, startDate);

    int startIndex = 0;
    if (lastCrewIdBefore != null) {
      final idx = mainPool.indexOf(lastCrewIdBefore);
      if (idx != -1) startIndex = (idx + 1) % mainPool.length;
    }

    final useWeekendRotation = offWeekendRotationEnabled(periodId);

    // Build weekend pool (only used if enabled)
    final weekendPoolRaw =
        _offWeekendMainPoolOrderByPeriod[periodId] ?? const <String>[];
    final weekendPoolEligible = weekendPoolRaw
        .where(eligibleSet.contains)
        .toList(growable: false);
    final weekendSet = weekendPoolEligible.toSet();

    // append any eligible not in weekend list (so it never breaks)
    final weekendRemainder = eligibleNow
        .where((id) => !weekendSet.contains(id))
        .toList(growable: false);

    final weekendPool = <String>[...weekendPoolEligible, ...weekendRemainder];

    int weekendStartIndex = 0;

    if (useWeekendRotation && weekendPool.isNotEmpty) {
      // ✅ If user explicitly selected who should start the FIRST weekend watch in this period,
      // use that as the start point.
      final selectedStartCrewId = offWeekendStartCrewId(periodId);

      if (selectedStartCrewId != null) {
        final idx = weekendPool.indexOf(selectedStartCrewId);
        if (idx != -1) {
          weekendStartIndex = idx; // first weekend day will be this crew
        } else {
          // selected crew no longer eligible; clear it so UI doesn't get stuck
          _offWeekendStartCrewIdByPeriod.remove(periodId);

          // fallback to continuity
          final lastWeekendBefore = _lastAssignedMainCrewBeforeWhere(
            periodId,
            startDate,
            (d) =>
                d.weekday == DateTime.saturday || d.weekday == DateTime.sunday,
          );
          if (lastWeekendBefore != null) {
            final j = weekendPool.indexOf(lastWeekendBefore);
            if (j != -1) {
              weekendStartIndex = (j + 1) % weekendPool.length;
            }
          }
        }
      } else {
        // Otherwise, continue from previous periods as you already do
        final lastWeekendBefore = _lastAssignedMainCrewBeforeWhere(
          periodId,
          startDate,
          (d) => d.weekday == DateTime.saturday || d.weekday == DateTime.sunday,
        );

        if (lastWeekendBefore != null) {
          final idx = weekendPool.indexOf(lastWeekendBefore);
          if (idx != -1) {
            weekendStartIndex = (idx + 1) % weekendPool.length;
          }
        }
      }

      // Fallback (continuity across periods) if no selection (still null)
      if (_offWeekendStartCrewIdByPeriod[periodId] == null) {
        final lastWeekendBefore = _lastAssignedMainCrewBeforeWhere(
          periodId,
          startDate,
          (d) => d.weekday == DateTime.saturday || d.weekday == DateTime.sunday,
        );

        if (lastWeekendBefore != null) {
          final idx = weekendPool.indexOf(lastWeekendBefore);
          if (idx != -1) {
            weekendStartIndex = (idx + 1) % weekendPool.length;
          }
        }
      }
    }

    final mainAssignments = <String, String>{};

    var d = startDate;
    var iWeekday = startIndex;
    var iWeekend = weekendStartIndex;

    while (!d.isAfter(endDate)) {
      final key = dateKey(d);

      if (useWeekendRotation && _isWeekend(d) && weekendPool.isNotEmpty) {
        mainAssignments[key] = weekendPool[iWeekend % weekendPool.length];
        iWeekend++;
      } else {
        mainAssignments[key] = mainPool[iWeekday % mainPool.length];
        iWeekday++;
      }

      d = d.add(const Duration(days: 1));
    }

    _offMainPoolOrderByPeriod[periodId] = List<String>.from(mainPool);

    // keep weekend pool stored (filtered)
    if (useWeekendRotation) {
      _offWeekendMainPoolOrderByPeriod[periodId] = List<String>.from(
        weekendPool,
      );
    }

    Map<String, String> engAssignments = const <String, String>{};
    if (current.separateEngineeringWatch) {
      final engPool =
          _offEngineeringPoolOrderByPeriod[periodId] ??
          _eligibleEngineeringCrewIds(includeCaptain: current.includeCaptain);

      final usableEngPool = engPool.isEmpty
          ? _eligibleEngineeringCrewIds(includeCaptain: current.includeCaptain)
          : engPool;

      final lastEngBefore = _lastAssignedEngineeringCrewBefore(
        periodId,
        startDate,
      );

      int eStart = 0;
      if (lastEngBefore != null) {
        final idx = usableEngPool.indexOf(lastEngBefore);
        if (idx != -1) eStart = (idx + 1) % usableEngPool.length;
      }

      engAssignments = <String, String>{};
      var ed = startDate;
      var ei = eStart;
      while (!ed.isAfter(endDate)) {
        final key = dateKey(ed);
        if (usableEngPool.isNotEmpty) {
          engAssignments[key] = usableEngPool[ei % usableEngPool.length];
          ei++;
        }
        ed = ed.add(const Duration(days: 1));
      }

      _offEngineeringPoolOrderByPeriod[periodId] = List<String>.from(
        usableEngPool,
      );
    }

    _offCharterPlans[periodId] = OffCharterWatchPlan(
      id: current.id,
      startDate: startDate,
      endDate: endDate,
      includeCaptain: current.includeCaptain,
      separateEngineeringWatch: current.separateEngineeringWatch,
      rollingOrderCrewIds: List<String>.from(mainPool),
      assignedMainWatchByDate: mainAssignments,
      assignedEngineeringWatchByDate: engAssignments,
      createdAt: current.createdAt,
      createdByName: current.createdByName,
    );

    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // INTERNAL HELPERS
  // ---------------------------------------------------------------------------

  bool _isCaptain(CrewMember c) {
    final p = c.position.trim().toLowerCase();
    return p == "captain" || p.contains("captain");
  }

  List<String> _eligibleMainCrewIds({
    required bool includeCaptain,
    required bool separateEngineering,
  }) {
    final crew = CrewListRepo.instance.getAll(includeInactive: true);

    bool baseEligible(CrewMember c) {
      if (!c.isActive) return false;
      if (!c.isOnBoard) return false;
      if (c.isOnLeave) return false;
      if (!c.watchEligible) return false;
      if (!includeCaptain && _isCaptain(c)) return false;
      return true;
    }

    final eligible = crew.where(baseEligible).where((c) {
      if (separateEngineering && c.department == Department.engineering)
        return false;
      return true;
    }).toList()..sort((a, b) => a.fullName.compareTo(b.fullName));

    return eligible.map((c) => c.id).toList(growable: false);
  }

  List<String> _eligibleEngineeringCrewIds({required bool includeCaptain}) {
    final crew = CrewListRepo.instance.getAll(includeInactive: true);

    bool baseEligible(CrewMember c) {
      if (!c.isActive) return false;
      if (!c.isOnBoard) return false;
      if (c.isOnLeave) return false;
      if (!c.watchEligible) return false;
      if (!includeCaptain && _isCaptain(c)) return false;
      return true;
    }

    final engineers =
        crew
            .where((c) => c.department == Department.engineering)
            .where(baseEligible)
            .toList()
          ..sort((a, b) => a.fullName.compareTo(b.fullName));

    return engineers.map((c) => c.id).toList(growable: false);
  }

  String? _lastAssignedMainCrewBefore(
    String currentPeriodId,
    DateTime startDate,
  ) {
    final currentStart = startDate;

    OffCharterWatchPlan? best;
    for (final p in _periods) {
      if (p.id == currentPeriodId) continue;
      if (p.mode != PlannerMode.offCharterWeekly) continue;

      final plan = _offCharterPlans[p.id];
      if (plan == null) continue;

      if (plan.endDate.isBefore(currentStart)) {
        if (best == null || plan.endDate.isAfter(best.endDate)) best = plan;
      }
    }

    if (best == null) return null;

    final lastKey = dateKey(best.endDate);
    return best.assignedMainWatchByDate[lastKey];
  }

  String? _lastAssignedEngineeringCrewBefore(
    String currentPeriodId,
    DateTime startDate,
  ) {
    final currentStart = startDate;

    OffCharterWatchPlan? best;
    for (final p in _periods) {
      if (p.id == currentPeriodId) continue;
      if (p.mode != PlannerMode.offCharterWeekly) continue;

      final plan = _offCharterPlans[p.id];
      if (plan == null) continue;
      if (!plan.separateEngineeringWatch) continue;

      if (plan.endDate.isBefore(currentStart)) {
        if (best == null || plan.endDate.isAfter(best.endDate)) best = plan;
      }
    }

    if (best == null) return null;

    final lastKey = dateKey(best.endDate);
    return best.assignedEngineeringWatchByDate[lastKey];
  }

  String? _lastAssignedMainCrewBeforeWhere(
    String currentPeriodId,
    DateTime startDate,
    bool Function(DateTime day) predicate,
  ) {
    final currentStart = startDate;

    OffCharterWatchPlan? best;
    PlannerPeriod? bestPeriod;

    for (final p in _periods) {
      if (p.id == currentPeriodId) continue;
      if (p.mode != PlannerMode.offCharterWeekly) continue;

      final plan = _offCharterPlans[p.id];
      if (plan == null) continue;

      if (plan.endDate.isBefore(currentStart)) {
        if (best == null || plan.endDate.isAfter(best.endDate)) {
          best = plan;
          bestPeriod = p;
        }
      }
    }

    if (best == null || bestPeriod == null) return null;

    // walk backwards within that previous period to find the last matching day
    var d = best.endDate;
    while (!d.isBefore(best.startDate)) {
      if (predicate(d)) {
        final k = dateKey(d);
        return best.assignedMainWatchByDate[k];
      }
      d = d.subtract(const Duration(days: 1));
    }

    return null;
  }

  void _ensureOffCharterPlanExists({
    required String periodId,
    required String createdByName,
    required bool includeCaptain,
    required bool separateEngineering,
  }) {
    if (_offCharterPlans.containsKey(periodId)) return;

    final period = _periods.firstWhere(
      (p) => p.id == periodId,
      orElse: () => PlannerPeriod(
        id: periodId,
        mode: PlannerMode.offCharterWeekly,
        start: DateTime.now(),
        end: DateTime.now(),
        status: PlannerStatus.draft,
        createdBy: createdByName,
      ),
    );

    _offCharterPlans[periodId] = OffCharterWatchPlan(
      id: _newId(),
      startDate: _dateOnly(period.start),
      endDate: _dateOnly(period.end),
      includeCaptain: includeCaptain,
      separateEngineeringWatch: separateEngineering,
      rollingOrderCrewIds: const [],
      assignedMainWatchByDate: const {},
      assignedEngineeringWatchByDate: const {},
      createdAt: DateTime.now(),
      createdByName: createdByName,
    );
  }

  DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  static String _newId() {
    final r = Random();
    return DateTime.now().microsecondsSinceEpoch.toRadixString(16) +
        r.nextInt(1 << 32).toRadixString(16);
  }

  // ---------------------------------------------------------------------------
  // PUBLISH NOTIFICATIONS (used when Captain approves)
  // - These go to ALL crew who are on the approved watch list
  // - They feed NotificationStore (7-day inbox) via main.dart PlannerRepo.onEvent
  // ---------------------------------------------------------------------------

  List<String> _assignedCrewIdsForOnCharterDept({
    required String periodId,
    required Department dept,
  }) {
    // Find the dept plan for this period + dept
    final dp = _deptPlans.where(
      (d) => d.periodId == periodId && d.department == dept,
    );
    if (dp.isEmpty) return const [];

    final deptPlanId = dp.first.id;

    final ids = <String>{};
    for (final s in _shifts) {
      if (s.departmentPlanId != deptPlanId) continue;
      ids.addAll(s.assignedCrewIds);
    }

    ids.removeWhere((e) => e.trim().isEmpty);
    return ids.toList(growable: false);
  }

  List<String> _assignedCrewIdsForOffCharter({required String periodId}) {
    final plan = _offCharterPlans[periodId];
    if (plan == null) return const [];

    final ids = <String>{};

    // Main watch map
    for (final v in plan.assignedMainWatchByDate.values) {
      if (v.trim().isNotEmpty) ids.add(v);
    }

    // Engineering watch map (if enabled)
    for (final v in plan.assignedEngineeringWatchByDate.values) {
      if (v.trim().isNotEmpty) ids.add(v);
    }

    // Punishment watches
    final punish = _offPunishmentsByPeriod[periodId] ?? const {};
    for (final list in punish.values) {
      for (final cid in list) {
        if (cid.trim().isNotEmpty) ids.add(cid);
      }
    }

    // Approved covers (covering crew also gets a tile)
    final covers = _offCoverRequestsByPeriod[periodId] ?? const [];
    for (final r in covers) {
      if (r.status != OffCharterCoverStatus.approved) continue;
      if (r.originalCrewId.trim().isNotEmpty) ids.add(r.originalCrewId);
      if (r.coveringCrewId.trim().isNotEmpty) ids.add(r.coveringCrewId);
    }

    return ids.toList(growable: false);
  }

  void _emitSchedulePublished({
    required String type,
    required String title,
    required String message,
    required List<String> targetCrewIds,
  }) {
    onEvent?.call(
      PlannerRepoEvent(
        type: type,
        title: title,
        message: message,
        targetCrewIds: targetCrewIds,
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Schedule publish notifications (crew on the schedule)
  // ---------------------------------------------------------------------------

  /// All crew IDs that appear on shifts for this dept plan (within the period window).
  /// Used so Captain approval can notify everyone on that schedule.
  List<String> _crewIdsOnDeptPlanSchedule({
    required String periodId,
    required String deptPlanId,
  }) {
    final period = _periods.firstWhere(
      (p) => p.id == periodId,
      orElse: () => throw StateError("Period not found: $periodId"),
    );

    final ids = <String>{};

    for (final s in _shifts) {
      if (s.departmentPlanId != deptPlanId) continue;

      // overlap with period window
      final overlaps =
          s.start.isBefore(period.end) && s.end.isAfter(period.start);
      if (!overlaps) continue;

      ids.addAll(s.assignedCrewIds);
    }

    ids.removeWhere((e) => e.trim().isEmpty);
    return ids.toList(growable: false);
  }

  /// Everyone who is on the off-charter schedule (main + engineering + approved covers).
  List<String> _crewIdsOnOffCharterSchedule(String periodId) {
    final ids = <String>{};

    final plan = _offCharterPlans[periodId];
    if (plan != null) {
      ids.addAll(plan.assignedMainWatchByDate.values);
      ids.addAll(plan.assignedEngineeringWatchByDate.values);
    }

    // Include approved covers too (they also need the published schedule)
    final covers = _offCoverRequestsByPeriod[periodId] ?? const [];
    for (final r in covers) {
      if (r.status == OffCharterCoverStatus.approved) {
        ids.add(r.originalCrewId);
        ids.add(r.coveringCrewId);
      }
    }

    ids.removeWhere((e) => e.trim().isEmpty);
    return ids.toList(growable: false);
  }

  // ---------------------------------------------------------------------------
  // HoD notifications (used when Captain approves/rejects)
  // ---------------------------------------------------------------------------

  List<String> _hodCrewIdsForDept(Department dept) {
    final crew = CrewListRepo.instance.getAll(includeInactive: true);

    bool base(CrewMember c) {
      if (!c.isActive) return false;
      // If they're offboard/leave you might still want to notify; tweak if needed
      if (c.isOnLeave) return false;
      return true;
    }

    bool isHodLikePosition(CrewMember c) {
      final p = c.position.trim().toLowerCase();

      // broad matches
      if (p.contains("head of department")) return true;
      if (p.startsWith("hod")) return true;
      if (p.contains("head ")) return true;

      // department-specific common titles
      if (dept == Department.deck) {
        return p.contains("first officer") || p.contains("chief officer");
      }
      if (dept == Department.engineering) {
        return p.contains("chief engineer");
      }
      if (dept == Department.interior) {
        return p.contains("chief steward") || p.contains("chief stewardess");
      }
      if (dept == Department.galley) {
        return p.contains("head chef") || p.contains("chef");
      }
      return false;
    }

    return crew
        .where((c) => c.department == dept)
        .where(base)
        .where(isHodLikePosition)
        .map((c) => c.id)
        .toSet()
        .toList(growable: false);
  }

  void _emitHodNotification({
    required String type,
    required String title,
    required String message,
    required Department dept,
  }) {
    final targets = _hodCrewIdsForDept(dept);

    // If no HoD found, fall back to notifying all active crew in that dept
    final fallbackTargets = targets.isNotEmpty
        ? targets
        : CrewListRepo.instance
              .getAll(includeInactive: true)
              .where((c) => c.department == dept && c.isActive && !c.isOnLeave)
              .map((c) => c.id)
              .toSet()
              .toList(growable: false);

    onEvent?.call(
      PlannerRepoEvent(
        type: type,
        title: title,
        message: message,
        targetCrewIds: fallbackTargets,
      ),
    );
  }

  bool _isWeekend(DateTime d) =>
      d.weekday == DateTime.saturday || d.weekday == DateTime.sunday;
} // ✅ PlannerRepo closes ONLY here (after ALL helper methods)

class _Interval {
  final DateTime start;
  final DateTime end;
  final CharterSlotType type;

  const _Interval(this.start, this.end, this.type);
}

class _PunishmentEntry {
  final DateTime day; // date-only
  final String crewId;

  const _PunishmentEntry(this.day, this.crewId);
}
