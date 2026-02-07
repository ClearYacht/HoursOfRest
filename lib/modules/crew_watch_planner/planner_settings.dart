import 'package:flutter/foundation.dart';

/// Immutable settings snapshot used by PlannerSettings.
@immutable
class PlannerSettingsSnapshot {
  /// Max work hours allowed in any rolling 24h window.
  final int maxHoursIn24;

  /// Min rest hours required in any rolling 24h window.
  final int minRestIn24;

  /// Max work hours allowed in any rolling 7 day window.
  final int maxHoursIn7Days;

  /// Min rest hours required in any rolling 7 day window.
  final int minRestIn7Days;

  const PlannerSettingsSnapshot({
    required this.maxHoursIn24,
    required this.minRestIn24,
    required this.maxHoursIn7Days,
    required this.minRestIn7Days,
  });

  PlannerSettingsSnapshot copyWith({
    int? maxHoursIn24,
    int? minRestIn24,
    int? maxHoursIn7Days,
    int? minRestIn7Days,
  }) {
    return PlannerSettingsSnapshot(
      maxHoursIn24: maxHoursIn24 ?? this.maxHoursIn24,
      minRestIn24: minRestIn24 ?? this.minRestIn24,
      maxHoursIn7Days: maxHoursIn7Days ?? this.maxHoursIn7Days,
      minRestIn7Days: minRestIn7Days ?? this.minRestIn7Days,
    );
  }
}

class PlannerSettings {
  PlannerSettings._();
  static final PlannerSettings instance = PlannerSettings._();

  PlannerSettingsSnapshot _current = const PlannerSettingsSnapshot(
    // Typical baseline assumptions (can be made configurable later)
    maxHoursIn24: 14,
    minRestIn24: 10,
    maxHoursIn7Days: 72,
    minRestIn7Days: 77,
  );

  PlannerSettingsSnapshot get current => _current;

  void update(PlannerSettingsSnapshot next) {
    _current = next;
  }
}
