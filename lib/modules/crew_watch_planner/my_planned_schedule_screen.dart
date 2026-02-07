import 'package:flutter/material.dart';

import '../../core/current_user.dart';
import '../crew_list/crew_list_repo.dart';
import 'planner_models.dart';
import 'planner_repo.dart';
import 'charter_calendar_screen.dart';
import 'off_charter_calendar_review_screen.dart';

class MyPlannedScheduleScreen extends StatelessWidget {
  const MyPlannedScheduleScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = CurrentUser.instance;

    return AnimatedBuilder(
      animation: Listenable.merge([
        PlannerRepo.instance,
        CrewListRepo.instance,
      ]),
      builder: (_, __) {
        // ------------------------------------------------------------
        // Resolve "me" -> crewId (based on display name)
        // ------------------------------------------------------------
        final allCrew = CrewListRepo.instance.getAll(includeInactive: true);
        final me = allCrew
            .where((c) => c.fullName.trim() == user.displayName.trim())
            .toList();
        final myId = me.isNotEmpty ? me.first.id : null;

        final approvedOffCharterPeriods =
            PlannerRepo.instance.periods
                .where((p) => p.mode == PlannerMode.offCharterWeekly)
                .where((p) => PlannerRepo.instance.isOffCharterApproved(p.id))
                // ✅ Only show periods where THIS user actually appears in the rota
                .where(
                  (p) => myId != null
                      ? _isCrewInOffCharterPeriod(periodId: p.id, myId: myId)
                      : false,
                )
                .toList()
              ..sort((a, b) => b.start.compareTo(a.start));

        final myDept = user.department; // may be null

        if (myId == null) {
          return Scaffold(
            appBar: AppBar(title: const Text("My planned schedule")),
            body: const Center(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  "No crew profile matches your display name.\n\n"
                  "Set your name to match a Crew List entry.",
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          );
        }

        // ------------------------------------------------------------
        // ON-CHARTER: show approved periods for MY department only.
        // Tapping opens the SAME calendar view used in HoD planning:
        // CharterCalendarScreen(period + deptPlan).
        // ------------------------------------------------------------
        final charterItems = <_CharterDeptPeriodItem>[];

        if (myDept != null) {
          final approvedCharterPeriods =
              PlannerRepo.instance.periods
                  .where((p) => p.mode == PlannerMode.onCharter)
                  .where((p) => p.status == PlannerStatus.approved)
                  .toList()
                ..sort((a, b) => b.start.compareTo(a.start));

          for (final p in approvedCharterPeriods) {
            final deptPlans = PlannerRepo.instance.deptPlansFor(p.id);
            final dp = deptPlans.where((d) => d.department == myDept).toList();
            if (dp.isEmpty) continue;
            charterItems.add(
              _CharterDeptPeriodItem(period: p, deptPlan: dp.first),
            );
          }
        }

        // ------------------------------------------------------------
        // OFF-CHARTER: show a small “next assignment” banner (optional)
        // ------------------------------------------------------------
        final nextOff = _nextOffCharterAssignment(
          myId: myId,
          now: DateTime.now(),
        );

        return Scaffold(
          appBar: AppBar(title: const Text("My planned schedule")),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (nextOff != null) ...[
                _NextWatchBanner(text: nextOff),
                const SizedBox(height: 12),
              ],

              Card(
                child: Column(
                  children: [
                    const ListTile(
                      leading: Icon(Icons.shield_moon),
                      title: Text("Off-charter watch rota"),
                      subtitle: Text("Shows captain-approved schedules only."),
                    ),
                    const Divider(height: 1),

                    if (approvedOffCharterPeriods.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(16),
                        child: Text(
                          "No approved off-charter watch schedules yet.",
                        ),
                      )
                    else
                      for (final p in approvedOffCharterPeriods) ...[
                        ListTile(
                          leading: const Icon(Icons.verified),
                          title: Text(_fmtPeriod(p)),
                          subtitle: const Text("Tap to view calendar"),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    OffCharterCalendarReviewScreen(period: p),
                              ),
                            );
                          },
                        ),
                        const Divider(height: 1),
                      ],
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // ------------------------------------------------------------
              // MY DEPARTMENT CHARTER CALENDARS (APPROVED ONLY)
              // ------------------------------------------------------------
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.calendar_month),
                      title: Text(
                        myDept == null
                            ? "Department charter calendars"
                            : "${myDept.name.toUpperCase()} • Department charter calendars",
                      ),
                      subtitle: const Text("Shows approved schedules only."),
                    ),
                    const Divider(height: 1),

                    if (myDept == null)
                      const Padding(
                        padding: EdgeInsets.all(16),
                        child: Text(
                          "Your department scope is not set, so on-charter department calendars can’t be shown.\n\n"
                          "Off-charter watch rota will still appear if you are included.",
                          textAlign: TextAlign.center,
                        ),
                      )
                    else if (charterItems.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(16),
                        child: Text(
                          "No approved on-charter schedules found for your department yet.",
                          textAlign: TextAlign.center,
                        ),
                      )
                    else
                      for (final item in charterItems) ...[
                        ListTile(
                          leading: const Icon(Icons.verified),
                          title: Text(_fmtPeriod(item.period)),
                          subtitle: const Text("Tap to view calendar"),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => CharterCalendarScreen(
                                  period: item.period,
                                  deptPlan: item.deptPlan,
                                ),
                              ),
                            );
                          },
                        ),
                        const Divider(height: 1),
                      ],
                  ],
                ),
              ),

              const SizedBox(height: 12),

              // If you still want the old list of “my individual shifts”, we can add it
              // back later — but you asked for the department calendar view.
            ],
          ),
        );
      },
    );
  }

  static String _fmtPeriod(PlannerPeriod p) {
    return "${_fmtDate(p.start)} → ${_fmtDate(p.end)}";
  }

  static String _fmtDate(DateTime d) {
    return "${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}";
  }

  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  /// Finds the next off-charter assignment for this crew member across APPROVED off-charter periods.
  /// Returns a human string like: "Next off-charter watch: 2026-01-06 (Main watch)".
  String? _nextOffCharterAssignment({
    required String myId,
    required DateTime now,
  }) {
    final today = _dateOnly(now);

    final offPeriods =
        PlannerRepo.instance.periods
            .where((p) => p.mode == PlannerMode.offCharterWeekly)
            // ✅ Off-charter approval is NOT period.status — it’s stored in PlannerRepo flags
            .where((p) => PlannerRepo.instance.isOffCharterApproved(p.id))
            .toList()
          ..sort((a, b) => a.start.compareTo(b.start)); // earliest first

    String? bestText;
    DateTime? bestDay;

    for (final p in offPeriods) {
      final start = _dateOnly(p.start);
      final end = _dateOnly(p.end);

      final separateEng = PlannerRepo.instance.offSeparateEngineering(p.id);
      final mainMap = PlannerRepo.instance.offMainAssignments(p.id);
      final engMap = PlannerRepo.instance.offEngineeringAssignments(p.id);
      final punishMap = PlannerRepo.instance.offPunishments(p.id);

      var d = start;
      while (!d.isAfter(end)) {
        if (d.isBefore(today)) {
          d = d.add(const Duration(days: 1));
          continue;
        }

        final key = PlannerRepo.dateKey(d);

        String? match;
        if (mainMap[key] == myId) match = "Main watch";
        if (match == null && separateEng && engMap[key] == myId)
          match = "Engineering watch";
        if (match == null) {
          final punishIds = List<String>.from(punishMap[key] ?? const []);
          if (punishIds.contains(myId)) match = "Punishment watch";
        }

        if (match != null) {
          if (bestDay == null || d.isBefore(bestDay)) {
            bestDay = d;
            bestText =
                "Next off-charter watch: ${PlannerRepo.dateKey(d)} ($match)";
          }
          break; // earliest in this period found
        }

        d = d.add(const Duration(days: 1));
      }
    }

    return bestText;
  }
}

