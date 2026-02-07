import 'package:flutter/material.dart';

import '../../core/current_user.dart';
import '../crew_list/crew_list_models.dart';
import '../crew_list/crew_list_repo.dart';
import 'planner_models.dart';
import 'planner_repo.dart';

class DepartmentShiftCalendarScreen extends StatelessWidget {
  final PlannerPeriod period;
  final Department department;

  const DepartmentShiftCalendarScreen({
    super.key,
    required this.period,
    required this.department,
  });

  bool _canViewDepartment(Department dept) {
    final user = CurrentUser.instance;

    // ✅ STRICT interpretation of your request:
    // Only people in that department can view that department.
    //
    // OPTIONAL: If you want Captain/Management to see ALL departments,
    // uncomment the next two lines.
    // if (user.isCaptain) return true;
    // if (user.isManagement) return true;

    if (user.isFirstOfficer) return dept == Department.deck;
    if (user.isHod && user.department != null) return user.department == dept;

    // Fallback for normal crew: must match their scoped department
    if (user.department != null) return user.department == dept;

    return false;
  }

  @override
  Widget build(BuildContext context) {
    if (!_canViewDepartment(department)) {
      return Scaffold(
        appBar: AppBar(title: Text("${department.label} • Schedule")),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              "You can only view the schedule calendar for your own department.",
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }

    // Find deptPlanIds for THIS department in THIS period
    final deptPlanIds = PlannerRepo.instance
        .deptPlansFor(period.id)
        .where((dp) => dp.department == department)
        .map((dp) => dp.id)
        .toSet();

    // Pull all shifts for period, then filter down to dept plans
    final all = PlannerRepo.instance.shiftsForPeriod(period.id);
    final shifts =
        all.where((s) => deptPlanIds.contains(s.departmentPlanId)).toList()
          ..sort((a, b) => a.start.compareTo(b.start));

    // Crew list for rows (active+onboard+not on leave)
    final crew =
        CrewListRepo.instance
            .getByDepartment(department, includeInactive: true)
            .where((c) => c.isActive && c.isOnBoard && !c.isOnLeave)
            .toList()
          ..sort((a, b) => a.fullName.compareTo(b.fullName));

    final crewById = {for (final c in crew) c.id: c};

    return Scaffold(
      appBar: AppBar(title: Text("${department.label} • Schedule calendar")),
      body: _DepartmentScheduleGrid(
        period: period,
        crew: crew,
        crewById: crewById,
        shifts: shifts,
      ),
    );
  }
}

class _DepartmentScheduleGrid extends StatefulWidget {
  final PlannerPeriod period;
  final List<CrewMember> crew;
  final Map<String, CrewMember> crewById;
  final List<PlannerShift> shifts;

  const _DepartmentScheduleGrid({
    required this.period,
    required this.crew,
    required this.crewById,
    required this.shifts,
  });

  @override
  State<_DepartmentScheduleGrid> createState() =>
      _DepartmentScheduleGridState();
}

class _DepartmentScheduleGridState extends State<_DepartmentScheduleGrid> {
  static const int stepMinutes = 30;
  static const double cellW = 44;
  static const double rowH = 44;
  static const double nameColW = 160;
  static const double headerH = 34;

  late final List<DateTime> _days;
  int _dayIndex = 0;

  bool _hasGeneratedSomethingForDay(List<PlannerShift> dayShifts) {
    // Simple rule for now: if there are any shifts at all, generation happened.
    // Later we can make this stricter (e.g. repo flag per deptPlanId).
    return dayShifts.isNotEmpty;
  }

