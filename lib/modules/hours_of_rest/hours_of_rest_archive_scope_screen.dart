import 'dart:io';

import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import '../../core/current_user.dart';
import '../crew_list/crew_list_models.dart';
import 'hours_of_rest_models.dart';
import 'hours_of_rest_repo.dart';

enum HoursOfRestArchiveMode { mine, allCrew, department }

class HoursOfRestArchiveScopeScreen extends StatelessWidget {
  final HoursOfRestArchiveMode mode;
  final Department? department;

  const HoursOfRestArchiveScopeScreen({
    super.key,
    required this.mode,
    this.department,
  });

  String _monthLabel(DateTime m) =>
      "${m.month.toString().padLeft(2, '0')}/${m.year}";

  @override
  Widget build(BuildContext context) {
    final user = CurrentUser.instance;

    return AnimatedBuilder(
      animation: HoursOfRestRepo.instance,
      builder: (_, __) {
        List<HoursOfRestSubmissionSnapshot> items;

        switch (mode) {
          case HoursOfRestArchiveMode.mine:
            items = HoursOfRestRepo.instance.archiveForUser(user.displayName);
            break;
          case HoursOfRestArchiveMode.allCrew:
            items = HoursOfRestRepo.instance.archiveAll();
            break;
          case HoursOfRestArchiveMode.department:
            items = HoursOfRestRepo.instance.archiveForDepartment(
              department: department ?? user.department!,
              includeUserName: user.displayName,
            );
            break;
        }

        return Scaffold(
          appBar: AppBar(
            title: Text(
              mode == HoursOfRestArchiveMode.mine
                  ? "My HoR Archive"
                  : mode == HoursOfRestArchiveMode.allCrew
                  ? "All Crew HoR Archive"
                  : "Department HoR Archive",
            ),
          ),
          body: items.isEmpty
              ? const Center(child: Text("No archived decisions yet."))
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    for (final a in items)
                      _ArchiveTile(
                        snapshot: a,
                        monthLabel: _monthLabel(a.month),
                      ),
                  ],
                ),
        );
      },
    );
  }
}

class _ArchiveTile extends StatelessWidget {
  final HoursOfRestSubmissionSnapshot snapshot;
  final String monthLabel;

  const _ArchiveTile({required this.snapshot, required this.monthLabel});

  @override
  Widget build(BuildContext context) {
    final approved = snapshot.decision == ArchiveDecision.approved;
    final pdfPath = snapshot.approvedPdfPath;

    return Card(
      child: ListTile(
        title: Text(
          "${snapshot.userName} • $monthLabel",
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(approved ? "Approved" : "Rejected"),
        trailing: approved && (pdfPath != null && pdfPath.isNotEmpty)
            ? ElevatedButton.icon(
                icon: const Icon(Icons.print),
                label: const Text("PDF"),
                onPressed: () async {
                  final bytes = await File(pdfPath).readAsBytes();
                  await Printing.layoutPdf(
                    name: "HoR ${snapshot.userName} $monthLabel",
                    onLayout: (_) async => bytes,
                  );
                },
              )
            : null,
      ),
    );
  }
}
