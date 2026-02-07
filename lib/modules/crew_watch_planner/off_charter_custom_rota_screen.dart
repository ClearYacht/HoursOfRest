import 'package:flutter/material.dart';

import '../crew_list/crew_list_repo.dart';
import 'planner_repo.dart';

class OffCharterCustomRotaScreen extends StatefulWidget {
  final String periodId;
  const OffCharterCustomRotaScreen({super.key, required this.periodId});

  @override
  State<OffCharterCustomRotaScreen> createState() => _OffCharterCustomRotaScreenState();
}

class _OffCharterCustomRotaScreenState extends State<OffCharterCustomRotaScreen> {
  late List<String> _orderedCrewIds;

  @override
  void initState() {
    super.initState();

    // Prefer saved custom order; otherwise fall back to the plan’s current rolling order.
    final saved = PlannerRepo.instance.offMainPoolOrder(widget.periodId);
    final plan = PlannerRepo.instance.offCharterPlanForPeriod(widget.periodId);

    _orderedCrewIds = saved.isNotEmpty
        ? List<String>.from(saved)
        : List<String>.from(plan?.rollingOrderCrewIds ?? const []);
  }

  @override
  Widget build(BuildContext context) {
    final crew = CrewListRepo.instance.getAll(includeInactive: true);
    final nameById = {for (final c in crew) c.id: c.fullName};

    // Filter out any IDs that no longer exist
    _orderedCrewIds = _orderedCrewIds.where(nameById.containsKey).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text("Custom rota order"),
        actions: [
          TextButton(
            onPressed: () {
              PlannerRepo.instance.setOffMainPoolForPeriod(
                periodId: widget.periodId,
                orderedCrewIds: _orderedCrewIds,
              );
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text("Custom rota order saved.")),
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
                  key: ValueKey("crew_$id"),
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