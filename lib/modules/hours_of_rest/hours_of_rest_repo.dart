// lib/modules/hours_of_rest/hours_of_rest_repo.dart

import 'package:flutter/material.dart';
import 'hours_of_rest_models.dart';
import 'hours_of_rest_pdf_service.dart';
import 'hours_of_rest_template_repo.dart';
import '../crew_list/crew_list_repo.dart';
import '../crew_list/crew_list_models.dart';
import '../../core/current_user.dart';
import 'hours_of_rest_settings_repo.dart';

@immutable
class PlannerDraftShift {
  final String periodId;
  final String departmentPlanId;
  final String shiftId;

  final String crewId;
  final String crewName;

  final DateTime start;
  final DateTime end;

  final String label;

  const PlannerDraftShift({
    required this.periodId,
    required this.departmentPlanId,
    required this.shiftId,
    required this.crewId,
    required this.crewName,
    required this.start,
    required this.end,
    required this.label,
  });
}

class HoursOfRestRepo extends ChangeNotifier {
  HoursOfRestRepo._();
  static final HoursOfRestRepo instance = HoursOfRestRepo._();

  /// Active “working” records (draft/submitted/returned/approved current)
  final List<HoursOfRestSubmission> _submissions = [];

  /// Immutable snapshots for audit trail (Rejected + Approved)
  final List<HoursOfRestSubmissionSnapshot> _archive = [];

  List<HoursOfRestSubmissionSnapshot> archiveAll() {
    final list = List<HoursOfRestSubmissionSnapshot>.from(_archive);
    list.sort((a, b) => b.month.compareTo(a.month));
    return list;
  }

  List<HoursOfRestSubmissionSnapshot> archiveForDepartment({
    required Department department,
    String?
    includeUserName, // optional: to ensure HOD sees themselves even if dept mismatch
  }) {
    final crew = CrewListRepo.instance.getAll(includeInactive: true);

    final allowedNames = crew
        .where((c) => c.department == department)
        .map((c) => c.fullName.trim())
        .toSet();

    if (includeUserName != null) {
      allowedNames.add(includeUserName.trim());
    }

    final list = _archive
        .where((a) => allowedNames.contains(a.userName.trim()))
        .toList();
    list.sort((a, b) => b.month.compareTo(a.month));
    return list;
  }

  /// Draft shifts injected from Watch Planner after approval.
  /// Crew will later accept/adjust these into their monthly Hours of Rest submission.
  final List<PlannerDraftShift> _plannerDrafts = [];

  int countRestViolationsForMonth(DateTime month, {int minRest = 10}) {
    final targetYear = month.year;
    final targetMonth = month.month;

    int count = 0;

    for (final s in _submissions) {
      if (s.month.year != targetYear || s.month.month != targetMonth) continue;

      final days = DateUtils.getDaysInMonth(s.month.year, s.month.month);
      for (int d = 1; d <= days; d++) {
        if (s.restHoursForDay(d) < minRest) count++;
      }
    }

    return count;
  }

  final List<HoursPreset> _presets = [
    const HoursPreset(
      key: "on_charter",
      label: "On Charter",
      periods: [WorkPeriod(start: 8.0, end: 20.0)],
    ),
    const HoursPreset(
      key: "off_charter",
      label: "Off Charter",
      periods: [WorkPeriod(start: 9.0, end: 17.0)],
    ),
    const HoursPreset(
      key: "on_watch",
      label: "On Watch",
      periods: [
        WorkPeriod(start: 0.0, end: 4.0),
        WorkPeriod(start: 12.0, end: 16.0),
      ],
    ),
    const HoursPreset(
      key: "weekend",
      label: "Weekend",
      periods: [WorkPeriod(start: 10.0, end: 14.0)],
    ),
    const HoursPreset(
      key: "custom",
      label: "Custom",
      periods: [WorkPeriod(start: 9.0, end: 17.0)],
    ),
  ];

  HoursOfRestSubmission? getById(String id) {
    try {
      return _submissions.firstWhere((s) => s.id == id);
    } catch (_) {
      return null;
    }
  }

  /// Insert or update the active record
  void upsert(HoursOfRestSubmission submission) {
    final idx = _submissions.indexWhere((s) => s.id == submission.id);
    if (idx == -1) {
      _submissions.add(submission);
    } else {
      _submissions[idx] = submission;
    }
    notifyListeners();
  }

  /// Submissions waiting for captain (Submitted)
  List<HoursOfRestSubmission> submittedForCaptainReview() {
    final list = _submissions
        .where((s) => s.status == SubmissionStatus.submitted)
        .toList();

    // nice predictable ordering (month newest first, then name)
    list.sort((a, b) {
      final m = b.month.compareTo(a.month);
      if (m != 0) return m;
      return a.userName.compareTo(b.userName);
    });
    return list;
  }

