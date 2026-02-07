import 'package:flutter/material.dart';

import '../crew_list/crew_list_models.dart';
import '../crew_list/crew_list_repo.dart';
import 'planner_models.dart';
import 'planner_repo.dart';

class CharterCalendarScreen extends StatefulWidget {
  final PlannerPeriod period;
  final DepartmentPlan deptPlan;

  static const int tapBlockHours = 4; // tap adds/removes 4h

  const CharterCalendarScreen({
    super.key,
    required this.period,
    required this.deptPlan,
  });

  @override
  State<CharterCalendarScreen> createState() => _CharterCalendarScreenState();
}

class _CharterCalendarScreenState extends State<CharterCalendarScreen> {
  late DateTime _day; // date-only
  bool _hideIssuesBanner = false;

  @override
  void initState() {
    super.initState();
    _day = _dateOnly(widget.period.start);
  }

  void _toggle4hBlockForCrew({required String crewId, required int hour}) {
    final dayStart = DateTime(_day.year, _day.month, _day.day);
    final blockStart = dayStart.add(Duration(hours: hour));

    var blockEnd = blockStart.add(
      const Duration(hours: CharterCalendarScreen.tapBlockHours),
    );

    final dayEnd = dayStart.add(const Duration(days: 1));
    if (blockEnd.isAfter(dayEnd)) blockEnd = dayEnd;

    PlannerRepo.instance.toggleManualCharterBlock(
      deptPlanId: widget.deptPlan.id,
      crewId: crewId,
      blockStart: blockStart,
      blockEnd: blockEnd,
      type: CharterSlotType.normal,
    );
  }

