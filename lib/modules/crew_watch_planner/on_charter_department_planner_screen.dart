// lib/modules/crew_watch_planner/on_charter_department_planner_screen.dart

import 'package:flutter/material.dart';

import '../../core/current_user.dart';
import '../crew_list/crew_list_models.dart';
import '../crew_list/crew_list_repo.dart';
import 'planner_models.dart';
import 'planner_repo.dart';
import 'department_shift_calendar_screen.dart';

class OnCharterDepartmentPlannerScreen extends StatefulWidget {
  final PlannerPeriod period;
  final DepartmentPlan deptPlan;

  const OnCharterDepartmentPlannerScreen({
    super.key,
    required this.period,
    required this.deptPlan,
  });

  @override
  State<OnCharterDepartmentPlannerScreen> createState() =>
      _OnCharterDepartmentPlannerScreenState();
}

class _OnCharterDepartmentPlannerScreenState
    extends State<OnCharterDepartmentPlannerScreen> {
  // Default bands (can be tuned)
  TimeOfDay _busyStart = const TimeOfDay(hour: 8, minute: 0);
  TimeOfDay _busyEnd = const TimeOfDay(hour: 18, minute: 0);
  int _busyCount = 2;

  TimeOfDay _lowStart = const TimeOfDay(hour: 18, minute: 0);
  TimeOfDay _lowEnd = const TimeOfDay(hour: 22, minute: 0);
  int _lowCount = 1;

  TimeOfDay _nightStart = const TimeOfDay(hour: 22, minute: 0);
  TimeOfDay _nightEnd = const TimeOfDay(hour: 8, minute: 0); // spans midnight
  int _nightCount = 1;

  final Set<String> _selectedCrewIds = {};

  @override
  void initState() {
    super.initState();

    // Preselect all eligible crew in this department (can be changed by user)
    final crew = _eligibleDeptCrew();
    for (final c in crew) {
      _selectedCrewIds.add(c.id);
    }
  }

  List<CrewMember> _eligibleDeptCrew() {
    final all = CrewListRepo.instance.getAll(includeInactive: true);

    return all
        .where((c) => c.department == widget.deptPlan.department)
        .where((c) => c.isActive && c.isOnBoard && !c.isOnLeave)
        .toList()
      ..sort((a, b) => a.fullName.compareTo(b.fullName));
  }

  Future<void> _pickTime({
    required String label,
    required TimeOfDay current,
    required void Function(TimeOfDay next) onPicked,
  }) async {
    final t = await showTimePicker(context: context, initialTime: current);
    if (t == null) return;
    setState(() => onPicked(t));
  }

  DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  DateTime _applyTime(DateTime date, TimeOfDay t) =>
      DateTime(date.year, date.month, date.day, t.hour, t.minute);

  bool _withinPeriod(DateTime start, DateTime end) {
    return !start.isBefore(widget.period.start) && !end.isAfter(widget.period.end);
  }

  String _fmtDate(DateTime d) =>
      "${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}";

  String _fmtTime(TimeOfDay t) =>
      "${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}";

  String _fmtDateTime(DateTime d) =>
      "${_fmtDate(d)} ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}";

  List<_BandSpec> _bandSpecs() {
    return [
      _BandSpec(
        key: "busy",
        label: "Busy",
        start: _busyStart,
        end: _busyEnd,
        count: _busyCount,
        icon: Icons.flash_on,
      ),
      _BandSpec(
        key: "low",
        label: "Low activity",
        start: _lowStart,
        end: _lowEnd,
        count: _lowCount,
        icon: Icons.self_improvement,
      ),
      _BandSpec(
        key: "night",
        label: "Night",
        start: _nightStart,
        end: _nightEnd,
        count: _nightCount,
        icon: Icons.nightlight_round,
      ),
    ];
  }

  List<_ProposedShift> _generateSuggested() {
    final crewPool = _selectedCrewIds.toList(growable: false);
    if (crewPool.isEmpty) return const [];

    final specs = _bandSpecs();

    // Iterate date-by-date across the charter period (date portion)
    final startDay = _dateOnly(widget.period.start);
    final endDay = _dateOnly(widget.period.end);

    final out = <_ProposedShift>[];
    int rrIndex = 0;

    DateTime d = startDay;
    while (!d.isAfter(endDay)) {
      for (final spec in specs) {
        if (spec.count <= 0) continue;

        final bandStart = _applyTime(d, spec.start);
        DateTime bandEnd = _applyTime(d, spec.end);

        // If end <= start, treat as spanning midnight into next day (night shift allowed)
        if (!bandEnd.isAfter(bandStart)) {
          bandEnd = bandEnd.add(const Duration(days: 1));
        }

        // Clamp to period window
        final s = bandStart.isBefore(widget.period.start) ? widget.period.start : bandStart;
        final e = bandEnd.isAfter(widget.period.end) ? widget.period.end : bandEnd;

        // Must still be valid
        if (!e.isAfter(s)) continue;

        // Ensure shift lies inside the period window
        if (!_withinPeriod(s, e)) continue;

        // Round robin assignment (repeat if count > pool size)
        final assigned = <String>[];
        for (int i = 0; i < spec.count; i++) {
          assigned.add(crewPool[rrIndex % crewPool.length]);
          rrIndex++;
        }

        out.add(
          _ProposedShift(
            start: s,
            end: e,
            title: "${spec.label} watch",
            assignedCrewIds: assigned,
          ),
        );
      }

      d = d.add(const Duration(days: 1));
    }

    // Sort chronologically
    out.sort((a, b) => a.start.compareTo(b.start));
    return out;
  }

  Future<void> _previewAndSave() async {
    final crewById = {
      for (final c in CrewListRepo.instance.getAll(includeInactive: true)) c.id: c
    };

    final proposed = _generateSuggested();

    if (proposed.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Nothing to generate. Check crew pool / band settings.")),
      );
      return;
    }

    // ✅ Bottom sheet now has an explicit Close (X) + still supports drag-down.
    final confirm = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Header row with Close button
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        "Suggested schedule preview",
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                      ),
                    ),
                    IconButton(
                      tooltip: "Close",
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.of(context).pop(false),
                    ),
                  ],
                ),
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    "If you confirm, these shifts will be added to this department plan.",
                    style: TextStyle(color: Colors.black54),
                  ),
                ),
                const SizedBox(height: 8),
                const Divider(height: 1),

                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: proposed.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (_, i) {
                      final s = proposed[i];
                      final names = s.assignedCrewIds
                          .map((id) => crewById[id]?.fullName ?? "Unknown")
                          .join(", ");

                      return ListTile(
                        leading: const Icon(Icons.schedule),
                        title: Text(s.title),
                        subtitle: Text(
                          "${_fmtDateTime(s.start)} → ${_fmtDateTime(s.end)}\nAssigned: $names",
                        ),
                        isThreeLine: true,
                      );
                    },
                  ),
                ),

                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(context).pop(false),
                        child: const Text("Cancel"),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () => Navigator.of(context).pop(true),
                        child: const Text("Add shifts"),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );

    if (confirm != true) return;

    // Save to repo as PlannerShift items
    for (final s in proposed) {
      PlannerRepo.instance.addShift(
        departmentPlanId: widget.deptPlan.id,
        start: s.start,
        end: s.end,
        label: s.title,
        crewIds: s.assignedCrewIds,
      );
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text("Added ${proposed.length} shifts.")),
    );
  }

  bool _canEdit() {
    final user = CurrentUser.instance;
    if (widget.period.status == PlannerStatus.approved) return false;
    if (user.isManagement) return false;
    if (user.isCaptain) return true;
    if (user.isFirstOfficer) return widget.deptPlan.department == Department.deck;
    if (user.isHod && user.department != null) return user.department == widget.deptPlan.department;
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final canEdit = _canEdit();
    final crew = _eligibleDeptCrew();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.tune),
                title: const Text("Band setup"),
                subtitle: const Text(
                  "Define busy / low activity / night bands and required headcount.",
                ),
              ),
              const Divider(height: 1),

              _BandTile(
                icon: Icons.flash_on,
                label: "Busy",
                start: _busyStart,
                end: _busyEnd,
                count: _busyCount,
                canEdit: canEdit,
                onPickStart: () => _pickTime(
                  label: "Busy start",
                  current: _busyStart,
                  onPicked: (t) => _busyStart = t,
                ),
                onPickEnd: () => _pickTime(
                  label: "Busy end",
                  current: _busyEnd,
                  onPicked: (t) => _busyEnd = t,
                ),
                onCountChanged: (v) => setState(() => _busyCount = v),
                fmtTime: _fmtTime,
              ),

              const Divider(height: 1),

              _BandTile(
                icon: Icons.self_improvement,
                label: "Low activity",
                start: _lowStart,
                end: _lowEnd,
                count: _lowCount,
                canEdit: canEdit,
                onPickStart: () => _pickTime(
                  label: "Low activity start",
                  current: _lowStart,
                  onPicked: (t) => _lowStart = t,
                ),
                onPickEnd: () => _pickTime(
                  label: "Low activity end",
                  current: _lowEnd,
                  onPicked: (t) => _lowEnd = t,
                ),
                onCountChanged: (v) => setState(() => _lowCount = v),
                fmtTime: _fmtTime,
              ),

              const Divider(height: 1),

              _BandTile(
                icon: Icons.nightlight_round,
                label: "Night",
                start: _nightStart,
                end: _nightEnd,
                count: _nightCount,
                canEdit: canEdit,
                onPickStart: () => _pickTime(
                  label: "Night start",
                  current: _nightStart,
                  onPicked: (t) => _nightStart = t,
                ),
                onPickEnd: () => _pickTime(
                  label: "Night end",
                  current: _nightEnd,
                  onPicked: (t) => _nightEnd = t,
                ),
                onCountChanged: (v) => setState(() => _nightCount = v),
                fmtTime: _fmtTime,
              ),
            ],
          ),
        ),

        const SizedBox(height: 12),

        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.groups),
                title: Text("Crew pool • ${widget.deptPlan.department.label}"),
                subtitle: const Text("Select who can be used for suggested scheduling."),
              ),
              const Divider(height: 1),
              if (crew.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text("No eligible crew found (active + onboard + not on leave)."),
                )
              else
                for (final c in crew) ...[
                  CheckboxListTile(
                    value: _selectedCrewIds.contains(c.id),
                    title: Text(c.fullName),
                    subtitle: Text(c.position),
                    onChanged: !canEdit
                        ? null
                        : (v) {
                            setState(() {
                              if (v == true) {
                                _selectedCrewIds.add(c.id);
                              } else {
                                _selectedCrewIds.remove(c.id);
                              }
                            });
                          },
                  ),
                  const Divider(height: 1),
                ],
            ],
          ),
        ),

        const SizedBox(height: 12),

        if (canEdit) ...[
  ElevatedButton.icon(
    icon: const Icon(Icons.auto_awesome),
    label: const Text("Generate suggested schedule"),
    onPressed: _previewAndSave,
  ),
  const SizedBox(height: 10),
  OutlinedButton.icon(
    icon: const Icon(Icons.calendar_month),
    label: const Text("View department schedule calendar"),
    onPressed: () {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => DepartmentShiftCalendarScreen(
            period: widget.period,
            department: widget.deptPlan.department,
          ),
        ),
      );
    },
  ),
] else ...[
  const Padding(
    padding: EdgeInsets.all(8),
    child: Text("This plan is view-only for your role, or the period is approved."),
  ),
  const SizedBox(height: 10),
  OutlinedButton.icon(
    icon: const Icon(Icons.calendar_month),
    label: const Text("View department schedule calendar"),
    onPressed: () {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => DepartmentShiftCalendarScreen(
            period: widget.period,
            department: widget.deptPlan.department,
          ),
        ),
      );
    },
  ),
],
      ],
    );
  }
}

