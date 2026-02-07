import 'package:flutter/material.dart';

import '../modules/hours_of_rest/hours_of_rest_review_list.dart';
import 'crew_watch_planner/captain_watch_planner_periods_screen.dart';
import '../modules/certificates/certificates_repo.dart';
import '../modules/certificates/certificates_review_queue_screen.dart';
import '../core/current_user.dart';
import '../modules/hours_of_rest/hours_of_rest_template_screen.dart';

class CaptainDashboardScreen extends StatefulWidget {
  const CaptainDashboardScreen({super.key});

  @override
  State<CaptainDashboardScreen> createState() => _CaptainDashboardScreenState();
}

class _CaptainDashboardScreenState extends State<CaptainDashboardScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Captain dashboard")),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: ListView(
          children: [
            Text(
              "Actions & planning",
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 12),

            // ---- Watch planner ----
            CaptainDashboardTile(
              title: "Watch planner",
              description: "View submitted/approved schedules by period.",
              icon: Icons.calendar_month,
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const CaptainWatchPlannerPeriodsScreen(),
                  ),
                );
              },
            ),

            const SizedBox(height: 8),

            // ---- Hours of rest ----
            CaptainDashboardTile(
              title: "Hours of rest reviews",
              description: "Review crew hours of rest submissions.",
              icon: Icons.access_time,
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const HoursOfRestReviewListScreen(),
                  ),
                );
              },
            ),
            const SizedBox(height: 8),

            CaptainDashboardTile(
              title: "HoR template",
              description:
                  "Upload the vessel hours of rest form template (PNG).",
              icon: Icons.description,
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const HoursOfRestTemplateScreen(),
                  ),
                );
              },
            ),
            const SizedBox(height: 8),

            // ---- Certificates approvals ----
            CaptainDashboardTile(
              title: "Certificates",
              description: _certificatesDescription(),
              icon: Icons.verified_outlined,
              trailing: _CertificatesBadge(
                count: CertificatesRepo.instance.countPendingForRole(
                  role: CurrentUser.instance.role,
                  userName: CurrentUser.instance.displayName,
                ),
              ),
              onTap: () async {
                await Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const CertificatesReviewQueueScreen(),
                  ),
                );

                // refresh badge count when coming back
                if (mounted) setState(() {});
              },
            ),
          ],
        ),
      ),
    );
  }
}

class CaptainDashboardTile extends StatelessWidget {
  final String title;
  final String description;
  final IconData icon;
  final VoidCallback onTap;
  final Widget? trailing;

  const CaptainDashboardTile({
    super.key,
    required this.title,
    required this.description,
    required this.icon,
    required this.onTap,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Card(
        elevation: 1,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Icon(
                icon,
                size: 32,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      description,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              trailing ?? const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}

String _certificatesDescription() {
  final pending = CertificatesRepo.instance.countPendingForRole(
    role: CurrentUser.instance.role,
    userName: CurrentUser.instance.displayName,
  );

  if (pending == 0) return "No certificates waiting for approval.";
  return "$pending certificate(s) waiting for approval.";
}

class _CertificatesBadge extends StatelessWidget {
  final int count;

  const _CertificatesBadge({required this.count});

  @override
  Widget build(BuildContext context) {
    final color = count == 0 ? Colors.green : Colors.red;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        "$count",
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w800,
          fontSize: 12,
        ),
      ),
    );
  }
}
