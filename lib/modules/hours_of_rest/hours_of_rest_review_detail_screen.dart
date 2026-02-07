import 'package:flutter/material.dart';

import '../../core/current_user.dart';
import 'hours_of_rest_models.dart';
import 'hours_of_rest_repo.dart';
import 'hours_of_rest_settings_repo.dart';
import 'hours_of_rest_template_repo.dart';

class HoursOfRestReviewDetailScreen extends StatefulWidget {
  final String submissionId;
  final bool readOnly;

  const HoursOfRestReviewDetailScreen({
    super.key,
    required this.submissionId,
    this.readOnly = false,
  });

  @override
  State<HoursOfRestReviewDetailScreen> createState() =>
      _HoursOfRestReviewDetailScreenState();
}

class _HoursOfRestReviewDetailScreenState
    extends State<HoursOfRestReviewDetailScreen> {
  static const int minRestHours = 10;

  @override
  Widget build(BuildContext context) {
    final submission = _findSubmission(widget.submissionId);

    if (submission == null) {
      return Scaffold(
        appBar: AppBar(title: const Text("Hours of Rest – Review")),
        body: const Center(
          child: Text("Submission not found.", textAlign: TextAlign.center),
        ),
      );
    }

    final daysInMonth = DateUtils.getDaysInMonth(
      submission.month.year,
      submission.month.month,
    );

    final flaggedDays = _countFlaggedDays(submission);

    // ---- Approval permissions ----
    final user = CurrentUser.instance;
    final allowFo = HoursOfRestSettingsRepo.instance.allowFirstOfficerApproval;
    final canApprove = user.isCaptain || (allowFo && user.isFirstOfficer);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          "${submission.userName} • ${_monthName(submission.month.month)} ${submission.month.year}",
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              leading: Icon(
                flaggedDays > 0 ? Icons.warning_amber : Icons.check_circle,
                color: flaggedDays > 0 ? Colors.red : Colors.green,
              ),
              title: Text(
                flaggedDays > 0
                    ? "$flaggedDays day(s) below minimum rest"
                    : "All days meet minimum rest",
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: const Text(
                "Minimum threshold currently set to 10 hours/day.",
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            "Daily overview",
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
          ),
          const SizedBox(height: 8),

          for (int day = 1; day <= daysInMonth; day++)
            _DayTile(
              day: day,
              restHours: submission.restHoursForDay(day),
              minRest: minRestHours,
              reason: submission.deviationReasons[day],
            ),

          if (!widget.readOnly) ...[
            const SizedBox(height: 20),
            const Divider(),
            const SizedBox(height: 12),
            const Text(
              "Actions",
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
            const SizedBox(height: 8),

            if (!canApprove)
              const Text(
                "You don’t have permission to approve. (Captain-only by default; can be enabled for First Officer in settings.)",
                style: TextStyle(fontSize: 12, color: Colors.red),
              ),

            // Template warning (so you don’t approve and wonder why no PDF)
            if ((HoursOfRestTemplateRepo.instance.templatePngPath ?? "")
                .isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text(
                  "No HoR template uploaded yet. Approval will archive the record but won’t create a PDF until a template is set.",
                  style: TextStyle(fontSize: 12, color: Colors.red),
                ),
              ),

            const SizedBox(height: 12),

            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: canApprove
                        ? () async {
                            final comment = await _askCaptainComment(
                              context,
                              title: "Approve (optional comment)",
                            );
                            if (!mounted) return;

                            final approver = CurrentUser.instance;

                            await HoursOfRestRepo.instance.approve(
                              submission: submission,
                              captainComment: comment,
                              captainNameStamp: approver.displayName,
                            );

                            if (!mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text("Approved.")),
                            );
                            Navigator.pop(context);
                          }
                        : null,
                    icon: const Icon(Icons.check),
                    label: const Text("Approve"),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red,
                    ),
                    onPressed: () async {
                      final comment = await _askCaptainComment(
                        context,
                        title: "Return to crew (required comment)",
                      );

                      if (comment == null || comment.trim().isEmpty) return;
                      if (!mounted) return;

                      final approver = CurrentUser.instance;

                      HoursOfRestRepo.instance.returnToCrew(
                        submission: submission,
                        captainComment: comment.trim(),
                        captainNameStamp: approver.displayName,
                      );

                      if (!mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text("Returned to crew.")),
                      );
                      Navigator.pop(context);
                    },
                    icon: const Icon(Icons.undo),
                    label: const Text("Return"),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  HoursOfRestSubmission? _findSubmission(String id) {
    final all = <HoursOfRestSubmission>[
      ...HoursOfRestRepo.instance.submittedForCaptainReview(),
      ...HoursOfRestRepo.instance.returnedForCaptainView(),
    ];

    for (final s in all) {
      if (s.id == id) return s;
    }
    return null;
  }

  int _countFlaggedDays(HoursOfRestSubmission s) {
    int count = 0;
    final days = DateUtils.getDaysInMonth(s.month.year, s.month.month);
    for (int d = 1; d <= days; d++) {
      if (s.restHoursForDay(d) < minRestHours) count++;
    }
    return count;
  }

  Future<String?> _askCaptainComment(
    BuildContext context, {
    required String title,
  }) async {
    final ctrl = TextEditingController();

    return showDialog<String?>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: ctrl,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: "Comment",
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, null),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, ctrl.text),
            child: const Text("OK"),
          ),
        ],
      ),
    );
  }

  String _monthName(int month) {
    const names = [
      "January",
      "February",
      "March",
      "April",
      "May",
      "June",
      "July",
      "August",
      "September",
      "October",
      "November",
      "December",
    ];
    return names[month - 1];
  }
}

class _DayTile extends StatelessWidget {
  final int day;
  final num restHours;
  final int minRest;
  final String? reason;

  const _DayTile({
    required this.day,
    required this.restHours,
    required this.minRest,
    required this.reason,
  });

  @override
  Widget build(BuildContext context) {
    final below = restHours < minRest;

    final restText = (restHours is int || restHours % 1 == 0)
        ? restHours.toInt().toString()
        : restHours.toStringAsFixed(1);

    return Card(
      child: ListTile(
        leading: Icon(
          below ? Icons.warning_amber : Icons.check_circle,
          color: below ? Colors.red : Colors.green,
        ),
        title: Text(
          "Day $day • $restText h rest",
          style: TextStyle(
            fontWeight: below ? FontWeight.w800 : FontWeight.w600,
            color: below ? Colors.red : null,
          ),
        ),
        subtitle: below && (reason ?? "").trim().isNotEmpty
            ? Text(
                "Reason: ${reason!.trim()}",
                style: const TextStyle(color: Colors.red),
              )
            : null,
      ),
    );
  }
}