class _BandSpec {
  final String key;
  final String label;
  final TimeOfDay start;
  final TimeOfDay end;
  final int count;
  final IconData icon;

  _BandSpec({
    required this.key,
    required this.label,
    required this.start,
    required this.end,
    required this.count,
    required this.icon,
  });
}

class _ProposedShift {
  final DateTime start;
  final DateTime end;
  final String title;
  final List<String> assignedCrewIds;

  _ProposedShift({
    required this.start,
    required this.end,
    required this.title,
    required this.assignedCrewIds,
  });
}

class _BandTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final TimeOfDay start;
  final TimeOfDay end;
  final int count;
  final bool canEdit;

  final VoidCallback onPickStart;
  final VoidCallback onPickEnd;
  final void Function(int next) onCountChanged;

  final String Function(TimeOfDay t) fmtTime;

  const _BandTile({
    required this.icon,
    required this.label,
    required this.start,
    required this.end,
    required this.count,
    required this.canEdit,
    required this.onPickStart,
    required this.onPickEnd,
    required this.onCountChanged,
    required this.fmtTime,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon),
      title: Text("$label band"),
      subtitle: Text("${fmtTime(start)} → ${fmtTime(end)}"),
      trailing: SizedBox(
        width: 140,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            const Text("x"),
            const SizedBox(width: 6),
            DropdownButton<int>(
              value: count.clamp(0, 12),
              items: List.generate(
                13,
                (i) => DropdownMenuItem(value: i, child: Text("$i")),
              ),
              onChanged: !canEdit ? null : (v) => onCountChanged(v ?? count),
            ),
          ],
        ),
      ),
      onTap: !canEdit ? null : onPickStart,
      onLongPress: !canEdit ? null : onPickEnd,
    );
  }
}