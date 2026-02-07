import 'package:flutter/material.dart';

import '../crew_list/crew_list_models.dart';
import '../crew_list/crew_list_repo.dart';
import 'planner_models.dart';
import 'planner_repo.dart';

class CharterScheduleGeneratorScreen extends StatefulWidget {
  final PlannerPeriod period;
  final DepartmentPlan deptPlan;
  final bool readOnly;

  const CharterScheduleGeneratorScreen({
    super.key,
    required this.period,
    required this.deptPlan,
    required this.readOnly,
  });

  @override
  State<CharterScheduleGeneratorScreen> createState() =>
      _CharterScheduleGeneratorScreenState();
}

late final TextEditingController _minDutyController;

class _CharterScheduleGeneratorScreenState
    extends State<CharterScheduleGeneratorScreen> {
  late CharterGeneratorConfig _config;

  @override
  void initState() {
    super.initState();
    _config = PlannerRepo.instance.getOrCreateCharterGeneratorConfig(
      deptPlan: widget.deptPlan,
    );

    _minDutyController = TextEditingController(
      text: _config.minDutyHoursPerDay.toString(),
    );
  }

  @override
  void dispose() {
    _minDutyController.dispose();
    super.dispose();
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
        _config = PlannerRepo.instance.getOrCreateCharterGeneratorConfig(
          deptPlan: widget.deptPlan,
        );

        final expectedMinDuty = _config.minDutyHoursPerDay.toString();
        if (_minDutyController.text != expectedMinDuty) {
          _minDutyController.text = expectedMinDuty;
        }

        final crew = CrewListRepo.instance.getAll(includeInactive: true);

        final eligibleDeptCrew = crew.where((c) {
          if (!c.isActive) return false;
          if (!c.isOnBoard) return false;
          if (c.isOnLeave) return false;
          if (!c.watchEligible) return false;
          return c.department == dept;
        }).toList()..sort((a, b) => a.fullName.compareTo(b.fullName));

        return Scaffold(
          appBar: AppBar(title: Text("${dept.label} • Generate schedule")),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        "Applies to the whole charter period",
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        "${_fmt(widget.period.start)} → ${_fmt(widget.period.end)}",
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        "This uses your Day structure slots (Busy/Quiet/Night). "
                        "You can re-run generation anytime and then manually edit shifts after.",
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              Card(
                child: Column(
                  children: [
                    const ListTile(
                      leading: Icon(Icons.group),
                      title: Text("Select crew (department only)"),
                      subtitle: Text(
                        "These names will be used for the suggested schedule.",
                      ),
                    ),
                    const Divider(height: 1),
                    if (eligibleDeptCrew.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(12),
                        child: Text(
                          "No eligible crew found in this department.",
                        ),
                      )
                    else
                      ...eligibleDeptCrew.map((c) {
                        final checked = _config.includedCrewIds.contains(c.id);
                        return CheckboxListTile(
                          value: checked,
                          title: Text(c.fullName),
                          subtitle: Text(c.position),
                          onChanged: widget.readOnly
                              ? null
                              : (v) {
                                  setState(() {
                                    final next = List<String>.from(
                                      _config.includedCrewIds,
                                    );
                                    if (v == true) {
                                      if (!next.contains(c.id)) next.add(c.id);
                                    } else {
                                      next.remove(c.id);
                                    }
                                    final nextNight =
                                        next.contains(_config.nightWatchCrewId)
                                        ? _config.nightWatchCrewId
                                        : null;

                                    _config = _config.copyWith(
                                      includedCrewIds: next,
                                      nightWatchCrewId: nextNight,
                                    );
                                  });
                                },
                        );
                      }),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.people),
                      title: const Text("Crew working this charter"),
                      subtitle: Text(
                        _config.headcount == 0
                            ? "Not set"
                            : "${_config.headcount} crew selected",
                      ),
                      trailing: widget.readOnly
                          ? null
                          : DropdownButton<int>(
                              value: _config.headcount.clamp(
                                0,
                                eligibleDeptCrew.length,
                              ),
                              items: List.generate(
                                eligibleDeptCrew.length + 1,
                                (i) => DropdownMenuItem(
                                  value: i,
                                  child: Text("$i"),
                                ),
                              ),
                              onChanged: (v) {
                                if (v == null) return;
                                setState(() {
                                  _config = _config.copyWith(headcount: v);
                                });
                              },
                            ),
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      secondary: const Icon(Icons.event_repeat),
                      title: const Text("Rotate crew"),
                      subtitle: Text(
                        _config.rotateEnabled
                            ? "Rotate crew every ${_config.rotateEveryDays} day(s)."
                            : "Rotation disabled",
                      ),
                      value: _config.rotateEnabled,
                      onChanged: widget.readOnly
                          ? null
                          : (v) => setState(
                              () =>
                                  _config = _config.copyWith(rotateEnabled: v),
                            ),
                    ),

                    if (_config.rotateEnabled) ...[
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.swap_horiz),
                        title: const Text("Rotate every"),
                        subtitle: Text("${_config.rotateEveryDays} day(s)"),
                        trailing: widget.readOnly
                            ? null
                            : DropdownButton<int>(
                                value: _config.rotateEveryDays,
                                items: const [1, 2, 3, 4, 5, 7, 10, 14]
                                    .map(
                                      (d) => DropdownMenuItem(
                                        value: d,
                                        child: Text("$d"),
                                      ),
                                    )
                                    .toList(growable: false),
                                onChanged: (v) {
                                  if (v == null) return;
                                  setState(
                                    () => _config = _config.copyWith(
                                      rotateEveryDays: v,
                                    ),
                                  );
                                },
                              ),
                      ),
                    ],
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.timer),
                      title: const Text("Min duty hours per day"),
                      subtitle: Text("${_config.minDutyHoursPerDay} hour(s)"),
                      trailing: widget.readOnly
                          ? null
                          : SizedBox(
                              width: 90,
                              child: TextFormField(
                                controller: _minDutyController,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  isDense: true,
                                  border: OutlineInputBorder(),
                                ),
                                onChanged: (v) {
                                  final n = int.tryParse(v);
                                  if (n == null) return;
                                  setState(() {
                                    _config = _config.copyWith(
                                      minDutyHoursPerDay: n.clamp(0, 24),
                                    );
                                  });
                                },
                              ),
                            ),
                    ),
                    ListTile(
                      leading: const Icon(Icons.tune),
                      title: const Text("Strategy"),
                      subtitle: Text(_config.strategy.label),
                      trailing: widget.readOnly
                          ? null
                          : DropdownButton<CharterRotationStrategy>(
                              value: _config.strategy,
                              items: CharterRotationStrategy.values
                                  .map(
                                    (s) => DropdownMenuItem(
                                      value: s,
                                      child: Text(s.label),
                                    ),
                                  )
                                  .toList(growable: false),
                              onChanged: (v) {
                                if (v == null) return;
                                setState(
                                  () => _config = _config.copyWith(strategy: v),
                                );
                              },
                            ),
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      secondary: const Icon(Icons.nights_stay),
                      title: const Text("Night watch"),
                      subtitle: Text(
                        _config.nightRotationEnabled
                            ? "Exactly one person on night • rotate every ${_config.nightRotateEveryDays} day(s)"
                            : "Night watch disabled",
                      ),
                      value: _config.nightRotationEnabled,
                      onChanged: widget.readOnly
                          ? null
                          : (v) => setState(
                              () => _config = _config.copyWith(
                                nightRotationEnabled: v,
                                nightWatchCrewId: v
                                    ? _config.nightWatchCrewId
                                    : null,
                              ),
                            ),
                    ),

                    if (_config.nightRotationEnabled) ...[
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.event_repeat),
                        title: const Text("Rotate night every"),
                        subtitle: Text(
                          "${_config.nightRotateEveryDays} day(s)",
                        ),
                        trailing: widget.readOnly
                            ? null
                            : DropdownButton<int>(
                                value: _config.nightRotateEveryDays,
                                items: const [1, 2, 3, 4, 5, 7, 10, 14]
                                    .map(
                                      (d) => DropdownMenuItem(
                                        value: d,
                                        child: Text("$d"),
                                      ),
                                    )
                                    .toList(growable: false),
                                onChanged: (v) {
                                  if (v == null) return;
                                  setState(
                                    () => _config = _config.copyWith(
                                      nightRotateEveryDays: v,
                                    ),
                                  );
                                },
                              ),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.person),
                        title: const Text("Starting night watch crew"),
                        subtitle: Text(
                          _nameForCrewId(
                                eligibleDeptCrew,
                                _config.nightWatchCrewId,
                              ) ??
                              "Not set",
                        ),
                        trailing: widget.readOnly
                            ? null
                            : DropdownButton<String?>(
                                value: _config.nightWatchCrewId,
                                items: <DropdownMenuItem<String?>>[
                                  const DropdownMenuItem(
                                    value: null,
                                    child: Text("Not set"),
                                  ),
                                  ...eligibleDeptCrew
                                      .where(
                                        (c) => _config.includedCrewIds.contains(
                                          c.id,
                                        ),
                                      )
                                      .map(
                                        (c) => DropdownMenuItem(
                                          value: c.id,
                                          child: Text(c.fullName),
                                        ),
                                      ),
                                ],
                                onChanged: (v) => setState(
                                  () => _config = _config.copyWith(
                                    nightWatchCrewId: v,
                                  ),
                                ),
                              ),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.people_alt),
                        title: const Text("Preselect crew count"),
                        subtitle: Text(
                          _config.includedCrewIds.isEmpty
                              ? "None selected"
                              : "${_config.includedCrewIds.length} selected",
                        ),
                        trailing: widget.readOnly
                            ? null
                            : DropdownButton<int>(
                                value: _config.includedCrewIds.length.clamp(
                                  0,
                                  eligibleDeptCrew.length,
                                ),
                                items: List.generate(
                                  eligibleDeptCrew.length + 1,
                                  (i) => DropdownMenuItem<int>(
                                    value: i,
                                    child: Text("$i"),
                                  ),
                                ),
                                onChanged: (v) {
                                  if (v == null) return;
                                  setState(() {
                                    // Pick first N crew alphabetically (eligibleDeptCrew is already sorted)
                                    final picked = eligibleDeptCrew
                                        .take(v)
                                        .map((c) => c.id)
                                        .toList();

                                    // If night-watch person is no longer in selected, clear it
                                    final nextNight =
                                        picked.contains(
                                          _config.nightWatchCrewId,
                                        )
                                        ? _config.nightWatchCrewId
                                        : null;

                                    _config = _config.copyWith(
                                      includedCrewIds: picked,
                                      nightWatchCrewId: nextNight,
                                    );
                                  });
                                },
                              ),
                      ),
                      SwitchListTile(
                        secondary: const Icon(Icons.layers_outlined),
                        title: const Text("Generate shifts without crew"),
                        subtitle: const Text(
                          "Create shift blocks first, assign people later",
                        ),
                        value: _config.generateUnassignedOnly,
                        onChanged: widget.readOnly
                            ? null
                            : (v) {
                                setState(() {
                                  _config = _config.copyWith(
                                    generateUnassignedOnly: v,
                                  );
                                });
                              },
                      ),
                    ],
                  ],
                ),
              ),

              const SizedBox(height: 12),

              if (!widget.readOnly)
                ElevatedButton.icon(
                  icon: const Icon(Icons.auto_fix_high),
                  label: const Text("Generate suggested schedule"),
                  onPressed: () {
                    // Persist config
                    PlannerRepo.instance.upsertCharterGeneratorConfig(
                      deptPlanId: widget.deptPlan.id,
                      config: _config,
                    );

                    // Generate schedule across whole period using day template slots
                    final ok = PlannerRepo.instance
                        .generateOnCharterSuggestedSchedule(
                          periodId: widget.period.id,
                          deptPlanId: widget.deptPlan.id,
                        );

                    if (!ok) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            "Add Day structure slots and select crew first.",
                          ),
                        ),
                      );
                      return;
                    }

                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text("Suggested schedule generated."),
                      ),
                    );
                    Navigator.of(context).pop();
                  },
                ),
            ],
          ),
        );
      },
    );
  }

  String? _nameForCrewId(List<CrewMember> crew, String? id) {
    if (id == null || id.trim().isEmpty) return null;
    final match = crew.where((c) => c.id == id);
    if (match.isEmpty) return null;
    return match.first.fullName;
  }

  static String _fmt(DateTime d) =>
      "${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')} "
      "${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}";
}
