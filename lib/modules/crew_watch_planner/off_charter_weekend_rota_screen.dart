import 'package:flutter/material.dart';

import '../crew_list/crew_list_repo.dart';
import 'planner_repo.dart';

class OffCharterWeekendRotaScreen extends StatefulWidget {
  final String periodId;
  const OffCharterWeekendRotaScreen({super.key, required this.periodId});

  @override
  State<OffCharterWeekendRotaScreen> createState() =>
      _OffCharterWeekendRotaScreenState();
}

class _OffCharterWeekendRotaScreenState
    extends State<OffCharterWeekendRotaScreen> {
  late List<String> _orderedCrewIds;

  @override
  void initState() {
    super.initState();

    // Prefer saved weekend order; otherwise fall back to the main pool order.
    final saved = PlannerRepo.instance.offWeekendMainPoolOrder(widget.periodId);
    final mainPool = PlannerRepo.instance.offMainPoolOrder(widget.periodId);

    _orderedCrewIds = saved.isNotEmpty
        ? List<String>.from(saved)
        : List<String>.from(mainPool);
  }

  @override
  Widget build(BuildContext context) {
    final crew = CrewListRepo.instance.getAll(includeInactive: true);
    final nameById = {for (final c in crew) c.id: c.fullName};

    // Eligible baseline: use the repo’s main pool order (already filtered by eligibility in regen)
    final eligible = PlannerRepo.instance.offMainPoolOrder(widget.periodId);
    final eligibleSet = eligible.toSet();

    // Keep only still-existing + eligible crew IDs, then append any missing eligible IDs.
    _orderedCrewIds = _orderedCrewIds
        .where((id) => nameById.containsKey(id) && eligibleSet.contains(id))
        .toList();

    final already = _orderedCrewIds.toSet();
    for (final id in eligible) {
      if (!already.contains(id)) _orderedCrewIds.add(id);
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text("Weekend rota order"),
        actions: [
          TextButton(
            onPressed: () {
              PlannerRepo.instance.setOffWeekendMainPoolForPeriod(
                periodId: widget.periodId,
                orderedCrewIds: _orderedCrewIds,
              );
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text("Weekend rota order saved.")),
              );
              Navigator.of(context).pop();
            },
            child: const Text("Save"),
          ),
        ],
      ),
      body: _orderedCrewIds.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text("No eligible crew found for this period."),
              ),
            )
          : ReorderableListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: _orderedCrewIds.length,
              onReorder: (oldIndex, newIndex) {
                setState(() {
                  if (newIndex > oldIndex) newIndex -= 1;
                  final item = _orderedCrewIds.removeAt(oldIndex);
                  _orderedCrewIds.insert(newIndex, item);
                });
              },
              itemBuilder: (context, index) {
                final id = _orderedCrewIds[index];
                final name = nameById[id] ?? "Unknown";
                return Card(
                  key: ValueKey("weekend_crew_$id"),
                  child: ListTile(
                    leading: const Icon(Icons.drag_handle),
                    title: Text(name),
                    subtitle: Text("Position ${index + 1}"),
                  ),
                );
              },
            ),
    );
  }
}
