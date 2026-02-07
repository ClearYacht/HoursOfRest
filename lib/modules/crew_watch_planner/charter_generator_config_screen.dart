import 'package:flutter/material.dart';

import '../crew_list/crew_list_models.dart';
import '../crew_list/crew_list_repo.dart';
import 'planner_models.dart';
import 'planner_repo.dart';

class CharterGeneratorConfigScreen extends StatefulWidget {
  final PlannerPeriod period;
  final DepartmentPlan deptPlan;

  const CharterGeneratorConfigScreen({
    super.key,
    required this.period,
    required this.deptPlan,
  });

  @override
  State<CharterGeneratorConfigScreen> createState() =>
      _CharterGeneratorConfigScreenState();
}

late final TextEditingController _minDutyController;

class _CharterGeneratorConfigScreenState
    extends State<CharterGeneratorConfigScreen> {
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

    final crew =
        CrewListRepo.instance
            .getByDepartment(dept, includeInactive: true)
            .where((c) => c.isActive && c.isOnBoard && !c.isOnLeave)
            .toList()
          ..sort((a, b) => a.fullName.compareTo(b.fullName));

    // Selected crew pool (used by generator)
    final selected = _config.includedCrewIds.toSet();

    // For dropdown display labels
    final crewById = {for (final c in crew) c.id: c};

    // Keep min duty controller synced with config (but don't fight the user mid-typing)
    final expectedText = _config.minDutyHoursPerDay.toString();
    if (_minDutyController.text != expectedText) {
      _minDutyController.text = expectedText;
    }

    String? nightSelected = _config.nightWatchCrewId;
    if (nightSelected != null && !selected.contains(nightSelected)) {
      nightSelected = null;
    }

    if (nightSelected != _config.nightWatchCrewId) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        setState(() {
          _config = _config.copyWith(nightWatchCrewId: null);
        });
      });
    }

    return WillPopScope(
      onWillPop: () async {
        PlannerRepo.instance.upsertCharterGeneratorConfig(
          deptPlanId: widget.deptPlan.id,
          config: _config,
        );
        return true;
      },

      child: Scaffold(
        appBar: AppBar(
          title: Text("${dept.label} • Crew & rotation"),
          actions: [
            IconButton(
              tooltip: "Save",
              icon: const Icon(Icons.save),
              onPressed: () {
                PlannerRepo.instance.upsertCharterGeneratorConfig(
                  deptPlanId: widget.deptPlan.id,
                  config: _config,
                );
                Navigator.of(context).pop();
              },
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.autorenew),
                    title: const Text("Rotation strategy"),
                    subtitle: Text(_strategyLabel(_config.strategy)),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () async {
                      final picked = await _pickStrategy(
                        context,
                        _config.strategy,
                      );
                      if (picked == null) return;
                      setState(() {
                        _config = _config.copyWith(strategy: picked);
                      });
                    },
                  ),
                  const Divider(height: 1),

                  SwitchListTile(
                    secondary: const Icon(Icons.event_repeat),
                    title: const Text("Rotate crew"),
                    subtitle: Text(
                      _config.rotateEnabled
                          ? "Rotate start point every ${_config.rotateEveryDays} day(s)"
                          : "Rotation disabled",
                    ),
                    value: _config.rotateEnabled,
                    onChanged: (v) {
                      setState(() {
                        _config = _config.copyWith(
                          nightRotationEnabled: v,
                          nightWatchCrewId: v ? _config.nightWatchCrewId : null,
                        );
                      });
                    },
                  ),

                  if (_config.rotateEnabled) ...[
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.calendar_month),
                      title: const Text("Rotate every"),
                      subtitle: Text("${_config.rotateEveryDays} day(s)"),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () async {
                        final picked = await _pickRotateDays(
                          context,
                          _config.rotateEveryDays,
                        );
                        if (picked == null) return;
                        setState(() {
                          _config = _config.copyWith(rotateEveryDays: picked);
                        });
                      },
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 12),

            Card(
              child: Column(
                children: [
                  const ListTile(
                    leading: Icon(Icons.group),
                    title: Text("Include crew in generator pool"),
                    subtitle: Text("Tap to select/deselect crew."),
                  ),
                  const Divider(height: 1),
                  if (crew.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(16),
                      child: Text(
                        "No active onboard crew found for this department.",
                      ),
                    )
                  else
                    for (final c in crew)
                      CheckboxListTile(
                        value: selected.contains(c.id),
                        title: Text(c.fullName),
                        subtitle: Text(c.position),
                        onChanged: (v) {
                          setState(() {
                            final next = _config.includedCrewIds.toSet();
                            if (v == true) {
                              next.add(c.id);
                            } else {
                              next.remove(c.id);
                            }

                            // If night selections are removed from pool, clear them.
                            final nextNight =
                                next.contains(_config.nightWatchCrewId)
                                ? _config.nightWatchCrewId
                                : null;

                            _config = _config.copyWith(
                              includedCrewIds: next.toList(growable: false),
                              nightWatchCrewId: nextNight,
                            );
                          });
                        },
                      ),
                  const SizedBox(height: 8),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // ----------------------------
            // NIGHT WATCH DROPDOWNS
            // ----------------------------
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "Night watch",
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),

                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      secondary: const Icon(Icons.nightlight_round),
                      title: const Text("Enable night watch"),
                      subtitle: Text(
                        _config.nightRotationEnabled
                            ? "Exactly one person on night • rotates every ${_config.nightRotateEveryDays} day(s)"
                            : "Night watch disabled",
                      ),
                      value: _config.nightRotationEnabled,
                      onChanged: (v) {
                        setState(() {
                          _config = _config.copyWith(nightRotationEnabled: v);
                        });
                      },
                    ),

                    if (_config.nightRotationEnabled) ...[
                      const SizedBox(height: 10),
                      ListTile(
                        leading: const Icon(Icons.event_repeat),
                        title: const Text("Rotate night every"),
                        subtitle: Text(
                          "${_config.nightRotateEveryDays} day(s)",
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () async {
                          final picked = await _pickRotateDays(
                            context,
                            _config.nightRotateEveryDays,
                          );
                          if (picked == null) return;
                          setState(() {
                            _config = _config.copyWith(
                              nightRotateEveryDays: picked,
                            );
                          });
                        },
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String?>(
                        value: nightSelected,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: "Starting night watch crew",
                          border: OutlineInputBorder(),
                        ),
                        items: _dropdownItemsForSelectedCrew(
                          selected,
                          crewById,
                        ),
                        onChanged: (v) {
                          setState(() {
                            _config = _config.copyWith(nightWatchCrewId: v);
                          });
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),

            const SizedBox(height: 12),

            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        "Min duty hours per day (per person)",
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    SizedBox(
                      width: 110,
                      child: TextFormField(
                        controller: _minDutyController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          isDense: true,
                          border: OutlineInputBorder(),
                        ),
                        onChanged: (v) {
                          final n =
                              int.tryParse(v) ?? _config.minDutyHoursPerDay;
                          setState(() {
                            _config = _config.copyWith(
                              minDutyHoursPerDay: n.clamp(0, 24),
                            );
                          });
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),

            ...[
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  icon: const Icon(Icons.save),
                  label: const Text("Save"),
                  onPressed: () {
                    PlannerRepo.instance.upsertCharterGeneratorConfig(
                      deptPlanId: widget.deptPlan.id,
                      config: _config,
                    );
                    Navigator.of(context).pop();
                  },
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  List<DropdownMenuItem<String?>> _dropdownItemsForSelectedCrew(
    Set<String> selected,
    Map<String, CrewMember> crewById,
  ) {
    final ids = selected.toList(growable: false)
      ..sort((a, b) {
        final an = crewById[a]?.fullName ?? a;
        final bn = crewById[b]?.fullName ?? b;
        return an.compareTo(bn);
      });

    return [
      const DropdownMenuItem<String?>(value: null, child: Text("— Not set —")),
      ...ids.map((id) {
        final name = crewById[id]?.fullName ?? "Unknown";
        return DropdownMenuItem<String?>(value: id, child: Text(name));
      }),
    ];
  }

  String _strategyLabel(CharterRotationStrategy s) {
    switch (s) {
      case CharterRotationStrategy.rotateAllEvenly:
        return "Rotate evenly across all slots";
      case CharterRotationStrategy.rotateNightSeparately:
        return "Rotate night slots separately";
      case CharterRotationStrategy.busyPriority:
        return "Busy slots get priority";
    }
  }

  Future<CharterRotationStrategy?> _pickStrategy(
    BuildContext context,
    CharterRotationStrategy current,
  ) {
    return showModalBottomSheet<CharterRotationStrategy>(
      context: context,
      showDragHandle: true,
      builder: (_) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const ListTile(title: Text("Select rotation strategy")),
              const Divider(height: 1),
              for (final s in CharterRotationStrategy.values)
                ListTile(
                  leading: Icon(
                    s == current ? Icons.check_circle : Icons.circle_outlined,
                  ),
                  title: Text(_strategyLabel(s)),
                  onTap: () => Navigator.of(context).pop(s),
                ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  Future<int?> _pickRotateDays(BuildContext context, int current) async {
    int v = current;
    return showDialog<int>(
      context: context,
      builder: (_) {
        return StatefulBuilder(
          builder: (context, setLocal) {
            return AlertDialog(
              title: const Text("Rotate every N days"),
              content: Row(
                children: [
                  IconButton(
                    onPressed: () => setLocal(() => v = (v - 1).clamp(1, 30)),
                    icon: const Icon(Icons.remove_circle_outline),
                  ),
                  Expanded(
                    child: Center(
                      child: Text(
                        "$v",
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => setLocal(() => v = (v + 1).clamp(1, 30)),
                    icon: const Icon(Icons.add_circle_outline),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(null),
                  child: const Text("Cancel"),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.of(context).pop(v),
                  child: const Text("Save"),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
