import 'package:flutter/material.dart';

import '../../core/current_user.dart';
import '../crew_list/crew_list_models.dart';
import 'hours_of_rest_entry_screen.dart';
import 'hours_of_rest_review_list.dart';
import 'hours_of_rest_template_screen.dart';
import 'hours_of_rest_archive_scope_screen.dart';
import 'hours_of_rest_approval_settings_screen.dart';

class HoursOfRestHomeScreen extends StatelessWidget {
  const HoursOfRestHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = CurrentUser.instance;

    return Scaffold(
      appBar: AppBar(title: const Text("Hours of Rest")),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              leading: const Icon(Icons.edit_calendar),
              title: const Text("My hours of rest"),
              subtitle: const Text("Fill in your month and submit to Captain."),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const HoursOfRestEntryScreen(),
                  ),
                );
              },
            ),
          ),

          // Crew archive (own only)
          Card(
            child: ListTile(
              leading: const Icon(Icons.inventory_2_outlined),
              title: const Text("My archive"),
              subtitle: const Text("View your approved/rejected months."),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => HoursOfRestArchiveScopeScreen(
                      mode: HoursOfRestArchiveMode.mine,
                    ),
                  ),
                );
              },
            ),
          ),

          const SizedBox(height: 12),

          // Captain/FO: reviews + archive all
          if (user.isCaptain || user.isFirstOfficer) ...[
            Card(
              child: ListTile(
                leading: const Icon(Icons.fact_check),
                title: const Text("Reviews"),
                subtitle: const Text("Approve or return crew submissions."),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const HoursOfRestReviewListScreen(),
                    ),
                  );
                },
              ),
            ),
            Card(
              child: ListTile(
                leading: const Icon(Icons.folder_shared),
                title: const Text("All crew archive"),
                subtitle: const Text("View all crew approved PDFs."),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => HoursOfRestArchiveScopeScreen(
                        mode: HoursOfRestArchiveMode.allCrew,
                      ),
                    ),
                  );
                },
              ),
            ),
          ],

          // HOD: department archive (plus own)
          if (user.isHod && user.department != null) ...[
            Card(
              child: ListTile(
                leading: const Icon(Icons.folder_copy_outlined),
                title: const Text("Department archive"),
                subtitle: Text("View ${user.department!.label} crew archive."),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => HoursOfRestArchiveScopeScreen(
                        mode: HoursOfRestArchiveMode.department,
                        department: user.department,
                      ),
                    ),
                  );
                },
              ),
            ),
          ],

          const SizedBox(height: 12),

          // Template (Captain/FO/Management/Admin)
          if (user.isCaptain ||
              user.isFirstOfficer ||
              user.isManagement ||
              user.isAdmin)
            Card(
              child: ListTile(
                leading: const Icon(Icons.description),
                title: const Text("Template"),
                subtitle: const Text("Upload vessel HoR form template (PNG)."),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const HoursOfRestTemplateScreen(),
                    ),
                  );
                },
              ),
            ),
          if (user.isCaptain || user.isAdmin)
            Card(
              child: ListTile(
                leading: const Icon(Icons.tune),
                title: const Text("Approval settings"),
                subtitle: const Text(
                  "Captain-only by default; optionally allow FO approval.",
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const HoursOfRestApprovalSettingsScreen(),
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
