import 'package:flutter/material.dart';

import '../crew_list/crew_list_models.dart' as crew;
import 'planner_models.dart';
import 'planner_repo.dart';
import 'charter_calendar_screen.dart';
import 'off_charter_calendar_review_screen.dart';
import '../../core/widgets/captain_style_tile.dart';

class CaptainWatchPlannerPeriodsScreen extends StatelessWidget {
  const CaptainWatchPlannerPeriodsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: PlannerRepo.instance,
      builder: (_, __) {
        final periods = PlannerRepo.instance.periods.toList()
          ..sort((a, b) => b.start.compareTo(a.start));

        bool isOffCharter(PlannerPeriod p) =>
            p.mode == PlannerMode.offCharterWeekly;

        final onCharter = periods
            .where((p) => !isOffCharter(p))
            // ✅ Only show to Captain AFTER at least one dept has been submitted/approved
            .where((p) {
              for (final d in crew.Department.values) {
                if (PlannerRepo.instance.isDeptSubmitted(p.id, d) ||
                    PlannerRepo.instance.isDeptApproved(p.id, d)) {
                  return true;
                }
              }
              return false;
            })
            .toList();
        final offCharter = periods
            .where(isOffCharter)
            // ✅ Only show to Captain AFTER "Send to captain" has been pressed
            .where(
              (p) =>
                  PlannerRepo.instance.isOffCharterSubmitted(p.id) ||
                  PlannerRepo.instance.isOffCharterApproved(p.id),
            )
            .toList();

        return Scaffold(
          appBar: AppBar(title: const Text("Watch planner • Captain")),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Text(
                "On-charter periods",
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),

              if (onCharter.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(bottom: 16),
                  child: Text("No on-charter periods yet."),
                )
              else
                ...onCharter.map(
                  (p) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _OnCharterPeriodTile(period: p),
                  ),
                ),

              const SizedBox(height: 18),
              const Text(
                "Off-charter periods",
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),

              if (offCharter.isEmpty)
                const Text("No off-charter periods yet.")
              else
                ...offCharter.map(
                  (p) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _OffCharterTile(period: p),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _OnCharterPeriodTile extends StatelessWidget {
  final PlannerPeriod period;
  const _OnCharterPeriodTile({required this.period});

  String chipLetter(crew.Department d) => d.name.substring(0, 1).toUpperCase();

  @override
  Widget build(BuildContext context) {
    final submittedButNotApproved = crew.Department.values
        .where((d) {
          final submitted = PlannerRepo.instance.isDeptSubmitted(period.id, d);
          final approved = PlannerRepo.instance.isDeptApproved(period.id, d);
          return submitted && !approved;
        })
        .toList(growable: false);

    return CaptainStyleTile(
      icon: Icons.calendar_month,
      title:
          "${period.mode.label} • ${_fmt(period.start)} → ${_fmt(period.end)}",
      subtitle: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final d in crew.Department.values)
            _DeptChip(
              letter: chipLetter(d),
              isSubmitted: PlannerRepo.instance.isDeptSubmitted(period.id, d),
              isApproved: PlannerRepo.instance.isDeptApproved(period.id, d),
            ),
        ],
      ),
      trailing: submittedButNotApproved.isEmpty
          ? const Icon(Icons.chevron_right)
          : OutlinedButton(
              onPressed: () {
                for (final d in submittedButNotApproved) {
                  PlannerRepo.instance.approveDeptPlan(
                    periodId: period.id,
                    dept: d,
                  );
                }
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      "Approved ${submittedButNotApproved.length} department(s).",
                    ),
                  ),
                );
              },
              child: const Text("Approve all"),
            ),
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => CaptainPeriodDepartmentsScreen(period: period),
          ),
        );
      },
    );
  }
}

class _OffCharterTile extends StatelessWidget {
  final PlannerPeriod period;
  const _OffCharterTile({required this.period});

  @override
  Widget build(BuildContext context) {
    final submitted = PlannerRepo.instance.isOffCharterSubmitted(period.id);
    final approved = PlannerRepo.instance.isOffCharterApproved(period.id);

    final statusText = approved
        ? "Approved"
        : submitted
        ? "Submitted"
        : "Not submitted";

    return CaptainStyleTile(
      icon: Icons.shield,
      title:
          "${period.mode.label} • ${_fmt(period.start)} → ${_fmt(period.end)}",
      subtitle: Text(statusText),
      trailing: approved
          ? const Icon(Icons.lock, size: 18)
          : OutlinedButton(
              onPressed: (!submitted || approved)
                  ? null
                  : () {
                      PlannerRepo.instance.approveOffCharter(period.id);
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text("Off-charter watch approved."),
                        ),
                      );
                    },
              child: const Text("Approve"),
            ),
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => OffCharterCalendarReviewScreen(period: period),
          ),
        );
      },
    );
  }
}

class CaptainPeriodDepartmentsScreen extends StatelessWidget {
  final PlannerPeriod period;
  const CaptainPeriodDepartmentsScreen({super.key, required this.period});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: PlannerRepo.instance,
      builder: (_, __) {
        final deptPlans = PlannerRepo.instance.deptPlansFor(period.id);

        DepartmentPlan planFor(crew.Department d) {
          final idx = deptPlans.indexWhere((p) => p.department == d);
          if (idx != -1) return deptPlans[idx];

          // ✅ notes: required in your model now
          return DepartmentPlan(
            id: "missing_${period.id}_${d.name}",
            periodId: period.id,
            department: d,
          );
        }

        return Scaffold(
          appBar: AppBar(title: const Text("Department plans")),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              for (final d in crew.Department.values)
                _CaptainDeptTile(period: period, dept: d, deptPlan: planFor(d)),
            ],
          ),
        );
      },
    );
  }
}

class _CaptainDeptTile extends StatelessWidget {
  final PlannerPeriod period;
  final crew.Department dept;
  final DepartmentPlan deptPlan;

  const _CaptainDeptTile({
    required this.period,
    required this.dept,
    required this.deptPlan,
  });

  @override
  Widget build(BuildContext context) {
    final submitted = PlannerRepo.instance.isDeptSubmitted(period.id, dept);
    final approved = PlannerRepo.instance.isDeptApproved(period.id, dept);

    return Card(
      child: ListTile(
        leading: const Icon(Icons.groups),
        title: Text(
          "${dept.name.substring(0, 1).toUpperCase()} • ${dept.name}",
        ),
        subtitle: Text(
          approved
              ? "Approved"
              : submitted
              ? "Submitted"
              : "Not submitted",
        ),
        trailing: approved
            ? const Icon(Icons.lock, size: 18)
            : OutlinedButton(
                onPressed: !submitted
                    ? null
                    : () {
                        PlannerRepo.instance.approveDeptPlan(
                          periodId: period.id,
                          dept: dept,
                        );
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text("${dept.name} approved.")),
                        );
                      },
                child: const Text("Approve"),
              ),
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) =>
                  CharterCalendarScreen(period: period, deptPlan: deptPlan),
            ),
          );
        },
      ),
    );
  }
}

class _DeptChip extends StatelessWidget {
  final String letter;
  final bool isSubmitted;
  final bool isApproved;

  const _DeptChip({
    required this.letter,
    required this.isSubmitted,
    required this.isApproved,
  });

  @override
  Widget build(BuildContext context) {
    final Color bg = isApproved
        ? Colors.green.shade400
        : isSubmitted
        ? Colors.green.shade200
        : Colors.grey.shade300;

    return Container(
      width: 28,
      height: 22,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        letter,
        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
      ),
    );
  }
}

String _fmt(DateTime d) =>
    "${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}";
