import 'package:flutter/material.dart';

import '../crew_list/crew_list_models.dart';
import '../crew_list/crew_list_repo.dart';
import 'planner_models.dart';
import 'planner_repo.dart';

class DepartmentPlanEditorScreen extends StatefulWidget {
  final PlannerPeriod period;
  final DepartmentPlan deptPlan;

  /// If provided, we are editing an existing shift.
  final String? existingShiftId;

  const DepartmentPlanEditorScreen({
    super.key,
    required this.period,
    required this.deptPlan,
    this.existingShiftId,
  });

  @override
  State<DepartmentPlanEditorScreen> createState() =>
      _DepartmentPlanEditorScreenState();
}

class _DepartmentPlanEditorScreenState extends State<DepartmentPlanEditorScreen> {
  final _labelCtrl = TextEditingController();

  late DateTime _start;
  late DateTime _end;

  /// ✅ This is the key: persistent state that actually changes UI
  final Set<String> _selectedCrewIds = <String>{};

  bool get _isEditing => widget.existingShiftId != null;

  @override
  void initState() {
    super.initState();

    // Defaults
    _start = widget.period.start;
    _end = widget.period.start.add(const Duration(hours: 4));

    // If editing, prefill from existing shift (if found)
    if (_isEditing) {
      final existing = PlannerRepo.instance
          .shiftsForDeptPlan(widget.deptPlan.id)
          .where((s) => s.id == widget.existingShiftId)
          .toList();

      if (existing.isNotEmpty) {
        final s = existing.first;
        _labelCtrl.text = s.label;
        _start = s.start;
        _end = s.end;
        _selectedCrewIds.addAll(s.assignedCrewIds);
      }
    }
  }

  @override
  void dispose() {
    _labelCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dept = widget.deptPlan.department;

    final crew = CrewListRepo.instance
        .getByDepartment(dept, includeInactive: true)
        .where((c) => c.isActive && c.isOnBoard && !c.isOnLeave)
        .toList()
      ..sort((a, b) => a.fullName.compareTo(b.fullName));

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? "${dept.label} • Edit shift" : "${dept.label} • Add shift"),
        actions: [
          IconButton(
            tooltip: "Save",
            icon: const Icon(Icons.save),
            onPressed: _save,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _labelCtrl,
            decoration: const InputDecoration(
              labelText: "Shift label",
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),

          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.play_arrow),
                  title: const Text("Start"),
                  subtitle: Text(_fmtDateTime(_start)),
                  trailing: const Icon(Icons.edit),
                  onTap: _pickStart,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.stop),
                  title: const Text("End"),
                  subtitle: Text(_fmtDateTime(_end)),
                  trailing: const Icon(Icons.edit),
                  onTap: _pickEnd,
                ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                  child: Text(
                    _end.isAfter(_start)
                        ? "Duration: ${_end.difference(_start).inHours}h ${_end.difference(_start).inMinutes.remainder(60)}m"
                        : "End must be after Start",
                    style: TextStyle(
                      color: _end.isAfter(_start) ? null : Colors.red,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          Card(
            child: Column(
              children: [
                const ListTile(
                  leading: Icon(Icons.group),
                  title: Text("Assign crew"),
                  subtitle: Text("Tap names to select/deselect."),
                ),
                const Divider(height: 1),

                if (crew.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text("No active onboard crew found for this department."),
                  )
                else
                  for (final c in crew)
                    _CrewPickTile(
                      crew: c,
                      selected: _selectedCrewIds.contains(c.id),
                      onTap: () {
                        // ✅ This is the fix: toggle + setState
                        setState(() {
                          if (_selectedCrewIds.contains(c.id)) {
                            _selectedCrewIds.remove(c.id);
                          } else {
                            _selectedCrewIds.add(c.id);
                          }
                        });
                      },
                    ),

                const SizedBox(height: 8),
              ],
            ),
          ),

          const SizedBox(height: 16),

          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              icon: const Icon(Icons.save),
              label: const Text("Save shift"),
              onPressed: _save,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _pickStart() async {
    final picked = await showDatePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      initialDate: _start,
    );
    if (picked == null) return;

    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: _start.hour, minute: _start.minute),
    );
    if (t == null) return;

    setState(() {
      _start = DateTime(picked.year, picked.month, picked.day, t.hour, t.minute);

      // Keep end >= start by nudging end if needed
      if (!_end.isAfter(_start)) {
        _end = _start.add(const Duration(hours: 4));
      }
    });
  }

  Future<void> _pickEnd() async {
    final picked = await showDatePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      initialDate: _end,
    );
    if (picked == null) return;

    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: _end.hour, minute: _end.minute),
    );
    if (t == null) return;

    setState(() {
      _end = DateTime(picked.year, picked.month, picked.day, t.hour, t.minute);
    });
  }

  void _save() {
    final label = _labelCtrl.text.trim().isEmpty ? "Shift" : _labelCtrl.text.trim();

    if (!_end.isAfter(_start)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("End must be after Start.")),
      );
      return;
    }

    if (_selectedCrewIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Select at least 1 crew member.")),
      );
      return;
    }

    // If editing, delete existing shift first (simple approach)
    if (_isEditing) {
      PlannerRepo.instance.deleteShiftsForDeptPlanInRange(
        deptPlanId: widget.deptPlan.id,
        start: _start.subtract(const Duration(days: 7)),
        end: _end.add(const Duration(days: 7)),
      );
    }

    PlannerRepo.instance.addShift(
      departmentPlanId: widget.deptPlan.id,
      start: _start,
      end: _end,
      label: label,
      crewIds: _selectedCrewIds.toList(growable: false),
    );

    Navigator.of(context).pop();
  }

  static String _fmtDateTime(DateTime d) =>
      "${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')} "
      "${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}";
}

class _CrewPickTile extends StatelessWidget {
  final CrewMember crew;
  final bool selected;
  final VoidCallback onTap;

  const _CrewPickTile({
    required this.crew,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(selected ? Icons.check_circle : Icons.circle_outlined),
      title: Text(crew.fullName),
      subtitle: Text(crew.position),
      trailing: selected ? const Icon(Icons.check) : null,
      onTap: onTap,
    );
  }
}