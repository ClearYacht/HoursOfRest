// lib/modules/schengen_days/schengen_screen.dart
import 'package:flutter/material.dart';

import 'schengen_repo.dart';
import 'schengen_barcode_strip.dart';
import 'schengen_calendar.dart';

class SchengenDaysScreen extends StatelessWidget {
  const SchengenDaysScreen({super.key});

  static const _ruleText =
      "You can stay in the Schengen Area for up to 90 days in any rolling 180-day period. "
      "Each calendar day you are present counts as 1 day. The counter below shows your total days in the last 180 days.";

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: SchengenRepo.instance,
      builder: (_, __) {
        final repo = SchengenRepo.instance;

        final used = repo.usedDaysInRollingWindow();
        final remaining = repo.remainingDays();
        final barcode = repo.barcodeDays();

        return Scaffold(
          appBar: AppBar(title: const Text("Schengen days")),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Text(_ruleText, style: TextStyle(fontSize: 14)),
              const SizedBox(height: 12),

              SchengenCalendar(repo: repo),

              const SizedBox(height: 12),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.timelapse),
                  title: const Text("Remaining allowance"),
                  subtitle: Text("$remaining day(s) remaining"),
                  trailing: Text(
                    "$used / ${SchengenRepo.allowanceDays}",
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ),

              const SizedBox(height: 8),
              const Text(
                "Last 180 days (in/out):",
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              SchengenBarcodeStrip(days: barcode),

              const SizedBox(height: 16),
              const Text(
                "Saved periods",
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),

              if (repo.periods.isEmpty)
                const Text("No days recorded yet.")
              else
                ...List.generate(repo.periods.length, (i) {
                  final p = repo.periods[i].normalized();
                  return Card(
                    child: ListTile(
                      title: Text("${_fmt(p.start)} → ${_fmt(p.end)}"),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => repo.removePeriodAt(i),
                      ),
                    ),
                  );
                }),

              const SizedBox(height: 24),
              OutlinedButton.icon(
                onPressed: repo.clearAll,
                icon: const Icon(Icons.delete_forever_outlined),
                label: const Text("Clear all"),
              ),
            ],
          ),
        );
      },
    );
  }

  static String _fmt(DateTime d) =>
      "${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}";
}

class _ManualCalendarPlaceholder extends StatefulWidget {
  final void Function(DateTime start, DateTime end) onPickRange;
  const _ManualCalendarPlaceholder({required this.onPickRange});

  @override
  State<_ManualCalendarPlaceholder> createState() =>
      _ManualCalendarPlaceholderState();
}

class _ManualCalendarPlaceholderState
    extends State<_ManualCalendarPlaceholder> {
  DateTime? start;
  DateTime? end;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "Calendar (temporary)",
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            const Text(
              "This is only to get the module running immediately.\n"
              "Next step we replace this with your Hours-of-Rest calendar grid.",
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: context,
                        firstDate: DateTime(2010),
                        lastDate: DateTime(2100),
                        initialDate: DateTime.now(),
                      );
                      if (picked == null) return;
                      setState(
                        () => start = DateTime(
                          picked.year,
                          picked.month,
                          picked.day,
                        ),
                      );
                    },
                    child: Text(
                      start == null
                          ? "Pick start"
                          : "Start: ${SchengenDaysScreen._fmt(start!)}",
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: context,
                        firstDate: DateTime(2010),
                        lastDate: DateTime(2100),
                        initialDate: DateTime.now(),
                      );
                      if (picked == null) return;
                      setState(
                        () => end = DateTime(
                          picked.year,
                          picked.month,
                          picked.day,
                        ),
                      );
                    },
                    child: Text(
                      end == null
                          ? "Pick end"
                          : "End: ${SchengenDaysScreen._fmt(end!)}",
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            FilledButton(
              onPressed: (start != null && end != null)
                  ? () => widget.onPickRange(start!, end!)
                  : null,
              child: const Text("Add period"),
            ),
          ],
        ),
      ),
    );
  }
}
