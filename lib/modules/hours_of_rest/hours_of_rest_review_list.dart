import 'package:flutter/material.dart';

import 'hours_of_rest_models.dart';
import 'hours_of_rest_repo.dart';
import 'hours_of_rest_review_detail_screen.dart';

class HoursOfRestReviewListScreen extends StatelessWidget {
  final bool readOnly;

  const HoursOfRestReviewListScreen({super.key, this.readOnly = false});

  static const int minRest = 10;

  bool _hasAnyFlag(HoursOfRestSubmission s) {
    final days = DateUtils.getDaysInMonth(s.month.year, s.month.month);
    for (int d = 1; d <= days; d++) {
      final rest = s.restHoursForDay(d);
      if (rest < minRest) return true;
    }
    return false;
  }

  String _monthName(int m) {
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
    return names[m - 1];
  }

  @override
  Widget build(BuildContext context) {
    final submitted = HoursOfRestRepo.instance.submittedForCaptainReview();
    final returned = HoursOfRestRepo.instance.returnedForCaptainView();

    return Scaffold(
      appBar: AppBar(title: const Text("Hours of Rest Reviews")),
      body: (submitted.isEmpty && returned.isEmpty)
          ? const Center(child: Text("No submissions waiting for review."))
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // ----------------
                // SUBMITTED SECTION
                // ----------------
                const Text(
                  "Submitted",
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                ),
                const SizedBox(height: 8),

                for (final s in submitted)
                  Card(
                    child: ListTile(
                      title: Text(
                        s.userName,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        "${_monthName(s.month.month)} ${s.month.year}",
                      ),
                      trailing: _hasAnyFlag(s)
                          ? const _Badge(text: "FLAG", color: Colors.red)
                          : const _Badge(text: "OK", color: Colors.green),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => HoursOfRestReviewDetailScreen(
                              submissionId: s.id,
                              readOnly: readOnly,
                            ),
                          ),
                        );
                      },
                    ),
                  ),

                const SizedBox(height: 20),

                // ----------------
                // RETURNED SECTION
                // ----------------
                const Text(
                  "Returned",
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                ),
                const SizedBox(height: 8),

                for (final s in returned)
                  Card(
                    child: ListTile(
                      title: Text(
                        s.userName,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        "${_monthName(s.month.month)} ${s.month.year}",
                      ),
                      trailing: _hasAnyFlag(s)
                          ? const _Badge(text: "FLAG", color: Colors.red)
                          : const _Badge(text: "OK", color: Colors.green),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => HoursOfRestReviewDetailScreen(
                              submissionId: s.id,
                              readOnly: readOnly,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
    );
  }
}

class _Badge extends StatelessWidget {
  final String text;
  final Color color;

  const _Badge({required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w800,
          fontSize: 12,
        ),
      ),
    );
  }
}
