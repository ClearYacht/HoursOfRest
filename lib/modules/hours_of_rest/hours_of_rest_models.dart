// lib/modules/hours_of_rest/hours_of_rest_models.dart

import 'package:flutter/foundation.dart';

enum SubmissionStatus { draft, submitted, returned, approved }

@immutable
class HoursPreset {
  final String key; // e.g. "on_charter"
  final String label; // e.g. "On Charter"
  final List<WorkPeriod> periods;

  const HoursPreset({
    required this.key,
    required this.label,
    required this.periods,
  });

  HoursPreset copyWith({
    String? key,
    String? label,
    List<WorkPeriod>? periods,
  }) {
    return HoursPreset(
      key: key ?? this.key,
      label: label ?? this.label,
      periods: periods ?? this.periods,
    );
  }
}

@immutable
class WorkPeriod {
  final double start; // 0..24
  final double end; // 0..24
  final bool spansMidnight; // true if end is on the NEXT day

  const WorkPeriod({
    required this.start,
    required this.end,
    this.spansMidnight = false,
  });

  WorkPeriod copyWith({double? start, double? end, bool? spansMidnight}) {
    return WorkPeriod(
      start: start ?? this.start,
      end: end ?? this.end,
      spansMidnight: spansMidnight ?? this.spansMidnight,
    );
  }

  /// How many hours this period represents
  double durationHours() {
    if (!spansMidnight) {
      return (end - start).clamp(0.0, 24.0);
    }
    // Example: 22:00 → 02:00
    return ((24.0 - start) + end).clamp(0.0, 24.0);
  }
}

class HoursOfRestSubmission {
  HoursOfRestSubmission({
    required this.id,
    required this.userName,
    required this.month,
    Map<int, List<WorkPeriod>>? workPeriods,
    Map<int, String>? deviationReasons,
    Set<int>? lockedDays,
    this.crewNameStamp = "",
    this.crewSignature = "", // drawn signature (later)
    this.status = SubmissionStatus.draft,
    this.captainComment,
    this.captainDecisionAt,
    this.captainNameStamp,
    this.captainSignature = "", // optional drawn/pin later
  }) : workPeriods = workPeriods ?? <int, List<WorkPeriod>>{},
       deviationReasons = deviationReasons ?? <int, String>{},
       lockedDays = lockedDays ?? <int>{};

  final String id;
  final String userName;
  final DateTime month;

  /// day (1..31) -> list of work periods
  final Map<int, List<WorkPeriod>> workPeriods;

  /// deviation reason required when rest < minimum
  final Map<int, String> deviationReasons;

  /// Days locked by planner (cannot be edited in HoR UI)
  final Set<int> lockedDays;

  /// Auto stamp from account name
  String crewNameStamp;

  /// Monthly drawn signature (we’ll wire UI later)
  String crewSignature;

  SubmissionStatus status;

  String? captainComment;
  DateTime? captainDecisionAt;

  /// Auto stamp from captain account name
  String? captainNameStamp;

  /// Optional captain signature (later)
  String captainSignature;

  double workedHoursForDay(int day) {
    final periods = workPeriods[day];
    if (periods == null || periods.isEmpty) return 0;

    double sum = 0;
    for (final p in periods) {
      sum += p.durationHours();
    }
    return sum.clamp(0, 24);
  }

  double restHoursForDay(int day) {
    return (24 - workedHoursForDay(day)).clamp(0, 24);
  }
}

/// -------- Archive (immutable snapshots) --------

enum ArchiveDecision { rejected, approved }

@immutable
class HoursOfRestSubmissionSnapshot {
  final String id;
  final String userName;
  final DateTime month;

  final Map<int, List<WorkPeriod>> workPeriods;
  final Map<int, String> deviationReasons;

  final String crewNameStamp;
  final String crewSignature;

  final ArchiveDecision decision;
  final String? captainComment;
  final DateTime decisionAt;
  final String captainNameStamp;

  /// File path to the generated, template-based PDF saved at approval time.
  /// Null for rejected snapshots (or older records).
  final String? approvedPdfPath;

  const HoursOfRestSubmissionSnapshot({
    required this.id,
    required this.userName,
    required this.month,
    required this.workPeriods,
    required this.deviationReasons,
    required this.crewNameStamp,
    required this.crewSignature,
    required this.decision,
    required this.captainComment,
    required this.decisionAt,
    required this.captainNameStamp,
    this.approvedPdfPath,
  });

  factory HoursOfRestSubmissionSnapshot.fromSubmission(
    HoursOfRestSubmission s, {
    required ArchiveDecision decision,
    required String captainNameStamp,
    String? captainComment,
    String? approvedPdfPath,
  }) {
    // deep-ish copy: copy day lists so it can’t be edited through references
    final wpCopy = <int, List<WorkPeriod>>{};
    s.workPeriods.forEach((day, list) {
      wpCopy[day] = list
          .map(
            (p) => WorkPeriod(
              start: p.start,
              end: p.end,
              spansMidnight: p.spansMidnight,
            ),
          )
          .toList();
    });

    return HoursOfRestSubmissionSnapshot(
      id: s.id,
      userName: s.userName,
      month: s.month,
      workPeriods: wpCopy,
      deviationReasons: Map<int, String>.from(s.deviationReasons),
      crewNameStamp: s.crewNameStamp,
      crewSignature: s.crewSignature,
      decision: decision,
      captainComment: captainComment,
      decisionAt: DateTime.now(),
      captainNameStamp: captainNameStamp,
      approvedPdfPath: approvedPdfPath,
    );
  }
}