class _CharterDeptPeriodItem {
  final PlannerPeriod period;
  final DepartmentPlan deptPlan;

  _CharterDeptPeriodItem({required this.period, required this.deptPlan});
}

class _NextWatchBanner extends StatelessWidget {
  final String text;

  const _NextWatchBanner({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.blueGrey.withOpacity(0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.blueGrey.withOpacity(0.20)),
      ),
      child: Row(
        children: [
          const Icon(Icons.info_outline),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

bool _isCrewInOffCharterPeriod({
  required String periodId,
  required String myId,
}) {
  // If Captain is not included in the rota rules, do not show anything to Captain
  final includeCaptain = PlannerRepo.instance.offIncludeCaptain(periodId);
  if (CurrentUser.instance.isCaptain && !includeCaptain) return false;

  final separateEng = PlannerRepo.instance.offSeparateEngineering(periodId);

  final mainMap = PlannerRepo.instance.offMainAssignments(periodId);
  final engMap = PlannerRepo.instance.offEngineeringAssignments(periodId);
  final punishMap = PlannerRepo.instance.offPunishments(periodId);

  // ---- Allow matching by either ID or full name (in case repo stores names) ----
  final myName = CurrentUser.instance.displayName.trim();

  bool matchesMe(String v) {
    final vv = v.trim();
    return vv == myId || vv == myName;
  }

  // Main rota assignment
  if (mainMap.values.any(matchesMe)) return true;

  // Engineering rota assignment (only relevant if separateEng is enabled)
  if (separateEng && engMap.values.any(matchesMe)) return true;

  // Punishment assignment
  for (final ids in punishMap.values) {
    if (ids.any(matchesMe)) return true;
  }

  return false;
}