  Future<void> _pickCrewForShift({
    required PlannerShift shift,
    required List<CrewMember> crew,
  }) async {
    final canEdit = _hasGeneratedSomethingForDay(
      widget.shifts.where((s) {
        final day = _days[_dayIndex];
        final dayStart = DateTime(day.year, day.month, day.day);
        final dayEnd = dayStart.add(const Duration(days: 1));
        return s.start.isBefore(dayEnd) && s.end.isAfter(dayStart);
      }).toList(),
    );

    if (!canEdit) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Generate the schedule first, then assign crew."),
        ),
      );
      return;
    }

    final selected = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) {
        return SafeArea(
          child: ListView(
            children: [
              const ListTile(title: Text("Assign this shift to…")),
              for (final c in crew)
                ListTile(
                  title: Text(c.fullName),
                  subtitle: Text(c.position),
                  onTap: () => Navigator.pop(ctx, c.id),
                ),
            ],
          ),
        );
      },
    );

    if (selected == null) return;

    // Step 4C will add this repo method.
    PlannerRepo.instance.reassignShiftSingleCrew(
      shiftId: shift.id,
      crewId: selected,
    );

    setState(() {});
  }

  @override
  void initState() {
    super.initState();
    _days = _buildDays(widget.period.start, widget.period.end);
  }

  List<DateTime> _buildDays(DateTime start, DateTime end) {
    final s = DateTime(start.year, start.month, start.day);
    final e = DateTime(end.year, end.month, end.day);

    final out = <DateTime>[];
    var d = s;
    while (!d.isAfter(e)) {
      out.add(d);
      d = d.add(const Duration(days: 1));
    }
    return out;
  }

  String _dayLabel(DateTime d) =>
      "${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}";

  String _fmtHm(int minutes) {
    final h = (minutes ~/ 60).clamp(0, 23);
    final m = (minutes % 60).clamp(0, 59);
    return "${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}";
  }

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

  @override
  Widget build(BuildContext context) {
    if (widget.crew.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text("No eligible crew found for this department."),
        ),
      );
    }

    final day = _days[_dayIndex];
    final dayStart = DateTime(day.year, day.month, day.day);
    final dayEnd = dayStart.add(const Duration(days: 1));

    final cols = (1440 / stepMinutes).round(); // 48
    final gridW = nameColW + cols * cellW;
    final gridH = headerH + widget.crew.length * rowH;

    // Filter shifts that touch this day
    final dayShifts = widget.shifts.where((s) {
      return s.start.isBefore(dayEnd) && s.end.isAfter(dayStart);
    }).toList();

    return Column(
      children: [
        // Day selector
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
          child: Row(
            children: [
              IconButton(
                onPressed: _dayIndex == 0
                    ? null
                    : () => setState(() => _dayIndex--),
                icon: const Icon(Icons.chevron_left),
              ),
              Expanded(
                child: Center(
                  child: Text(
                    _dayLabel(day),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              IconButton(
                onPressed: _dayIndex == _days.length - 1
                    ? null
                    : () => setState(() => _dayIndex++),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
        ),

        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Container(
              margin: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: InteractiveViewer(
                constrained: false,
                minScale: 0.8,
                maxScale: 2.0,
                child: SizedBox(
                  width: gridW,
                  height: gridH,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _ScheduleGridPainter(
                            cols: cols,
                            cellW: cellW,
                            rowH: rowH,
                            nameColW: nameColW,
                            headerH: headerH,
                            rowCount: widget.crew.length,
                          ),
                        ),
                      ),

                      // Hour header
                      Positioned(
                        left: nameColW,
                        top: 0,
                        right: 0,
                        height: headerH,
                        child: Row(
                          children: List.generate(cols, (i) {
                            final minute = i * stepMinutes;
                            final show = minute % 60 == 0;
                            return SizedBox(
                              width: cellW,
                              height: headerH,
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: show
                                    ? Text(
                                        _fmtHm(minute),
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: Colors.black54,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      )
                                    : const SizedBox.shrink(),
                              ),
                            );
                          }),
                        ),
                      ),

                      // Name column
                      Positioned(
                        left: 0,
                        top: headerH,
                        width: nameColW,
                        bottom: 0,
                        child: Column(
                          children: [
                            for (final c in widget.crew)
                              SizedBox(
                                height: rowH,
                                width: nameColW,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                  ),
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      c.fullName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),

                      // Shift blocks
                      Positioned(
                        left: nameColW,
                        top: headerH,
                        right: 0,
                        bottom: 0,
                        child: Column(
                          children: List.generate(widget.crew.length, (row) {
                            final crewMember = widget.crew[row];

                            return SizedBox(
                              height: rowH,
                              child: Stack(
                                children: [
                                  for (final s in dayShifts)
                                    if (s.assignedCrewIds.contains(
                                      crewMember.id,
                                    ))
                                      _ShiftBlock(
                                        shift: s,
                                        dayStart: dayStart,
                                        dayEnd: dayEnd,
                                        cellW: cellW,
                                        stepMinutes: stepMinutes,
                                        rowH: rowH,
                                        overlapMinutes: _overlapMinutes,
                                        onTap: () => _pickCrewForShift(
                                          shift: s,
                                          crew: widget.crew,
                                        ),
                                      ),
                                ],
                              ),
                            );
                          }),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ShiftBlock extends StatelessWidget {
  final PlannerShift shift;
  final DateTime dayStart;
  final DateTime dayEnd;
  final double cellW;
  final int stepMinutes;
  final double rowH;
  final int Function(DateTime, DateTime, DateTime, DateTime) overlapMinutes;
  final VoidCallback? onTap;

  const _ShiftBlock({
    required this.shift,
    required this.dayStart,
    required this.dayEnd,
    required this.cellW,
    required this.stepMinutes,
    required this.rowH,
    required this.overlapMinutes,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final s = shift.start.isBefore(dayStart) ? dayStart : shift.start;
    final e = shift.end.isAfter(dayEnd) ? dayEnd : shift.end;
    if (!e.isAfter(s)) return const SizedBox.shrink();

    final startMin = s.difference(dayStart).inMinutes.clamp(0, 1440);
    final endMin = e.difference(dayStart).inMinutes.clamp(0, 1440);

    final left = (startMin / stepMinutes) * cellW;
    final width = ((endMin - startMin) / stepMinutes) * cellW;

    return Positioned(
      left: left,
      top: 6,
      width: width <= 2 ? 2 : width,
      height: rowH - 12,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            color: Colors.blue.withOpacity(0.25),
            border: Border.all(color: Colors.blue.withOpacity(0.5)),
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
    );
  }
}

class _ScheduleGridPainter extends CustomPainter {
  final int cols;
  final double cellW;
  final double rowH;
  final double nameColW;
  final double headerH;
  final int rowCount;

  _ScheduleGridPainter({
    required this.cols,
    required this.cellW,
    required this.rowH,
    required this.nameColW,
    required this.headerH,
    required this.rowCount,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final thin = Paint()
      ..color = Colors.black.withOpacity(0.08)
      ..strokeWidth = 1;

    final thick = Paint()
      ..color = Colors.black.withOpacity(0.14)
      ..strokeWidth = 1.2;

    // Vertical grid lines (time)
    for (int c = 0; c <= cols; c++) {
      final x = nameColW + (c * cellW);
      final minutes = c * 30;
      final p = (minutes % 60 == 0) ? thick : thin;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), p);
    }

    // Header divider
    canvas.drawLine(Offset(0, headerH), Offset(size.width, headerH), thick);

    // Horizontal lines
    for (int r = 0; r <= rowCount; r++) {
      final y = headerH + (r * rowH);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), thin);
    }

    // Name column divider
    canvas.drawLine(Offset(nameColW, 0), Offset(nameColW, size.height), thick);
  }

  @override
  bool shouldRepaint(covariant _ScheduleGridPainter oldDelegate) {
    return oldDelegate.cols != cols ||
        oldDelegate.cellW != cellW ||
        oldDelegate.rowH != rowH ||
        oldDelegate.nameColW != nameColW ||
        oldDelegate.headerH != headerH ||
        oldDelegate.rowCount != rowCount;
  }
}
