import 'package:flutter/material.dart';
import '../../core/current_user.dart';

import '../crew_list/crew_list_models.dart'; // ✅ ADD THIS

import 'planner_models.dart';
import 'planner_repo.dart';
import 'planner_period_detail_screen.dart';

class PlannerDashboardScreen extends StatefulWidget {
  const PlannerDashboardScreen({super.key});

  @override
  State<PlannerDashboardScreen> createState() => _PlannerDashboardScreenState();
}

class _PlannerDashboardScreenState extends State<PlannerDashboardScreen> {
  @override
  Widget build(BuildContext context) {
    final user = CurrentUser.instance;

    // Who can create periods (Captain/FO/HOD). Management = read-only.
    final canCreate = user.isCaptain || user.isFirstOfficer || user.isHod;
    final readOnly = user.isManagement;

    return AnimatedBuilder(
      animation: PlannerRepo.instance,
      builder: (_, __) {
        final periods = PlannerRepo.instance.periods;

        return Scaffold(
          appBar: AppBar(
            title: const Text("Watch planner"),
            actions: [
              if (canCreate && !readOnly)
                IconButton(
                  icon: const Icon(Icons.add),
                  tooltip: "Create planning period",
                  onPressed: () => _createPeriod(context),
                ),
            ],
          ),
          body: periods.isEmpty
              ? const Center(
                  child: Text("No planning periods yet.\nTap + to create one."),
                )
              : ListView.separated(
                  itemCount: periods.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (_, i) {
                    final p = periods[i];

                    final isOnCharter = p.mode == PlannerMode.onCharter;

                    // Dept submission tags (only meaningful for on-charter)
                    final submissions = isOnCharter
                        ? PlannerRepo.instance.deptSubmissionsForPeriod(p.id)
                        : const <Department, bool>{};

                    return ListTile(
                      leading: Icon(
                        p.status == PlannerStatus.approved
                            ? Icons.verified
                            : Icons.edit_calendar,
                      ),
                      title: Text(p.mode.label),
                      subtitle: Text(
                        "${_fmtDate(p.start)} → ${_fmtDate(p.end)} • ${p.status.name}",
                      ),
                      trailing: isOnCharter
                          ? _DeptSubmissionTags(submissions: submissions)
                          : const Icon(Icons.chevron_right),
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => PlannerPeriodDetailScreen(periodId: p.id),
                          ),
                        );
                      },
                    );
                  },
                ),
        );
      },
    );
  }

  Future<void> _createPeriod(BuildContext context) async {
    final user = CurrentUser.instance;

    PlannerMode mode = PlannerMode.offCharterWeekly;

    // Defaults:
    DateTime start = DateTime.now();
    DateTime end = DateTime.now().add(const Duration(days: 7));

    final created = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            Future<void> pickRange() async {
              final initialRange = DateTimeRange(
                start: DateTime(start.year, start.month, start.day),
                end: DateTime(end.year, end.month, end.day),
              );

              final range = await showDateRangePicker(
                context: dialogContext,
                firstDate: DateTime(2020),
                lastDate: DateTime(2100),
                initialDateRange: initialRange,
              );

              if (range == null) return;

              setDialogState(() {
                start = DateTime(range.start.year, range.start.month, range.start.day, start.hour, start.minute);
                end = DateTime(range.end.year, range.end.month, range.end.day, end.hour, end.minute);

                // Enforce off-charter = 08:00 boundary
                if (mode == PlannerMode.offCharterWeekly) {
                  start = DateTime(start.year, start.month, start.day, 8, 0);
                  end = DateTime(end.year, end.month, end.day, 8, 0);
                }

                if (end.isBefore(start)) {
                  end = start.add(const Duration(days: 7));
                }
              });
            }

            return AlertDialog(
              title: const Text("Create planning period"),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<PlannerMode>(
                    initialValue: mode,
                    decoration: const InputDecoration(labelText: "Mode"),
                    items: PlannerMode.values
                        .map((m) => DropdownMenuItem(value: m, child: Text(m.label)))
                        .toList(growable: false),
                    onChanged: (v) {
                      if (v == null) return;
                      setDialogState(() {
                        mode = v;

                        // When switching to off-charter, snap to 08:00.
                        if (mode == PlannerMode.offCharterWeekly) {
                          start = DateTime(start.year, start.month, start.day, 8, 0);
                          end = DateTime(end.year, end.month, end.day, 8, 0);
                        }
                      });
                    },
                  ),
                  const SizedBox(height: 12),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text("Period"),
                    subtitle: Text("${_fmtDate(start)} → ${_fmtDate(end)}"),
                    trailing: const Icon(Icons.date_range),
                    onTap: pickRange,
                  ),
                  if (mode == PlannerMode.offCharterWeekly)
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text(
                        "Off-charter is fixed to 08:00 → 08:00 per day.",
                        style: TextStyle(fontSize: 12, color: Colors.grey),
                        textAlign: TextAlign.center,
                      ),
                    ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                  child: const Text("Cancel"),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.of(dialogContext).pop(true),
                  child: const Text("Create"),
                ),
              ],
            );
          },
        );
      },
    );

    if (created != true) return;

    PlannerRepo.instance.createPeriod(
      mode: mode,
      start: start,
      end: end,
      createdBy: user.displayName,
    );
  }

  static String _fmtDate(DateTime d) =>
      "${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}";
}

class _DeptSubmissionTags extends StatelessWidget {
  final Map<Department, bool> submissions;

  const _DeptSubmissionTags({required this.submissions});

  String _deptLetter(Department d) => d.name.substring(0, 1).toUpperCase();

  @override
  Widget build(BuildContext context) {
    final chips = <Widget>[];

    for (final d in Department.values) {
      final submitted = submissions[d] ?? false;

      chips.add(
        Container(
          width: 22,
          height: 22,
          margin: const EdgeInsets.only(left: 6),
          decoration: BoxDecoration(
            color: submitted ? Colors.green.shade600 : Colors.grey.shade300,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: Colors.black12),
          ),
          child: Center(
            child: Text(
              _deptLetter(d),
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: submitted ? Colors.white : Colors.black87,
              ),
            ),
          ),
        ),
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ...chips,
        const SizedBox(width: 6),
        const Icon(Icons.chevron_right),
      ],
    );
  }
}