  /// Returned submissions (to show in separate section)
  List<HoursOfRestSubmission> returnedForCaptainView() {
    final list = _submissions
        .where((s) => s.status == SubmissionStatus.returned)
        .toList();

    list.sort((a, b) {
      final m = b.month.compareTo(a.month);
      if (m != 0) return m;
      return a.userName.compareTo(b.userName);
    });
    return list;
  }

  List<HoursPreset> presets() => List.unmodifiable(_presets);

  HoursPreset presetByKey(String key) {
    return _presets.firstWhere(
      (p) => p.key == key,
      orElse: () => _presets.first,
    );
  }

  void upsertPreset(HoursPreset preset) {
    final idx = _presets.indexWhere((p) => p.key == preset.key);
    if (idx == -1) {
      _presets.add(preset);
    } else {
      _presets[idx] = preset;
    }
  }

  int pendingCount() {
    return _submissions
        .where((s) => s.status == SubmissionStatus.submitted)
        .length;
  }

  /// Called when Captain returns a submission:
  /// - Archive the submitted version as REJECTED (immutable)
  /// - Then set active version to returned (editable by crew)
  void returnToCrew({
    required HoursOfRestSubmission submission,
    required String captainComment,
    required String captainNameStamp,
  }) {
    // archive snapshot of the state being rejected
    _archive.add(
      HoursOfRestSubmissionSnapshot.fromSubmission(
        submission,
        decision: ArchiveDecision.rejected,
        captainComment: captainComment,
        captainNameStamp: captainNameStamp,
      ),
    );

    submission.status = SubmissionStatus.returned;
    submission.captainComment = captainComment;
    submission.captainDecisionAt = DateTime.now();
    submission.captainNameStamp = captainNameStamp;

    upsert(submission);
  }

  /// Called when Captain approves a submission:
  /// - Archives the approved version as APPROVED (immutable)
  /// - Generates and stores a PDF if a template exists
  Future<void> approve({
    required HoursOfRestSubmission submission,
    String? captainComment,
    required String captainNameStamp,
  }) async {
    final user = CurrentUser.instance;
    final allowFo = HoursOfRestSettingsRepo.instance.allowFirstOfficerApproval;

    final canApprove = user.isCaptain || (allowFo && user.isFirstOfficer);
    if (!canApprove) {
      return; // silently refuse to keep UI simple
    }

    submission.status = SubmissionStatus.approved;
    submission.captainComment =
        (captainComment == null || captainComment.trim().isEmpty)
        ? null
        : captainComment.trim();
    submission.captainDecisionAt = DateTime.now();
    submission.captainNameStamp = captainNameStamp;

    upsert(submission);

    // Build snapshot first (immutable)
    final baseSnapshot = HoursOfRestSubmissionSnapshot.fromSubmission(
      submission,
      decision: ArchiveDecision.approved,
      captainComment: submission.captainComment,
      captainNameStamp: captainNameStamp,
    );

    // Generate PDF using uploaded template
    final templatePath = HoursOfRestTemplateRepo.instance.templatePngPath;
    if (templatePath == null || templatePath.trim().isEmpty) {
      // If no template is configured, still archive the approval (but no PDF yet)
      _archive.add(baseSnapshot);
      notifyListeners();
      return;
    }

    final pdfPath = await HoursOfRestPdfService.instance.buildApprovedPdf(
      snapshot: baseSnapshot,
      templatePngPath: templatePath,
    );

    // Store pdfPath in the archived snapshot
    final finalSnapshot = HoursOfRestSubmissionSnapshot(
      id: baseSnapshot.id,
      userName: baseSnapshot.userName,
      month: baseSnapshot.month,
      workPeriods: baseSnapshot.workPeriods,
      deviationReasons: baseSnapshot.deviationReasons,
      crewNameStamp: baseSnapshot.crewNameStamp,
      crewSignature: baseSnapshot.crewSignature,
      decision: baseSnapshot.decision,
      captainComment: baseSnapshot.captainComment,
      decisionAt: baseSnapshot.decisionAt,
      captainNameStamp: baseSnapshot.captainNameStamp,
      approvedPdfPath: pdfPath,
    );

    _archive.add(finalSnapshot);
    notifyListeners();
  }

  List<HoursOfRestSubmissionSnapshot> archiveForUser(String userName) {
    final list = _archive.where((a) => a.userName == userName).toList();
    list.sort((a, b) => b.month.compareTo(a.month));
    return list;
  }

  // -------- Watch Planner drafts (injected on approval) --------

  void clearPlannerDraftsForPeriod(String periodId) {
    _plannerDrafts.removeWhere((d) => d.periodId == periodId);
    notifyListeners();
  }

  List<PlannerDraftShift> plannerDraftsForUser(String userName) {
    final list = _plannerDrafts.where((d) => d.crewName == userName).toList();
    list.sort((a, b) => a.start.compareTo(b.start));
    return list;
  }

