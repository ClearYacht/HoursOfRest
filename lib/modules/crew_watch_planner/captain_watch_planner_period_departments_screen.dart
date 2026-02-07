// lib/modules/crew_watch_planner/captain_watch_planner_period_departments_screen.dart

import 'package:flutter/material.dart';

import '../crew_list/crew_list_models.dart';
import 'planner_models.dart';
import 'planner_repo.dart';
import 'charter_calendar_screen.dart';

class CaptainWatchPlannerPeriodDepartmentsScreen extends StatelessWidget {
  final PlannerPeriod period;

  const CaptainWatchPlannerPeriodDepartmentsScreen({
    super.key,
    required this.period,
  });

  String _deptLabel(Department d) {
    switch (d) {
      case Department.deck:
        return "Deck";
      case Department.engineering:
        return "Engineering";
      case Department.interior:
        return "Interior";
      case Department.galley:
        return "Galley";
      case Department.other:
        return "Other";
    }
  }

  String _fmtDate(DateTime d) =>
      "${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}";

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: PlannerRepo.instance,
      builder: (_, __) {
        // For on-charter, show each department calendar via deptPlan.
        final deptPlans = PlannerRepo.instance.deptPlansFor(period.id);

        return Scaffold(
          appBar: AppBar(
            title: Text(
              "Period • ${_fmtDate(period.start)} → ${_fmtDate(period.end)}",
            ),
          ),
          body: period.mode != PlannerMode.onCharter
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Text(
                      "This view is currently for ON-CHARTER department calendars only.",
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(12),
                  itemCount: deptPlans.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (_, i) {
                    final dp = deptPlans[i];

                    return ListTile(
                      leading: const Icon(Icons.calendar_view_day),
                      title: Text(_deptLabel(dp.department)),
                      subtitle: const Text("Open department schedule calendar"),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => CharterCalendarScreen(
                              period: period,
                              deptPlan: dp,
                            ),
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
}
