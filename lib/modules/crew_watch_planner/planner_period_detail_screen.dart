// lib/modules/crew_watch_planner/planner_period_detail_screen.dart

import 'package:flutter/material.dart';

import '../../core/current_user.dart';
import '../crew_list/crew_list_models.dart';
import '../crew_list/crew_list_repo.dart';
import 'planner_models.dart';
import 'planner_repo.dart';

import 'department_plan_editor_screen.dart';
import 'charter_day_template_editor_screen.dart';
import 'charter_generator_config_screen.dart';
import 'charter_calendar_screen.dart';
import 'off_charter_custom_rota_screen.dart';
import 'off_charter_engineering_custom_rota_screen.dart';
import 'watch_planner_pdf_exporter.dart';

class PlannerPeriodDetailScreen extends StatelessWidget {
  final String periodId;

  const PlannerPeriodDetailScreen({super.key, required this.periodId});

  @override
  Widget build(BuildContext context) {
    final user = CurrentUser.instance;

    final canPrintPdf = user.isFirstOfficer || user.isCaptain;

    return AnimatedBuilder(
      animation: Listenable.merge([
        PlannerRepo.instance,
        CrewListRepo.instance,
      ]),
      builder: (_, __) {
        final period = PlannerRepo.instance.periods.firstWhere(
          (p) => p.id == periodId,
        );
        final deptPlans = PlannerRepo.instance.deptPlansFor(periodId);

        // OFF-CHARTER
        if (period.mode == PlannerMode.offCharterWeekly) {
          final approved = PlannerRepo.instance.isOffCharterApproved(periodId);

          final separateEng = PlannerRepo.instance.offSeparateEngineering(
            periodId,
          );
          final submitted = PlannerRepo.instance.isOffCharterSubmitted(
            periodId,
          );
          final me = CurrentUser.instance;

          final isChiefEngineer =
              me.isHod && me.department == Department.engineering;

          // Hide main-rotation UI for Chief Engineer when engineering watch is ON
          final hideMainRotaControls = separateEng && isChiefEngineer;

          // Off-charter stays editable even after Captain approval.
          // We only lock after submit for non-Captain (Captain can always edit).
          final isLocked = submitted && !me.isCaptain;

          return Scaffold(
            appBar: AppBar(
              title: Text("Period • ${period.mode.label}"),
              actions: [
                if (approved && canPrintPdf)
                  IconButton(
                    icon: const Icon(Icons.picture_as_pdf),
                    tooltip: "Print to PDF",
                    onPressed: () {
                      WatchPlannerPdfExporter.printPeriod(
                        context: context,
                        periodId: periodId,
                      );
                    },
                  ),
              ],
            ),
            body: _OffCharterPlannerBody(
              period: period,
              header: Column(
                children: [
                  // MAIN custom rota (hidden for Chief Engineer when engineering watch is ON)
                  if (!hideMainRotaControls)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                      child: Card(
                        child: ListTile(
                          leading: const Icon(Icons.reorder),
                          title: const Text("Custom rota order"),
                          subtitle: const Text(
                            "Drag & drop eligible crew into your preferred order.",
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: isLocked
                              ? null
                              : () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          OffCharterCustomRotaScreen(
                                            periodId: periodId,
                                          ),
                                    ),
                                  );
                                },
                        ),
                      ),
                    ),

                  // ENGINEERING custom rota (Chief Engineer only, only when separate engineering is ON)
                  if (separateEng && isChiefEngineer)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                      child: Card(
                        child: ListTile(
                          leading: const Icon(Icons.reorder),
                          title: const Text("Engineering custom rota order"),
                          subtitle: const Text(
                            "Drag & drop engineering crew into your preferred order.",
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: isLocked
                              ? null
                              : () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          OffCharterEngineeringCustomRotaScreen(
                                            periodId: periodId,
                                          ),
                                    ),
                                  );
                                },
                        ),
                      ),
                    ),

                  // Status banner
                  if (submitted)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.green.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          children: const [
                            Icon(Icons.check_circle, color: Colors.green),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                "Submitted to Captain",
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
        }

        // ✅ ON-CHARTER (role-scoped department tabs)
        final visibleDepts = _visibleDeptsForUser(user);

        if (visibleDepts.isEmpty) {
          return const Scaffold(
            body: Center(
              child: Text("No access to on-charter department planning."),
            ),
          );
        }

        return DefaultTabController(
          length: visibleDepts.length,
          child: Scaffold(
            appBar: AppBar(
              title: Text("Period • ${period.mode.label}"),
              actions: [
                if (period.status == PlannerStatus.approved && canPrintPdf)
                  IconButton(
                    icon: const Icon(Icons.picture_as_pdf),
                    tooltip: "Print to PDF",
                    onPressed: () {
                      WatchPlannerPdfExporter.printPeriod(
                        context: context,
                        periodId: periodId,
                      );
                    },
                  ),
              ],
              bottom: TabBar(
                isScrollable: true,
                tabs: [for (final d in visibleDepts) Tab(text: d.label)],
              ),
            ),
            body: TabBarView(
              children: [
                for (final dept in visibleDepts)
                  _DeptTab(
                    periodId: periodId,
                    period: period,
                    deptPlan: _deptPlanOrPlaceholder(
                      deptPlans: deptPlans,
                      dept: dept,
                      periodId: periodId,
                    ),
                    canEdit: _canEditDept(user, dept, period),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  static DepartmentPlan _deptPlanOrPlaceholder({
    required List<DepartmentPlan> deptPlans,
    required Department dept,
    required String periodId,
  }) {
    final idx = deptPlans.indexWhere((p) => p.department == dept);
    if (idx != -1) return deptPlans[idx];

    return DepartmentPlan(
      id: "missing_${periodId}_${dept.name}",
      periodId: periodId,
      department: dept,
    );
  }

  static List<Department> _visibleDeptsForUser(CurrentUser user) {
    // Captain + Management can view all departments
    if (user.isCaptain || user.isManagement) {
      return Department.values.toList(growable: false);
    }

    // First Officer is the Deck HoD
    if (user.isFirstOfficer) {
      return const [Department.deck];
    }

    // HoD only sees their own department
    if (user.isHod && user.department != null) {
      return [user.department!];
    }

    // Everyone else: no access
    return const [];
  }

  static bool _canEditDept(
    CurrentUser user,
    Department dept,
    PlannerPeriod period,
  ) {
    // Approved is PUBLISHED, not locked.
    // Editing permission is purely role-based.
    if (user.isManagement) return false;
    if (user.isCaptain) return true;

    if (user.isFirstOfficer) return dept == Department.deck;

    if (user.isHod && user.department != null) {
      return user.department == dept;
    }

    return false;
  }
}

class _DeptTab extends StatelessWidget {
  final String periodId;
  final PlannerPeriod period;
  final DepartmentPlan deptPlan;
  final bool canEdit;

  const _DeptTab({
    required this.periodId,
    required this.period,
    required this.deptPlan,
    required this.canEdit,
  });

  bool _canSubmit(CurrentUser user) {
    if (user.isCaptain) return true;

    if (user.isFirstOfficer) {
      return deptPlan.department == Department.deck;
    }

    if (user.isHod && user.department != null) {
      return user.department == deptPlan.department;
    }

    return false;
  }

  @override
  Widget build(BuildContext context) {
    final template = PlannerRepo.instance.getOrCreateCharterTemplate(
      deptPlan: deptPlan,
    );
    final config = PlannerRepo.instance.getOrCreateCharterGeneratorConfig(
      deptPlan: deptPlan,
    );
    final submitted = PlannerRepo.instance.isDeptSubmitted(
      period.id,
      deptPlan.department,
    );
    final canSubmit = _canSubmit(CurrentUser.instance) && canEdit;

    final shiftCount = PlannerRepo.instance
        .shiftsForDeptPlan(deptPlan.id)
        .length;

    return ListView(
      children: [
        if (period.status == PlannerStatus.approved)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            color: Colors.green.withOpacity(0.12),
            child: Row(
              children: const [
                Icon(Icons.check_circle, color: Colors.green),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    "Approved (published) — edits allowed",
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),

        // Day structure
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Card(
            child: ListTile(
              leading: const Icon(Icons.view_timeline),
              title: const Text("Day structure"),
              subtitle: Text(
                template.slots.isEmpty
                    ? "No slots set yet. Add Busy/Quiet/Night slots."
                    : "${template.slots.length} slot(s) configured • tap to edit",
              ),
              trailing: canEdit
                  ? const Icon(Icons.chevron_right)
                  : const Icon(Icons.lock_outline),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => CharterDayTemplateEditorScreen(
                      deptPlan: deptPlan,
                      readOnly: !canEdit,
                    ),
                  ),
                );
              },
            ),
          ),
        ),

        // Generator setup (moved above calendar)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Card(
            child: ListTile(
              leading: const Icon(Icons.auto_awesome),
              title: const Text("Generator setup"),
              subtitle: Text(
                config.includedCrewIds.isEmpty
                    ? "Select crew pool + strategy"
                    : "${config.includedCrewIds.length} crew selected • ${config.strategy.label}",
              ),
              trailing: canEdit
                  ? const Icon(Icons.chevron_right)
                  : const Icon(Icons.lock_outline),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => CharterGeneratorConfigScreen(
                      period: period,
                      deptPlan: deptPlan,
                    ),
                  ),
                );
              },
            ),
          ),
        ),

        // Calendar view tile (moved below generator)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Card(
            child: ListTile(
              leading: const Icon(Icons.calendar_month),
              title: const Text("Calendar view"),
              subtitle: const Text("Excel-style 24h grid for this department."),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (shiftCount > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Theme.of(
                          context,
                        ).colorScheme.primary.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: Theme.of(
                            context,
                          ).colorScheme.primary.withOpacity(0.25),
                        ),
                      ),
                      child: Text(
                        "$shiftCount",
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                    ),
                  const SizedBox(width: 10),
                  const Icon(Icons.chevron_right),
                ],
              ),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => CharterCalendarScreen(
                      period: period,
                      deptPlan: deptPlan,
                    ),
                  ),
                );
              },
            ),
          ),
        ),

        const Divider(height: 1),

        if (canEdit)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                icon: const Icon(Icons.auto_awesome),
                label: const Text("Generate suggested schedule"),
                onPressed: () {
                  final ok = PlannerRepo.instance
                      .generateOnCharterSuggestedSchedule(
                        periodId: period.id,
                        deptPlanId: deptPlan.id,
                      );

                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        ok
                            ? "Suggested schedule generated."
                            : "Cannot generate: set Day structure and select crew first.",
                      ),
                    ),
                  );
                },
              ),
            ),
          ),

        if (canEdit)
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.add),
                  label: const Text("Add shift manually"),
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => DepartmentPlanEditorScreen(
                          period: period,
                          deptPlan: deptPlan,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        if (canSubmit && !submitted)
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  icon: const Icon(Icons.send),
                  label: const Text("Submit to captain"),
                  onPressed: () {
                    PlannerRepo.instance.submitDeptPlan(
                      periodId: period.id,
                      dept: deptPlan.department,
                    );

                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text("Submitted to Captain.")),
                    );
                  },
                ),
              ),
            ),
          ),
      ],
    );
  }
}