  @override
  Widget build(BuildContext context) {
    final dept = widget.deptPlan.department;

    return AnimatedBuilder(
      animation: Listenable.merge([
        PlannerRepo.instance,
        CrewListRepo.instance,
      ]),
      builder: (_, __) {
        final periodStart = _dateOnly(widget.period.start);
        final periodEnd = _dateOnly(widget.period.end);

        // clamp selected day to period range
        if (_day.isBefore(periodStart)) _day = periodStart;
        if (_day.isAfter(periodEnd)) _day = periodEnd;

        // ---- Generation issues banner data ----
        final issuesAll = PlannerRepo.instance.generationIssuesForDeptPlan(
          widget.deptPlan.id,
        );

        final issuesInPeriod = issuesAll.where((i) {
          final d = DateTime.parse(i.dateKey); // yyyy-mm-dd
          return !d.isBefore(periodStart) && !d.isAfter(periodEnd);
        }).toList()..sort((a, b) => a.dateKey.compareTo(b.dateKey));

        // Crew rows: use department crew (active onboard not on leave)
        final crew =
            CrewListRepo.instance
                .getByDepartment(dept, includeInactive: true)
                .where((c) => c.isActive && c.isOnBoard && !c.isOnLeave)
                .toList()
              ..sort((a, b) => a.fullName.compareTo(b.fullName));

        // Shifts for this dept plan
        final shifts = PlannerRepo.instance.shiftsForDeptPlan(
          widget.deptPlan.id,
        );

        // Build hour map: crewId -> 24 hour blocks
        final blocksByCrew = <String, List<_HourCell>>{};
        for (final c in crew) {
          blocksByCrew[c.id] = List.generate(
            24,
            (h) => _HourCell(hour: h, type: null, conflict: false),
          );
        }

        final dayStart = DateTime(_day.year, _day.month, _day.day, 0, 0);
        final dayEnd = dayStart.add(const Duration(days: 1));

        // Fill blocks by shift overlap
        for (final s in shifts) {
          final overlaps = s.start.isBefore(dayEnd) && s.end.isAfter(dayStart);
          if (!overlaps) continue;

          final slotType = _inferSlotType(s.label);

          for (final crewId in s.assignedCrewIds) {
            final row = blocksByCrew[crewId];
            if (row == null) continue;

            for (int h = 0; h < 24; h++) {
              final hStart = dayStart.add(Duration(hours: h));
              final hEnd = hStart.add(const Duration(hours: 1));

              final hourOverlaps =
                  s.start.isBefore(hEnd) && s.end.isAfter(hStart);
              if (!hourOverlaps) continue;

              if (row[h].type != null && row[h].type != slotType) {
                row[h] = row[h].copyWith(conflict: true);
              } else {
                row[h] = row[h].copyWith(type: slotType);
              }
            }
          }
        }

        // Overlay manual charter blocks (tap edits)
        for (final c in crew) {
          final manual = PlannerRepo.instance.manualCharterBlocksForDay(
            deptPlanId: widget.deptPlan.id,
            crewId: c.id,
            day: _day,
          );

          final row = blocksByCrew[c.id];
          if (row == null) continue;

          for (final it in manual) {
            for (int h = 0; h < 24; h++) {
              final hStart = dayStart.add(Duration(hours: h));
              final hEnd = hStart.add(const Duration(hours: 1));
              final hourOverlaps =
                  it.start.isBefore(hEnd) && it.end.isAfter(hStart);
              if (!hourOverlaps) continue;

              // mark as normal (or you can introduce a "manual" flag later)
              if (row[h].type != null &&
                  row[h].type != CharterSlotType.normal) {
                row[h] = row[h].copyWith(conflict: true);
              } else {
                row[h] = row[h].copyWith(type: CharterSlotType.normal);
              }
            }
          }
        }

        return Scaffold(
          appBar: AppBar(title: Text("${dept.label} • Charter calendar")),
          body: Column(
            children: [
              _DayHeader(
                day: _day,
                canPrev: !_day.isAtSameMomentAs(periodStart),
                canNext: !_day.isAtSameMomentAs(periodEnd),
                onPrev: () => setState(
                  () => _day = _day.subtract(const Duration(days: 1)),
                ),
                onNext: () =>
                    setState(() => _day = _day.add(const Duration(days: 1))),
              ),

              if (!_hideIssuesBanner && issuesInPeriod.isNotEmpty)
                _GenerationIssuesBanner(
                  count: issuesInPeriod.length,
                  onView: () => _showIssuesBottomSheet(context, issuesInPeriod),
                  onDismiss: () => setState(() => _hideIssuesBanner = true),
                ),

              _Legend(),
              const Divider(height: 1),

              // Schedule overview (only here, not on period screen)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                child: SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.grid_view),
                    label: const Text("Schedule overview"),
                    onPressed: shifts.isEmpty
                        ? null
                        : () => _showScheduleOverviewBottomSheet(
                            context,
                            period: widget.period,
                            shifts: shifts,
                          ),
                  ),
                ),
              ),

              Expanded(
                child: crew.isEmpty
                    ? const Center(
                        child: Text(
                          "No onboard crew found for this department.",
                        ),
                      )
                    : _CalendarGrid(
                        crew: crew,
                        blocksByCrew: blocksByCrew,
                        onTapCell: (crewId, hour) {
                          _toggle4hBlockForCrew(crewId: crewId, hour: hour);
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showIssuesBottomSheet(
    BuildContext context,
    List<CharterGenerationIssue> issues,
  ) {
    final byDay = <String, List<CharterGenerationIssue>>{};
    for (final i in issues) {
      byDay.putIfAbsent(i.dateKey, () => []).add(i);
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) {
        final days = byDay.keys.toList()..sort();

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    const Icon(Icons.warning_amber_rounded),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        "Generation issues (${issues.length})",
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                const Text(
                  "These slots could not be staffed without breaking rest limits (min 8h rest/24h).",
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: days.length,
                    itemBuilder: (_, idx) {
                      final day = days[idx];
                      final items = byDay[day]!
                        ..sort((a, b) => a.slotLabel.compareTo(b.slotLabel));

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              day,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 6),
                            for (final it in items)
                              Container(
                                margin: const EdgeInsets.only(bottom: 6),
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  border: Border.all(color: Colors.black12),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(child: Text(it.slotLabel)),
                                    const SizedBox(width: 12),
                                    Text(
                                      "${it.assignedCrew}/${it.requiredCrew}",
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
                ),

                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.close),
                    label: const Text("Close"),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showScheduleOverviewBottomSheet(
    BuildContext context, {
    required PlannerPeriod period,
    required List<PlannerShift> shifts,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: const [
                    Icon(Icons.grid_view),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        "Schedule overview",
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      _OnCharter24hOverview(period: period, shifts: shifts),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.close),
                    label: const Text("Close"),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  static CharterSlotType? _inferSlotType(String label) {
    final l = label.trim().toLowerCase();
    if (l.startsWith("busy")) return CharterSlotType.busy;
    if (l.startsWith("quiet")) return CharterSlotType.quiet;
    if (l.startsWith("night")) return CharterSlotType.night;
    if (l.startsWith("normal")) return CharterSlotType.normal;
    return null;
  }
}

class _DayHeader extends StatelessWidget {
  final DateTime day;
  final bool canPrev;
  final bool canNext;
  final VoidCallback onPrev;
  final VoidCallback onNext;

  const _DayHeader({
    required this.day,
    required this.canPrev,
    required this.canNext,
    required this.onPrev,
    required this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
      child: Row(
        children: [
          IconButton(
            onPressed: canPrev ? onPrev : null,
            icon: const Icon(Icons.chevron_left),
            tooltip: "Previous day",
          ),
          Expanded(
            child: Center(
              child: Text(
                _fmtDay(day),
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          IconButton(
            onPressed: canNext ? onNext : null,
            icon: const Icon(Icons.chevron_right),
            tooltip: "Next day",
          ),
        ],
      ),
    );
  }

  static String _fmtDay(DateTime d) =>
      "${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}";
}

class _Legend extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    Widget chip(Color c, String t) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: c,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 6),
        Text(t),
      ],
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
      child: Wrap(
        spacing: 14,
        runSpacing: 8,
        children: [
          chip(Colors.red.shade300, "Busy"),
          chip(Colors.amber.shade300, "Quiet"),
          chip(Colors.blue.shade300, "Night"),
          chip(Colors.grey.shade300, "Normal"),
          chip(Colors.grey.shade200, "Rest"),
          chip(Colors.purple.shade200, "Conflict"),
        ],
      ),
    );
  }
}

class _CalendarGrid extends StatelessWidget {
  final List<CrewMember> crew;
  final Map<String, List<_HourCell>> blocksByCrew;
  final void Function(String crewId, int hour) onTapCell;

  const _CalendarGrid({
    required this.crew,
    required this.blocksByCrew,
    required this.onTapCell,
  });

  @override
  Widget build(BuildContext context) {
    const nameColWidth = 140.0;
    const cellW = 34.0;
    const cellH = 28.0;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: SizedBox(
        width: nameColWidth + (24 * cellW),
        child: Column(
          children: [
            Container(
              height: 34,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                border: const Border(bottom: BorderSide(width: 1)),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: nameColWidth,
                    child: const Padding(
                      padding: EdgeInsets.only(left: 12),
                      child: Text(
                        "Crew",
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  for (int h = 0; h < 24; h++)
                    SizedBox(
                      width: cellW,
                      child: Center(
                        child: Text(
                          h.toString().padLeft(2, '0'),
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),

            Expanded(
              child: ListView.builder(
                itemCount: crew.length,
                itemBuilder: (_, i) {
                  final c = crew[i];
                  final row =
                      blocksByCrew[c.id] ??
                      List.generate(
                        24,
                        (h) => _HourCell(hour: h, type: null, conflict: false),
                      );

                  return SizedBox(
                    height: cellH,
                    child: Row(
                      children: [
                        SizedBox(
                          width: nameColWidth,
                          child: Padding(
                            padding: const EdgeInsets.only(left: 12),
                            child: Text(
                              c.fullName,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                        for (int h = 0; h < 24; h++)
                          InkWell(
                            onTap: () => onTapCell(c.id, h),
                            child: Container(
                              width: cellW,
                              height: cellH,
                              decoration: BoxDecoration(
                                color: _cellColor(row[h]),
                                border: Border.all(
                                  color: Colors.black12,
                                  width: 0.5,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _cellColor(_HourCell cell) {
    if (cell.conflict) return Colors.purple.shade200;
    final t = cell.type;
    if (t == null) return Colors.grey.shade200;

    switch (t) {
      case CharterSlotType.busy:
        return Colors.red.shade300;
      case CharterSlotType.quiet:
        return Colors.amber.shade300;
      case CharterSlotType.night:
        return Colors.blue.shade300;
      case CharterSlotType.normal:
        return Colors.grey.shade300;
    }
  }
}

class _HourCell {
  final int hour;
  final CharterSlotType? type;
  final bool conflict;

  const _HourCell({
    required this.hour,
    required this.type,
    required this.conflict,
  });

  _HourCell copyWith({CharterSlotType? type, bool? conflict}) {
    return _HourCell(
      hour: hour,
      type: type ?? this.type,
      conflict: conflict ?? this.conflict,
    );
  }
}

class _GenerationIssuesBanner extends StatelessWidget {
  final int count;
  final VoidCallback onView;
  final VoidCallback onDismiss;

  const _GenerationIssuesBanner({
    required this.count,
    required this.onView,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.amber.shade100,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.amber.shade300),
      ),
      child: Row(
        children: [
          const Icon(Icons.warning_amber_rounded),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              "Schedule generation couldn’t fully staff $count slot(s) without breaking rest limits.",
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          TextButton(onPressed: onView, child: const Text("View")),
          TextButton(onPressed: onDismiss, child: const Text("Dismiss")),
        ],
      ),
    );
  }
}

class _OnCharter24hOverview extends StatelessWidget {
  final PlannerPeriod period;
  final List<PlannerShift> shifts;

  const _OnCharter24hOverview({required this.period, required this.shifts});

  DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  List<DateTime> _daysInRange(DateTime start, DateTime end) {
    final s = _dateOnly(start);
    final e = _dateOnly(end);
    final out = <DateTime>[];
    var d = s;
    while (!d.isAfter(e)) {
      out.add(d);
      d = d.add(const Duration(days: 1));
    }
    return out;
  }

  CharterSlotType? _typeFromShiftLabel(String label) {
    final lower = label.toLowerCase();
    if (lower.startsWith("night")) return CharterSlotType.night;
    if (lower.startsWith("busy")) return CharterSlotType.busy;
    if (lower.startsWith("quiet")) return CharterSlotType.quiet;
    if (lower.startsWith("normal")) return CharterSlotType.normal;
    return null;
  }

  int _priority(CharterSlotType t) {
    switch (t) {
      case CharterSlotType.night:
        return 4;
      case CharterSlotType.busy:
        return 3;
      case CharterSlotType.quiet:
        return 2;
      case CharterSlotType.normal:
        return 1;
    }
  }

  Color _colorFor(CharterSlotType? t) {
    if (t == null) return Colors.grey.shade200;
    switch (t) {
      case CharterSlotType.night:
        return Colors.indigo.shade300;
      case CharterSlotType.busy:
        return Colors.blue.shade300;
      case CharterSlotType.quiet:
        return Colors.teal.shade300;
      case CharterSlotType.normal:
        return Colors.orange.shade300;
    }
  }

  String _fmtDay(DateTime d) =>
      "${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}";

  @override
  Widget build(BuildContext context) {
    final days = _daysInRange(period.start, period.end);

    final shiftsByDay = <String, List<PlannerShift>>{};
    for (final s in shifts) {
      var cursor = _dateOnly(s.start);
      final lastDay = _dateOnly(s.end);
      while (!cursor.isAfter(lastDay)) {
        final key = _fmtDay(cursor);
        shiftsByDay.putIfAbsent(key, () => <PlannerShift>[]).add(s);
        cursor = cursor.add(const Duration(days: 1));
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _OnCharterLegendRow(
          night: _colorFor(CharterSlotType.night),
          busy: _colorFor(CharterSlotType.busy),
          quiet: _colorFor(CharterSlotType.quiet),
          normal: _colorFor(CharterSlotType.normal),
          none: _colorFor(null),
        ),
        const SizedBox(height: 10),

        ...days.map((day) {
          final dayKey = _fmtDay(day);
          final dayShifts = shiftsByDay[dayKey] ?? const <PlannerShift>[];

          final hourTypes = List<CharterSlotType?>.filled(24, null);

          for (final s in dayShifts) {
            final t = _typeFromShiftLabel(s.label);
            if (t == null) continue;

            final dayStart = DateTime(day.year, day.month, day.day);
            final dayEnd = dayStart.add(const Duration(days: 1));

            final overlapStart = s.start.isAfter(dayStart) ? s.start : dayStart;
            final overlapEnd = s.end.isBefore(dayEnd) ? s.end : dayEnd;

            if (!overlapEnd.isAfter(overlapStart)) continue;

            for (int h = 0; h < 24; h++) {
              final hStart = dayStart.add(Duration(hours: h));
              final hEnd = hStart.add(const Duration(hours: 1));

              final intersects =
                  overlapStart.isBefore(hEnd) && overlapEnd.isAfter(hStart);
              if (!intersects) continue;

              final existing = hourTypes[h];
              if (existing == null || _priority(t) > _priority(existing)) {
                hourTypes[h] = t;
              }
            }
          }

          return Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    dayKey,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 10),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: 24,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 6,
                          mainAxisSpacing: 6,
                          crossAxisSpacing: 6,
                          childAspectRatio: 1.25,
                        ),
                    itemBuilder: (_, i) {
                      final t = hourTypes[i];
                      final bg = _colorFor(t);

                      return Container(
                        decoration: BoxDecoration(
                          color: bg,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.black12, width: 0.5),
                        ),
                        child: Center(
                          child: Text(
                            i.toString().padLeft(2, '0'),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }
}

class _OnCharterLegendRow extends StatelessWidget {
  final Color night;
  final Color busy;
  final Color quiet;
  final Color normal;
  final Color none;

  const _OnCharterLegendRow({
    required this.night,
    required this.busy,
    required this.quiet,
    required this.normal,
    required this.none,
  });

  @override
  Widget build(BuildContext context) {
    Widget chip(Color c, String t) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: c,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 6),
        Text(t),
      ],
    );

    return Wrap(
      spacing: 14,
      runSpacing: 8,
      children: [
        chip(night, "Night"),
        chip(busy, "Busy"),
        chip(quiet, "Quiet"),
        chip(normal, "Normal"),
        chip(none, "Off"),
      ],
    );
  }
}