  List<PlannerDraftShift> plannerDraftsForCrewId(String crewId) {
    final list = _plannerDrafts.where((d) => d.crewId == crewId).toList();
    list.sort((a, b) => a.start.compareTo(b.start));
    return list;
  }

  List<PlannerDraftShift> allPlannerDrafts() {
    final list = List<PlannerDraftShift>.from(_plannerDrafts);
    list.sort((a, b) => a.start.compareTo(b.start));
    return list;
  }

  /// Called by Watch Planner when a period is approved.
  void ingestPlannedShiftFromPlanner({
    required String periodId,
    required String departmentPlanId,
    required String shiftId,
    required String crewId,
    required String crewName,
    required DateTime start,
    required DateTime end,
    required String label,
  }) {
    // Avoid duplicate injections if approved twice
    final exists = _plannerDrafts.any(
      (d) =>
          d.shiftId == shiftId && d.crewId == crewId && d.periodId == periodId,
    );
    if (exists) return;

    _plannerDrafts.add(
      PlannerDraftShift(
        periodId: periodId,
        departmentPlanId: departmentPlanId,
        shiftId: shiftId,
        crewId: crewId,
        crewName: crewName,
        start: start,
        end: end,
        label: label,
      ),
    );
    notifyListeners();
  }

  /// Create/update the user's monthly HoR submission using planner drafts.
  /// - Adds work periods for each day
  /// - Marks those days as lockedDays (still editable until submitted, but UI can block edits)
  /// - Does NOT change status (stays draft/returned until crew submits)
  void autoPopulateMonthFromPlannerDrafts({
    required String userName,
    required DateTime month, // any date inside the month
    String?
    onlyPeriodId, // optional: only apply drafts from this planner period
  }) {
    final m = DateTime(month.year, month.month); // month anchor

    // Find existing submission for this user+month, or create a new draft one.
    HoursOfRestSubmission submission = _submissions.firstWhere(
      (s) =>
          s.userName == userName &&
          s.month.year == m.year &&
          s.month.month == m.month,
      orElse: () {
        final created = HoursOfRestSubmission(
          id: "${userName}_${m.year}_${m.month}", // MUST match HoursOfRestEntryScreen._idFor
          userName: userName,
          month: m,
        );
        _submissions.add(created);
        return created;
      },
    );

    // If already submitted/approved, do not modify.
    if (submission.status == SubmissionStatus.submitted ||
        submission.status == SubmissionStatus.approved) {
      return;
    }

    // Pull relevant drafts for this user
    final drafts = _plannerDrafts.where((d) {
      if (d.crewName != userName) return false;
      if (onlyPeriodId != null && d.periodId != onlyPeriodId) return false;

      // overlap with this month window
      final monthStart = DateTime(m.year, m.month, 1);
      final monthEnd = DateTime(m.year, m.month + 1, 1);
      return d.start.isBefore(monthEnd) && d.end.isAfter(monthStart);
    }).toList()..sort((a, b) => a.start.compareTo(b.start));

    if (drafts.isEmpty) return;

    // Apply each draft shift -> one or more day segments
    for (final d in drafts) {
      _applyDraftShiftIntoSubmission(submission, d);
    }

    // Save
    upsert(submission);
  }

  void _applyDraftShiftIntoSubmission(
    HoursOfRestSubmission submission,
    PlannerDraftShift d,
  ) {
    // Clamp to month boundaries
    final monthStart = DateTime(
      submission.month.year,
      submission.month.month,
      1,
    );
    final monthEnd = DateTime(
      submission.month.year,
      submission.month.month + 1,
      1,
    );

    DateTime start = d.start.isBefore(monthStart) ? monthStart : d.start;
    DateTime end = d.end.isAfter(monthEnd) ? monthEnd : d.end;
    if (!end.isAfter(start)) return;

    // Split at midnight so daily totals remain correct
    DateTime cursor = start;
    while (cursor.isBefore(end)) {
      final dayStart = DateTime(cursor.year, cursor.month, cursor.day);
      final nextDayStart = dayStart.add(const Duration(days: 1));

      final segStart = cursor;
      final segEnd = end.isBefore(nextDayStart) ? end : nextDayStart;

      final day = dayStart.day;

      final startH = _toHourDouble(segStart);
      final endH = segEnd.isAtSameMomentAs(nextDayStart)
          ? 24.0
          : _toHourDouble(segEnd);

      // write WorkPeriod into that day
      final list = submission.workPeriods.putIfAbsent(
        day,
        () => <WorkPeriod>[],
      );

      list.add(
        WorkPeriod(
          start: startH,
          end: endH,
          spansMidnight: false, // we split, so no midnight spanning periods
        ),
      );

      cursor = segEnd;
    }

    // Keep each day's periods ordered
    submission.workPeriods.forEach((_, list) {
      list.sort((a, b) => a.start.compareTo(b.start));
    });
  }

  double _toHourDouble(DateTime dt) {
    return dt.hour + (dt.minute / 60.0);
  }
}