// ============================================================================
// OFF-CHARTER UI (restored)
// ============================================================================

class _OffCharterPlannerBody extends StatefulWidget {
  final PlannerPeriod period;
  final Widget? header;

  const _OffCharterPlannerBody({required this.period, this.header});

  @override
  State<_OffCharterPlannerBody> createState() => _OffCharterPlannerBodyState();
}

class _OffCharterPlannerBodyState extends State<_OffCharterPlannerBody> {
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

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([
        PlannerRepo.instance,
        CrewListRepo.instance,
      ]),
      builder: (_, __) {
        final period = widget.period;

        // Pull current plan snapshot (repo seeds it on createPeriod)
        final plan = PlannerRepo.instance.offCharterPlanForPeriod(period.id);

        if (plan == null) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text("Off-charter plan not initialised for this period."),
            ),
          );
        }

        final days = _daysInRange(period.start, period.end);

        final includeCaptain = PlannerRepo.instance.offIncludeCaptain(
          period.id,
        );
        final separateEng = PlannerRepo.instance.offSeparateEngineering(
          period.id,
        );
        final submitted = PlannerRepo.instance.isOffCharterSubmitted(period.id);
        final approved = PlannerRepo.instance.isOffCharterApproved(period.id);

        final user = CurrentUser.instance;

        // Lock after submit for everyone except Captain; approved locks for everyone.
        final isLocked = approved || (submitted && !user.isCaptain);
        final isChiefEngineer =
            user.isHod && user.department == Department.engineering;
        final hideMainRotaControls = separateEng && isChiefEngineer;

        final mainMap = PlannerRepo.instance.offMainAssignments(period.id);
        final punishMapRaw = PlannerRepo.instance.offPunishments(period.id);

        // ✅ force correct typing (guards against any legacy/dynamic maps)
        final Map<String, List<String>> punishMap = {
          for (final e in punishMapRaw.entries)
            e.key: List<String>.from(e.value),
        };
        final engMap = PlannerRepo.instance.offEngineeringAssignments(
          period.id,
        );

        final crewAll = CrewListRepo.instance.getAll(includeInactive: true);

        bool isCaptain(CrewMember c) {
          final p = c.position.trim().toLowerCase();
          return p == "captain" || p.contains("captain");
        }

        bool eligibleBase(CrewMember c) {
          if (!c.isActive) return false;
          if (!c.isOnBoard) return false;
          if (c.isOnLeave) return false;
          if (!c.watchEligible) return false;
          if (!includeCaptain && isCaptain(c)) return false;
          return true;
        }

        final mainPool = crewAll.where(eligibleBase).toList()
          ..sort((a, b) => a.fullName.compareTo(b.fullName));

        final weekendEnabled = PlannerRepo.instance.offWeekendRotationEnabled(
          period.id,
        );
        final selectedWeekendStartId = PlannerRepo.instance
            .offWeekendStartCrewId(period.id);

        // Ensure dropdown value is valid
        final safeWeekendStartId =
            (selectedWeekendStartId != null &&
                mainPool.any((c) => c.id == selectedWeekendStartId))
            ? selectedWeekendStartId
            : null;

        final engPool =
            crewAll
                .where((c) => c.department == Department.engineering)
                .where(eligibleBase)
                .toList()
              ..sort((a, b) => a.fullName.compareTo(b.fullName));

        return ListView(
          padding: const EdgeInsets.all(12),
          children: [
            if (widget.header != null) widget.header!,
            if (widget.header != null) const SizedBox(height: 12),

            Card(
              child: Column(
                children: [
                  const ListTile(
                    leading: Icon(Icons.tune),
                    title: Text("Off-charter setup"),
                    subtitle: Text(
                      "Configure rotation rules and review assignments.",
                    ),
                  ),
                  const Divider(height: 1),

                  // Main-rotation controls (hidden for Chief Engineer when engineering watch is active)
                  if (!hideMainRotaControls) ...[
                    SwitchListTile(
                      title: const Text("Use separate weekend rotation"),
                      subtitle: const Text(
                        "Saturday/Sunday uses its own rotation order.",
                      ),
                      value: weekendEnabled,
                      onChanged: isLocked
                          ? null
                          : (v) => PlannerRepo.instance
                                .setOffWeekendRotationEnabled(period.id, v),
                    ),
                    const Divider(height: 1),

                    if (weekendEnabled) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                        child: DropdownButtonFormField<String>(
                          value: safeWeekendStartId,
                          decoration: const InputDecoration(
                            labelText: "Weekend rotation starts at",
                            helperText:
                                "Choose who gets the FIRST weekend watch in this period (Saturday/Sunday).",
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          items: [
                            const DropdownMenuItem<String>(
                              value: null,
                              child: Text(
                                "Auto (continue from previous period)",
                              ),
                            ),
                            for (final c in mainPool)
                              DropdownMenuItem<String>(
                                value: c.id,
                                child: Text(c.fullName),
                              ),
                          ],
                          onChanged: isLocked
                              ? null
                              : (v) {
                                  PlannerRepo.instance.setOffWeekendStartCrewId(
                                    periodId: period.id,
                                    crewId: v,
                                  );
                                },
                        ),
                      ),
                      const Divider(height: 1),
                    ],
                  ],

                  // Always visible
                  ListTile(
                    leading: const Icon(Icons.engineering),
                    title: const Text("Separate Engineering watch"),
                    subtitle: Text(
                      separateEng
                          ? "Enabled by Captain settings."
                          : "Disabled by Captain settings.",
                    ),
                    trailing: const Icon(Icons.lock_outline),
                  ),
                  const Divider(height: 1),

                  if (!hideMainRotaControls)
                    ListTile(
                      leading: const Icon(Icons.refresh),
                      title: const Text("Regenerate rotation"),
                      subtitle: const Text(
                        "Rebuild schedule from current rules.",
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: isLocked
                          ? null
                          : () {
                              PlannerRepo.instance.regenerateOffCharter(
                                period.id,
                              );
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text("Rotation regenerated."),
                                ),
                              );
                            },
                    ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            const Padding(
              padding: EdgeInsets.only(left: 4, bottom: 8),
              child: Text(
                "Schedule",
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
              ),
            ),

            if (mainPool.isEmpty)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text("No eligible crew found for off-charter rotation."),
              )
            else
              Column(
                children: [
                  // Engineering calendar first for ALL engineering crew when separateEng is ON
                  if (separateEng &&
                      user.department == Department.engineering) ...[
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: _OffCharterEngineeringCalendarGrid(
                          days: days,
                          crew: engPool,
                          engineeringAssignments: engMap,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],

                  // Main calendar
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: _OffCharterCalendarGrid(
                        periodId: period.id,
                        days: days,
                        crew: mainPool,
                        mainAssignments: mainMap,
                        punishments: punishMap,
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  if (!PlannerRepo.instance.isOffCharterApproved(period.id))
                    SafeArea(
                      top: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                        child: SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            icon: const Icon(Icons.send),
                            label: Text(
                              PlannerRepo.instance.isOffCharterSubmitted(
                                    period.id,
                                  )
                                  ? "Submitted to captain"
                                  : "Send to captain",
                            ),
                            onPressed:
                                PlannerRepo.instance.isOffCharterSubmitted(
                                  period.id,
                                )
                                ? null
                                : () {
                                    PlannerRepo.instance
                                        .submitOffCharterToCaptain(period.id);
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          "Off-charter watch sent to captain.",
                                        ),
                                      ),
                                    );
                                  },
                          ),
                        ),
                      ),
                    ),

                  // If not engineering crew, show engineering calendar AFTER main (when enabled)
                  if (separateEng &&
                      user.department != Department.engineering) ...[
                    const SizedBox(height: 12),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: _OffCharterEngineeringCalendarGrid(
                          days: days,
                          crew: engPool,
                          engineeringAssignments: engMap,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
          ],
        );
      },
    );
  }
}

