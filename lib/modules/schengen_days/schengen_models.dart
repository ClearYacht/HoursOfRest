// lib/modules/schengen_days/schengen_models.dart
import 'package:flutter/foundation.dart';

@immutable
class SchengenStayPeriod {
  final DateTime start; // inclusive, local date (00:00)
  final DateTime end; // inclusive, local date (00:00)

  const SchengenStayPeriod({required this.start, required this.end});

  SchengenStayPeriod normalized() {
    final s = _dateOnly(start);
    final e = _dateOnly(end);
    if (!e.isBefore(s)) return SchengenStayPeriod(start: s, end: e);
    return SchengenStayPeriod(start: e, end: s);
  }

  bool containsDate(DateTime d) {
    final day = _dateOnly(d);
    final n = normalized();
    return !day.isBefore(n.start) && !day.isAfter(n.end);
  }

  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);
}
