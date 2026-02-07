import 'package:flutter/material.dart';
import 'crew_list_models.dart';

enum CrewListPrintMode { signedOnOnly, activeOnly, department }

class CrewListPrintSelection {
  final CrewListPrintMode mode;
  final Department? department;

  const CrewListPrintSelection.signedOnOnly()
    : mode = CrewListPrintMode.signedOnOnly,
      department = null;

  const CrewListPrintSelection.activeOnly()
    : mode = CrewListPrintMode.activeOnly,
      department = null;

  const CrewListPrintSelection.department(this.department)
    : mode = CrewListPrintMode.department;
}

class CrewListPrintSheet extends StatefulWidget {
  const CrewListPrintSheet({super.key});

  @override
  State<CrewListPrintSheet> createState() => _CrewListPrintSheetState();
}

class _CrewListPrintSheetState extends State<CrewListPrintSheet> {
  CrewListPrintMode _mode = CrewListPrintMode.signedOnOnly;
  Department _department = Department.deck; // default

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              "Print / Export Crew List",
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
            ),
            const SizedBox(height: 12),

            RadioListTile<CrewListPrintMode>(
              value: CrewListPrintMode.signedOnOnly,
              groupValue: _mode,
              title: const Text("Signed on only"),
              subtitle: const Text("Only crew currently signed on"),
              onChanged: (v) => setState(() => _mode = v!),
            ),
            RadioListTile<CrewListPrintMode>(
              value: CrewListPrintMode.activeOnly,
              groupValue: _mode,
              title: const Text("All active crew"),
              subtitle: const Text(
                "All active crew (signed on + not signed on)",
              ),
              onChanged: (v) => setState(() => _mode = v!),
            ),
            RadioListTile<CrewListPrintMode>(
              value: CrewListPrintMode.department,
              groupValue: _mode,
              title: const Text("Department"),
              subtitle: const Text("Print one department only"),
              onChanged: (v) => setState(() => _mode = v!),
            ),

            if (_mode == CrewListPrintMode.department) ...[
              const SizedBox(height: 8),
              DropdownButtonFormField<Department>(
                value: _department,
                decoration: const InputDecoration(
                  labelText: "Department",
                  border: OutlineInputBorder(),
                ),
                items: Department.values
                    .map(
                      (d) => DropdownMenuItem(value: d, child: Text(d.label)),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v == null) return;
                  setState(() => _department = v);
                },
              ),
            ],

            const SizedBox(height: 14),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                icon: const Icon(Icons.picture_as_pdf),
                label: const Text("Continue"),
                onPressed: () {
                  late final CrewListPrintSelection selection;

                  switch (_mode) {
                    case CrewListPrintMode.signedOnOnly:
                      selection = const CrewListPrintSelection.signedOnOnly();
                      break;
                    case CrewListPrintMode.activeOnly:
                      selection = const CrewListPrintSelection.activeOnly();
                      break;
                    case CrewListPrintMode.department:
                      selection = CrewListPrintSelection.department(
                        _department,
                      );
                      break;
                  }

                  Navigator.of(context).pop(selection);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