// ignore: unused_element
class _OffCharterDayRow extends StatelessWidget {
  final String periodId;
  final DateTime day;

  final List<CrewMember> mainPool;
  final List<CrewMember> engPool;
  final bool separateEngineering;

  final String? mainAssignedId;
  final String? engAssignedId;
  final List<String> punishmentIds;

  const _OffCharterDayRow({
    required this.periodId,
    required this.day,
    required this.mainPool,
    required this.engPool,
    required this.separateEngineering,
    required this.mainAssignedId,
    required this.engAssignedId,
    required this.punishmentIds,
  });

  String _dayKey() => PlannerRepo.dateKey(day);

  @override
  Widget build(BuildContext context) {
    String? safeMain = mainAssignedId;
    if (safeMain != null && !mainPool.any((c) => c.id == safeMain))
      safeMain = null;

    String? safeEng = engAssignedId;
    if (safeEng != null && !engPool.any((c) => c.id == safeEng)) safeEng = null;

    final punishSet = punishmentIds.toSet();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(_dayKey(), style: const TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 10),

          // Main watch
          Row(
            children: [
              const SizedBox(width: 120, child: Text("Main watch")),
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: safeMain,
                  items: [
                    for (final c in mainPool)
                      DropdownMenuItem(value: c.id, child: Text(c.fullName)),
                  ],
                  onChanged: (v) {
                    if (v == null) return;
                    PlannerRepo.instance.setOffMainAssignment(
                      periodId: periodId,
                      date: day,
                      crewId: v,
                    );
                  },
                  decoration: const InputDecoration(
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
            ],
          ),

          if (separateEngineering) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                const SizedBox(width: 120, child: Text("Engineering")),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: safeEng,
                    items: [
                      for (final c in engPool)
                        DropdownMenuItem(value: c.id, child: Text(c.fullName)),
                    ],
                    onChanged: (v) {
                      if (v == null) return;
                      PlannerRepo.instance.setOffEngineeringAssignment(
                        periodId: periodId,
                        date: day,
                        crewId: v,
                      );
                    },
                    decoration: const InputDecoration(
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
              ],
            ),
          ],

