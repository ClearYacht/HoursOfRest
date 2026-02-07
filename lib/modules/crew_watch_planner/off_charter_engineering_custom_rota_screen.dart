import 'package:flutter/material.dart';

import '../crew_list/crew_list_models.dart';
import '../crew_list/crew_list_repo.dart';
import 'planner_repo.dart';

class OffCharterEngineeringCustomRotaScreen extends StatefulWidget {
  final String periodId;
  const OffCharterEngineeringCustomRotaScreen({super.key, required this.periodId});

  @override
  State<OffCharterEngineeringCustomRotaScreen> createState() =>
      _OffCharterEngineeringCustomRotaScreenState();
}

class _OffCharterEngineeringCustomRotaScreenState
    extends State<OffCharterEngineeringCustomRotaScreen> {
  late List<String> _orderedCrewIds;

  @override
  void initState() {
    super.initState();

    // Prefer saved custom order; otherwise fall back to eligible engineering list.
    final saved = PlannerRepo.instance.offEngineeringPoolOrder(widget.periodId);
    final eligible = PlannerRepo.instance.offEligibleEngineeringCrewIdsForPeriod(widget.periodId);

    _orderedCrewIds = saved.isNotEmpty
        ? List<String>.from(saved)
        : List<String>.from(eligible);
  }

  @override
  Widget build(BuildContext context) {
    final crew = CrewListRepo.instance.getAll(includeInactive: true);

    // Only engineering crew names (and existing IDs)
    final nameById = {
      for (final c in crew.where((c) => c.department == Department.engineering))
        c.id: c.fullName
    };

    // Filter out any IDs that no longer exist / not engineering anymore
    _orderedCrewIds = _orderedCrewIds.where(nameById.containsKey).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text("Engineering • Custom rota order"),
        actions: [
          TextButton(
            onPressed: () {
              PlannerRepo.instance.setOffEngineeringPoolForPeriod(
                periodId: widget.periodId,
                orderedCrewIds: _orderedCrewIds,
              );
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text("Engineering rota order saved.")),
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
                child: Text("No eligible engineering crew found for this period."),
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
                  key: ValueKey("eng_crew_$id"),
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