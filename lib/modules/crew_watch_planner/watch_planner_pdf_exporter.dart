import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:pdf/widgets.dart' as pw;

import 'planner_repo.dart';
import 'planner_models.dart';

class WatchPlannerPdfExporter {
  static Future<void> printPeriod({
    required BuildContext context,
    required String periodId,
  }) async {
    final repo = PlannerRepo.instance;

    final PlannerPeriod period = repo.periods.firstWhere(
      (p) => p.id == periodId,
    );

    final bool approved = (period.mode == PlannerMode.offCharterWeekly)
        ? repo.isOffCharterApproved(periodId)
        : (period.status == PlannerStatus.approved);

    if (!approved) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("This plan must be approved before printing."),
        ),
      );
      return;
    }

    final doc = pw.Document();
    doc.addPage(
      pw.Page(
        build: (_) => pw.Center(
          child: pw.Text(
            "Watch Planner PDF • ${period.mode.label} • ${periodId}",
          ),
        ),
      ),
    );

    await Printing.layoutPdf(
      name: "watch_planner_$periodId.pdf",
      onLayout: (_) async => doc.save(),
    );
  }
}
