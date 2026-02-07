// lib/modules/schengen_days/schengen_repo.dart
import 'dart:collection';
import 'package:flutter/foundation.dart';

import 'schengen_models.dart';

class SchengenRepo extends ChangeNotifier {
  SchengenRepo._();
  static final SchengenRepo instance = SchengenRepo._();

  // Toggle from Setup screen
  bool enabled = true;

  // Manual periods
  final List<SchengenStayPeriod> _periods = [];

  UnmodifiableListView<SchengenStayPeriod> get periods =>
      UnmodifiableListView(_periods);

  // Pending range selection in UI
  DateTime? pendingStart;

  void setPendingStart(DateTime? d) {
    pendingStart = d == null ? null : _dateOnly(d);
    notifyListeners();
  }

  void clearPendingStart() {
    pendingStart = null;
    notifyListeners();
  }

  // --- Configuration (defaults; can be made configurable later)
  static const int allowanceDays = 90;
  static const int rollingWindowDays = 180;

  // --- Public API
  void setEnabled(bool v) {
    enabled = v;
    notifyListeners();
    // TODO: persist enabled state per user
  }

  void clearAll() {
    _periods.clear();
    pendingStart = null;
    notifyListeners();
    // TODO: persist
  }

  void addPeriod(DateTime start, DateTime end) {
    final p = SchengenStayPeriod(start: start, end: end).normalized();
    _periods.add(p);
    _mergeOverlapsInPlace();
    notifyListeners();
    // TODO: persist
  }

  void removePeriodAt(int index) {
    if (index < 0 || index >= _periods.length) return;
    _periods.removeAt(index);
    notifyListeners();
    // TODO: persist
  }

  bool isDateInSchengen(DateTime day) {
    final d = _dateOnly(day);
    for (final p in _periods) {
      if (p.containsDate(d)) return true;
    }
    return false;
  }

  /// Counts days in the rolling window ending on [referenceDay] (inclusive).
  int usedDaysInRollingWindow({DateTime? referenceDay}) {
    final ref = _dateOnly(referenceDay ?? DateTime.now());
    final windowStart = ref.subtract(
      const Duration(days: rollingWindowDays - 1),
    );

    int count = 0;
    for (int i = 0; i < rollingWindowDays; i++) {
      final day = windowStart.add(Duration(days: i));
      if (isDateInSchengen(day)) count++;
    }
    return count;
  }

  int remainingDays({DateTime? referenceDay}) {
    final used = usedDaysInRollingWindow(referenceDay: referenceDay);
    final remaining = allowanceDays - used;
    return remaining < 0 ? 0 : remaining;
  }

  /// Returns the last 180 days ending on [referenceDay] (inclusive), as booleans.
  /// Index 0 = oldest day in window, last index = referenceDay.
  List<bool> barcodeDays({DateTime? referenceDay}) {
    final ref = _dateOnly(referenceDay ?? DateTime.now());
    final windowStart = ref.subtract(
      const Duration(days: rollingWindowDays - 1),
    );
    return List<bool>.generate(rollingWindowDays, (i) {
      final day = windowStart.add(Duration(days: i));
      return isDateInSchengen(day);
    });
  }

  // --- Internal helpers

  void _mergeOverlapsInPlace() {
    if (_periods.isEmpty) return;

    final normalized = _periods.map((p) => p.normalized()).toList()
      ..sort((a, b) => a.start.compareTo(b.start));

    final merged = <SchengenStayPeriod>[];
    SchengenStayPeriod current = normalized.first;

    for (int i = 1; i < normalized.length; i++) {
      final next = normalized[i];

      // overlap OR adjacent (end + 1 day touches next.start)
      final currentEndPlusOne = current.end.add(const Duration(days: 1));
      final overlapsOrAdjacent = !next.start.isAfter(currentEndPlusOne); // <=

      if (overlapsOrAdjacent) {
        final newEnd = next.end.isAfter(current.end) ? next.end : current.end;
        current = SchengenStayPeriod(start: current.start, end: newEnd);
      } else {
        merged.add(current);
        current = next;
      }
    }
    merged.add(current);

    _periods
      ..clear()
      ..addAll(merged);
  }

  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  DateTime dateOnly(DateTime d) => _dateOnly(d);
}