          const SizedBox(height: 10),

          // Punishments (tap chips to toggle)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(width: 120, child: Text("Punishments")),
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final c in mainPool)
                      FilterChip(
                        label: Text(
                          c.fullName.split(" ").first,
                          overflow: TextOverflow.ellipsis,
                        ),
                        selected: punishSet.contains(c.id),
                        onSelected: (isOn) {
                          if (isOn) {
                            PlannerRepo.instance
                                .assignPunishmentAndBumpOffCharter(
                                  periodId: periodId,
                                  punishmentDay: day,
                                  punishmentCrewId: c.id,
                                );
                          } else {
                            PlannerRepo.instance
                                .removePunishmentAndRebuildOffCharter(
                                  periodId: periodId,
                                  day: day,
                                  crewId: c.id,
                                );
                          }
                        },
                      ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
// ============================================================================
// OFF-CHARTER CALENDAR GRID (Captain-dashboard style)
// ============================================================================

class _OffCharterCalendarGrid extends StatelessWidget {
  final String periodId;
  final List<DateTime> days;
  final List<CrewMember> crew;

  final Map<String, String> mainAssignments; // dateKey -> crewId
  final Map<String, List<String>> punishments; // dateKey -> [crewId...]

  const _OffCharterCalendarGrid({
    required this.periodId,
    required this.days,
    required this.crew,
    required this.mainAssignments,
    required this.punishments,
  });

  String _fmtDay(DateTime d) =>
      "${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}";

  @override
  Widget build(BuildContext context) {
    const nameColWidth = 160.0;
    const cellW = 44.0;
    const cellH = 34.0;

    final submitted = PlannerRepo.instance.isOffCharterSubmitted(periodId);
    // Approved does NOT lock editing anymore.
    final isLocked = submitted && !CurrentUser.instance.isCaptain;

    void onGivePunishment(DateTime day, String crewId) {
      if (isLocked) return;

      final key = PlannerRepo.dateKey(day);
      final alreadyPunished = (punishments[key] ?? const <String>[]).contains(
        crewId,
      );

      if (alreadyPunished) {
        // ✅ long-press again removes punishment AND reverses rota bump
        PlannerRepo.instance.removePunishmentAndRebuildOffCharter(
          periodId: periodId,
          day: day,
          crewId: crewId,
        );

        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text("Punishment removed.")));
      } else {
        // ✅ first long-press adds punishment + bumps rota (your current behaviour)
        PlannerRepo.instance.assignPunishmentAndBumpOffCharter(
          periodId: periodId,
          punishmentDay: day,
          punishmentCrewId: crewId,
        );

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Punishment added (rota bumped).")),
        );
      }
    }

    String dayKey(DateTime d) => PlannerRepo.dateKey(d);

    return Column(
      children: [
        _LegendRow(),
        const Divider(height: 1),

        SizedBox(
          height: 520, // tweak if you want taller/shorter
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: nameColWidth + (days.length * cellW),
              child: Column(
                children: [
                  // Header row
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
                        for (final d in days)
                          SizedBox(
                            width: cellW,
                            child: Center(
                              child: Text(
                                _fmtDay(d),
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
                      itemBuilder: (_, row) {
                        final c = crew[row];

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
                              for (final d in days)
                                _DayCell(
                                  day: d,
                                  width: cellW,
                                  height: cellH,
                                  isLocked: isLocked,
                                  isSelectedForWatch:
                                      mainAssignments[dayKey(d)] == c.id,
                                  isPunishment:
                                      (punishments[dayKey(d)] ?? const [])
                                          .contains(c.id),
                                  onLongPress: () => onGivePunishment(d, c.id),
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
          ),
        ),
      ],
    );
  }
}

class _OffCharterEngineeringCalendarGrid extends StatelessWidget {
  final List<DateTime> days;
  final List<CrewMember> crew;

  // dateKey -> crewId
  final Map<String, String> engineeringAssignments;

  const _OffCharterEngineeringCalendarGrid({
    required this.days,
    required this.crew,
    required this.engineeringAssignments,
  });

  String _dayKey(DateTime d) => PlannerRepo.dateKey(d);

  String _fmtDay(DateTime d) =>
      "${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}";

  bool _isWeekend(DateTime d) =>
      d.weekday == DateTime.saturday || d.weekday == DateTime.sunday;

  @override
  Widget build(BuildContext context) {
    const nameColWidth = 160.0;
    const cellW = 44.0;
    const cellH = 34.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(4, 4, 4, 10),
          child: Text(
            "Engineering watch rota",
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
          ),
        ),

        SizedBox(
          height: 520,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: nameColWidth + (days.length * cellW),
              child: Column(
                children: [
                  // Header row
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
                              "Engineering",
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ),
                        for (final d in days)
                          SizedBox(
                            width: cellW,
                            child: Center(
                              child: Text(
                                _fmtDay(d),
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
                      itemBuilder: (_, row) {
                        final c = crew[row];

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
                              for (final d in days)
                                _EngineeringDayCell(
                                  day: d,
                                  width: cellW,
                                  height: cellH,
                                  isSelectedForWatch:
                                      engineeringAssignments[_dayKey(d)] ==
                                      c.id,
                                  isWeekend: _isWeekend(d),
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
          ),
        ),
      ],
    );
  }
}

class _EngineeringDayCell extends StatelessWidget {
  final DateTime day;
  final double width;
  final double height;
  final bool isSelectedForWatch;
  final bool isWeekend;

  const _EngineeringDayCell({
    required this.day,
    required this.width,
    required this.height,
    required this.isSelectedForWatch,
    required this.isWeekend,
  });

  @override
  Widget build(BuildContext context) {
    Color bg = Colors.grey.shade200;

    if (isSelectedForWatch) {
      bg = isWeekend
          ? Colors
                .orange
                .shade400 // weekend engineering watch
          : Colors.blue.shade300; // weekday engineering watch
    }

    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: bg,
        border: Border.all(color: Colors.black12, width: 0.5),
      ),
    );
  }
}

class _LegendRow extends StatelessWidget {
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
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: Wrap(
        spacing: 14,
        runSpacing: 8,
        children: [
          chip(Colors.blue.shade300, "Watch day"),
          chip(Colors.red.shade300, "Punishment"),
          chip(Colors.grey.shade200, "No watch"),
        ],
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  final DateTime day;
  final double width;
  final double height;
  final bool isSelectedForWatch;
  final bool isPunishment;
  final bool isLocked;
  final VoidCallback onLongPress;

  const _DayCell({
    required this.day,
    required this.width,
    required this.height,
    required this.isSelectedForWatch,
    required this.isPunishment,
    required this.isLocked,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final isWeekend =
        day.weekday == DateTime.saturday || day.weekday == DateTime.sunday;

    Color bg = Colors.grey.shade200;

    // Base watch colour
    if (isSelectedForWatch) {
      bg = isWeekend ? Colors.orange.shade400 : Colors.blue.shade300;
    }

    // Punishment always wins
    if (isPunishment) {
      bg = Colors.red.shade300;
    }

    return GestureDetector(
      onLongPress: isLocked ? null : onLongPress,
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: bg,
          border: Border.all(color: Colors.black12, width: 0.5),
        ),
      ),
    );
  }
}

// ignore: unused_element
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
    // Generated labels look like: "Busy • 06:00–14:00" etc
    final lower = label.toLowerCase();
    if (lower.startsWith("night")) return CharterSlotType.night;
    if (lower.startsWith("busy")) return CharterSlotType.busy;
    if (lower.startsWith("quiet")) return CharterSlotType.quiet;
    if (lower.startsWith("normal")) return CharterSlotType.normal;
    return null;
  }

  int _priority(CharterSlotType t) {
    // “wins” when overlaps exist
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

  Color _colorFor(BuildContext context, CharterSlotType? t) {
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

    // dayKey -> list of shifts overlapping that day (for faster lookup)
    final shiftsByDay = <String, List<PlannerShift>>{};
    for (final s in shifts) {
      // A shift may cross midnight, so register it on each day it touches.
      var cursor = _dateOnly(s.start);
      final lastDay = _dateOnly(s.end);
      while (!cursor.isAfter(lastDay)) {
        final key =
            "${cursor.year.toString().padLeft(4, '0')}-"
            "${cursor.month.toString().padLeft(2, '0')}-"
            "${cursor.day.toString().padLeft(2, '0')}";
        shiftsByDay.putIfAbsent(key, () => <PlannerShift>[]).add(s);
        cursor = cursor.add(const Duration(days: 1));
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _OnCharterLegendRow(
          night: _colorFor(context, CharterSlotType.night),
          busy: _colorFor(context, CharterSlotType.busy),
          quiet: _colorFor(context, CharterSlotType.quiet),
          normal: _colorFor(context, CharterSlotType.normal),
          none: _colorFor(context, null),
        ),
        const SizedBox(height: 10),

        ...days.map((day) {
          final dayKey = _fmtDay(day);
          final dayShifts = shiftsByDay[dayKey] ?? const <PlannerShift>[];

          // Build 24 “hour tiles” for this day.
          final hourTypes = List<CharterSlotType?>.filled(24, null);

          // For each shift, paint any hours it overlaps on that day.
          for (final s in dayShifts) {
            final t = _typeFromShiftLabel(s.label);
            if (t == null) continue;

            // Intersection window: [day 00:00, nextDay 00:00)
            final dayStart = DateTime(day.year, day.month, day.day);
            final dayEnd = dayStart.add(const Duration(days: 1));

            final overlapStart = s.start.isAfter(dayStart) ? s.start : dayStart;
            final overlapEnd = s.end.isBefore(dayEnd) ? s.end : dayEnd;

            if (!overlapEnd.isAfter(overlapStart)) continue;

            // Mark hours touched by overlap segment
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
                          crossAxisCount: 6, // 6 x 4 = 24 tiles
                          mainAxisSpacing: 6,
                          crossAxisSpacing: 6,
                          childAspectRatio: 1.25,
                        ),
                    itemBuilder: (_, i) {
                      final t = hourTypes[i];
                      final bg = _colorFor(context, t);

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
