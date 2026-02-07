import 'package:flutter/material.dart';

import '../../core/current_user.dart';
import 'hours_of_rest_settings_repo.dart';

class HoursOfRestApprovalSettingsScreen extends StatefulWidget {
  const HoursOfRestApprovalSettingsScreen({super.key});

  @override
  State<HoursOfRestApprovalSettingsScreen> createState() =>
      _HoursOfRestApprovalSettingsScreenState();
}

class _HoursOfRestApprovalSettingsScreenState
    extends State<HoursOfRestApprovalSettingsScreen> {
  @override
  void initState() {
    super.initState();
    HoursOfRestSettingsRepo.instance.load();
  }

  @override
  Widget build(BuildContext context) {
    final user = CurrentUser.instance;

    return AnimatedBuilder(
      animation: HoursOfRestSettingsRepo.instance,
      builder: (_, __) {
        final repo = HoursOfRestSettingsRepo.instance;

        return Scaffold(
          appBar: AppBar(
            title: const Text("Hours of Rest – Approval settings"),
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Text(
                "Approval policy",
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
              ),
              const SizedBox(height: 8),
              Text(
                "By default, only the Captain can approve submitted Hours of Rest forms. "
                "You can optionally allow the First Officer to approve as well.",
                style: TextStyle(color: Colors.grey.shade700),
              ),
              const SizedBox(height: 16),

              Card(
                child: SwitchListTile(
                  title: const Text("Allow First Officer to approve"),
                  subtitle: Text(
                    repo.allowFirstOfficerApproval
                        ? "First Officer approvals are enabled."
                        : "Captain-only approvals (default).",
                  ),
                  value: repo.allowFirstOfficerApproval,
                  onChanged: (user.isCaptain || user.isFirstOfficer)
                      ? (v) async {
                          await repo.setAllowFirstOfficerApproval(v);
                        }
                      : null,
                ),
              ),

              const SizedBox(height: 16),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.info_outline),
                  title: const Text("Who can approve right now?"),
                  subtitle: Text(
                    user.isCaptain
                        ? "You are Captain: you can approve."
                        : user.isFirstOfficer
                        ? (repo.allowFirstOfficerApproval
                              ? "You are First Officer: you can approve (enabled)."
                              : "You are First Officer: approval is disabled by settings.")
                        : "You cannot approve (role restriction).",
                  ),
                ),
              ),

              const SizedBox(height: 18),
              ElevatedButton.icon(
                onPressed: () {
                  Navigator.pop(context, true); // marks onboarding step done
                },
                icon: const Icon(Icons.check),
                label: const Text("Save and continue"),
              ),
            ],
          ),
        );
      },
    );
  }
}
