import 'package:flutter/material.dart';

import '../crew_list/crew_list_repo.dart';
import 'planner_models.dart';
import 'planner_repo.dart';
import 'off_charter_custom_rota_screen.dart'; // ✅ ADD
import 'off_charter_weekend_rota_screen.dart'; // ✅ ADD

class OffCharterReviewScreen extends StatelessWidget {
  final PlannerPeriod period;
  const OffCharterReviewScreen({super.key, required this.period});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([
        PlannerRepo.instance,
        CrewListRepo.instance,
      ]),
      builder: (_, __) {
        final approved = PlannerRepo.instance.isOffCharterApproved(period.id);
        final weekendEnabled = PlannerRepo.instance.offWeekendRotationEnabled(
          period.id,
        );
        final weekendStartCrewId = PlannerRepo.instance.offWeekendStartCrewId(
          period.id,
        );

        // Use the repo’s filtered pool order as dropdown options (eligible crew).
        final eligibleIds = PlannerRepo.instance.offMainPoolOrder(period.id);

        final crew = CrewListRepo.instance.getAll(includeInactive: true);
        final crewById = {for (final c in crew) c.id: c.fullName};

        final start = DateTime(
          period.start.year,
          period.start.month,
          period.start.day,
        );
        final end = DateTime(period.end.year, period.end.month, period.end.day);

        final main = PlannerRepo.instance.offMainAssignments(period.id);
        final separateEng = PlannerRepo.instance.offSeparateEngineering(
          period.id,
        );
        final eng = PlannerRepo.instance.offEngineeringAssignments(period.id);

        final days = <DateTime>[];
        var d = start;
        while (!d.isAfter(end)) {
          days.add(d);
          d = d.add(const Duration(days: 1));
        }

        return Scaffold(
          appBar: AppBar(
            title: const Text("Off-charter • Review"),
            actions: [
              if (!approved)
                TextButton(
                  onPressed: () {
                    PlannerRepo.instance.approveOffCharter(period.id);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text("Off-charter plan approved."),
                      ),
                    );
                  },
                  child: const Text("Approve"),
                ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // ✅ Custom rota order button (replaces “regenerate rotation” concept)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.reorder),
                  title: const Text("Custom watch rota order"),
                  subtitle: const Text(
                    "Drag & drop eligible crew into your preferred order.",
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: approved
                      ? null
                      : () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => OffCharterCustomRotaScreen(
                                periodId: period.id,
                              ),
                            ),
                          );
                        },
                ),
              ),
              const SizedBox(height: 12),

              // ✅ Weekend rotation (separate tiles like the custom rota tile)
              Card(
                child: SwitchListTile(
                  title: const Text("Weekend rotation"),
                  subtitle: const Text(
                    "Use a separate rota for Saturdays and Sundays.",
                  ),
                  value: weekendEnabled,
                  onChanged: approved
                      ? null
                      : (v) {
                          PlannerRepo.instance.setOffWeekendRotationEnabled(
                            period.id,
                            v,
                          );
                        },
                ),
              ),

              if (weekendEnabled) ...[
                const SizedBox(height: 12),

                Card(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                    child: DropdownButtonFormField<String?>(
                      value: weekendStartCrewId,
                      decoration: const InputDecoration(
                        labelText: "First weekend watch starts with",
                        helperText:
                            "Select None to continue from previous periods",
                        border: OutlineInputBorder(),
                      ),
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text("None (continue from previous periods)"),
                        ),
                        ...eligibleIds.map((id) {
                          final name = crewById[id] ?? "Unknown";
                          return DropdownMenuItem<String?>(
                            value: id,
                            child: Text(name),
                          );
                        }),
                      ],
                      onChanged: approved
                          ? null
                          : (val) {
                              PlannerRepo.instance.setOffWeekendStartCrewId(
                                periodId: period.id,
                                crewId: val,
                              );
                            },
                    ),
                  ),
                ),

                const SizedBox(height: 12),

                Card(
                  child: ListTile(
                    leading: const Icon(Icons.reorder),
                    title: const Text("Weekend rota order"),
                    subtitle: const Text(
                      "Drag & drop the weekend rotation order.",
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: approved
                        ? null
                        : () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => OffCharterWeekendRotaScreen(
                                  periodId: period.id,
                                ),
                              ),
                            );
                          },
                  ),
                ),
              ],

              const SizedBox(height: 12),
              const Divider(height: 1),
              const SizedBox(height: 12),

              // Existing day list
              ...List.generate(days.length, (i) {
                final day = days[i];
                final key = PlannerRepo.dateKey(day);

                final mainId = main[key];
                final mainName = mainId == null
                    ? "—"
                    : (crewById[mainId] ?? "Unknown");

                final engId = separateEng ? eng[key] : null;
                final engName = engId == null
                    ? null
                    : (crewById[engId] ?? "Unknown");

                return Column(
                  children: [
                    ListTile(
                      title: Text(
                        key,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      subtitle: Text(
                        separateEng
                            ? "Main: $mainName\nEngineering: ${engName ?? '—'}"
                            : "Main: $mainName",
                      ),
                      isThreeLine: separateEng,
                      trailing: approved ? const Icon(Icons.lock) : null,
                    ),
                    const Divider(height: 1),
                  ],
                );
              }),
            ],
          ),
        );
      },
    );
  }
}
