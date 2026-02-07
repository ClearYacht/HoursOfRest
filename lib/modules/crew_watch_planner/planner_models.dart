// lib/modules/crew_watch_planner/planner_models.dart
//
// Canonical models file for the Crew Watch Planner module.

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../crew_list/crew_list_models.dart';

// ------------------------------------------------------------
// Period / shift planning (existing)
// ------------------------------------------------------------

enum PlannerMode { onCharter, offCharterWeekly }

extension PlannerModeLabel on PlannerMode {
  String get label {
    switch (this) {
      case PlannerMode.onCharter:
        return "On charter";
      case PlannerMode.offCharterWeekly:
        return "Off charter (weekly watch)";
    }
  }
}

enum PlannerStatus { draft, approved }

@immutable
class PlannerPeriod {
  final String id;
  final PlannerMode mode;
  final DateTime start;
  final DateTime end;
  final PlannerStatus status;
  final String createdBy;

  const PlannerPeriod({
    required this.id,
    required this.mode,
    required this.start,
    required this.end,
    required this.status,
    required this.createdBy,
  });

  PlannerPeriod copyWith({
    PlannerMode? mode,
    DateTime? start,
    DateTime? end,
    PlannerStatus? status,
  }) {
    return PlannerPeriod(
      id: id,
      mode: mode ?? this.mode,
      start: start ?? this.start,
      end: end ?? this.end,
      status: status ?? this.status,
      createdBy: createdBy,
    );
  }
}

@immutable
class DepartmentPlan {
  final String id;
  final String periodId;
  final Department department;

  const DepartmentPlan({
    required this.id,
    required this.periodId,
    required this.department,
  });
}

@immutable
class PlannerShift {
  final String id;
  final String departmentPlanId;
  final DateTime start;
  final DateTime end;
  final String label;
  final List<String> assignedCrewIds;

  const PlannerShift({
    required this.id,
    required this.departmentPlanId,
    required this.start,
    required this.end,
    required this.label,
    required this.assignedCrewIds,
  });
}

// ------------------------------------------------------------
// Off-charter (existing models you already use)
// ------------------------------------------------------------

enum DutyWatchType { main, engineering }

@immutable
class OffCharterWatchPlan {
  final String id;
  final DateTime startDate; // inclusive date at 00:00
  final DateTime endDate; // inclusive date at 00:00
  final bool includeCaptain;
  final bool separateEngineeringWatch;

  /// Ordered crew IDs used for rolling assignment.
  final List<String> rollingOrderCrewIds;

  /// dateKey (yyyy-mm-dd) -> assigned crewId
  final Map<String, String> assignedMainWatchByDate;

  /// Optional engineering watch schedule (only if separateEngineeringWatch == true)
  final Map<String, String> assignedEngineeringWatchByDate;

  final DateTime createdAt;
  final String createdByName;

  const OffCharterWatchPlan({
    required this.id,
    required this.startDate,
    required this.endDate,
    required this.includeCaptain,
    required this.separateEngineeringWatch,
    required this.rollingOrderCrewIds,
    required this.assignedMainWatchByDate,
    required this.assignedEngineeringWatchByDate,
    required this.createdAt,
    required this.createdByName,
  });
}

// ------------------------------------------------------------
// On-charter slot-based day structure (your chosen approach)
// ------------------------------------------------------------

enum CharterSlotType { busy, quiet, night, normal }

extension CharterSlotTypeLabel on CharterSlotType {
  String get label {
    switch (this) {
      case CharterSlotType.busy:
        return "Busy";
      case CharterSlotType.quiet:
        return "Quiet";
      case CharterSlotType.night:
        return "Night";
      case CharterSlotType.normal:
        return "Normal";
    }
  }
}

@immutable
class CharterTimeSlot {
  final String id; // NEW: stable identity for editing

  final CharterSlotType type;
  final int startMinutes; // 0..1439
  final int endMinutes; // 1..1440 (can be < start if spansMidnight = true)
  final bool spansMidnight;
  final int requiredCrew;

  const CharterTimeSlot({
    required this.id,
    required this.type,
    required this.startMinutes,
    required this.endMinutes,
    required this.spansMidnight,
    required this.requiredCrew,
  });

  CharterTimeSlot copyWith({
    String? id,
    CharterSlotType? type,
    int? startMinutes,
    int? endMinutes,
    bool? spansMidnight,
    int? requiredCrew,
  }) {
    return CharterTimeSlot(
      id: id ?? this.id,
      type: type ?? this.type,
      startMinutes: startMinutes ?? this.startMinutes,
      endMinutes: endMinutes ?? this.endMinutes,
      spansMidnight: spansMidnight ?? this.spansMidnight,
      requiredCrew: requiredCrew ?? this.requiredCrew,
    );
  }
}

@immutable
class CharterDayTemplate {
  final String id;

  /// Keyed to DepartmentPlan (NOT Department) so each period+dept can differ.
  final String departmentPlanId;

  /// Multiple slots of each type allowed.
  final List<CharterTimeSlot> slots;

  const CharterDayTemplate({
    required this.id,
    required this.departmentPlanId,
    required this.slots,
  });

  CharterDayTemplate copyWith({List<CharterTimeSlot>? slots}) {
    return CharterDayTemplate(
      id: id,
      departmentPlanId: departmentPlanId,
      slots: slots ?? this.slots,
    );
  }
}

// ------------------------------------------------------------
// On-charter generator config (NEW – required by PlannerRepo)
// ------------------------------------------------------------

enum CharterRotationStrategy {
  rotateAllEvenly,
  rotateNightSeparately,
  busyPriority,
}

extension CharterRotationStrategyLabel on CharterRotationStrategy {
  String get label {
    switch (this) {
      case CharterRotationStrategy.rotateAllEvenly:
        return "Rotate all evenly";
      case CharterRotationStrategy.rotateNightSeparately:
        return "Rotate night separately";
      case CharterRotationStrategy.busyPriority:
        return "Busy slots priority";
    }
  }
}

@immutable
class CharterGeneratorConfig {
  final String deptPlanId;

  /// Crew pool used for this department.
  final List<String> includedCrewIds;

  final int headcount; // how many crew to include from eligible list
  final bool generateUnassignedOnly; // generate slots without assigning crew

  /// Rotate crew assignments every N days (for day time slots).
  final bool rotateEnabled;
  final int rotateEveryDays;

  /// Night watch rules:
  /// - If enabled, night is staffed by exactly ONE crew member at a time
  /// - That crew member changes every [nightRotateEveryDays]
  final bool nightRotationEnabled;
  final int nightRotateEveryDays;

  /// Optional starting crew for night rotation (must be in includedCrewIds)
  final String? nightWatchCrewId;

  /// Minimum duty minutes per day (simple target)
  final int minDutyHoursPerDay;

  /// Strategy kept (you said keep night rules + strategy selection)
  final CharterRotationStrategy strategy;

  const CharterGeneratorConfig({
    required this.deptPlanId,
    required this.includedCrewIds,
    required this.rotateEnabled,
    required this.rotateEveryDays,
    required this.nightRotationEnabled,
    required this.nightRotateEveryDays,
    required this.nightWatchCrewId,
    required this.minDutyHoursPerDay,
    required this.strategy,
    required this.headcount,
    required this.generateUnassignedOnly,
  });

  CharterGeneratorConfig copyWith({
    List<String>? includedCrewIds,
    bool? rotateEnabled,
    int? rotateEveryDays,
    bool? nightRotationEnabled,
    int? nightRotateEveryDays,
    String? nightWatchCrewId,
    int? minDutyHoursPerDay,
    CharterRotationStrategy? strategy,
    int? headcount,
    bool? generateUnassignedOnly,
  }) {
    return CharterGeneratorConfig(
      deptPlanId: deptPlanId,
      includedCrewIds: includedCrewIds ?? this.includedCrewIds,
      rotateEnabled: rotateEnabled ?? this.rotateEnabled,
      rotateEveryDays: rotateEveryDays ?? this.rotateEveryDays,
      nightRotationEnabled: nightRotationEnabled ?? this.nightRotationEnabled,
      nightRotateEveryDays: nightRotateEveryDays ?? this.nightRotateEveryDays,
      nightWatchCrewId: nightWatchCrewId ?? this.nightWatchCrewId,
      minDutyHoursPerDay: minDutyHoursPerDay ?? this.minDutyHoursPerDay,
      strategy: strategy ?? this.strategy,
      headcount: headcount ?? this.headcount,
      generateUnassignedOnly:
          generateUnassignedOnly ?? this.generateUnassignedOnly,
    );
  }
}
