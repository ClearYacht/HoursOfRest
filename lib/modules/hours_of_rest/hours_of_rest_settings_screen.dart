// lib/modules/hours_of_rest/hours_of_rest_settings_screen.dart

import 'package:flutter/material.dart';

import '../../core/current_user.dart';
import 'hours_of_rest_settings_repo.dart';

class HoursOfRestSettingsScreen extends StatefulWidget {
  const HoursOfRestSettingsScreen({super.key});

  @override
  State<HoursOfRestSettingsScreen> createState() =>
      _HoursOfRestSettingsScreenState();
}

class _HoursOfRestSettingsScreenState extends State<HoursOfRestSettingsScreen> {
  late bool _allowFirstOfficerApproval;

  @override
  void initState() {
    super.initState();
    _allowFirstOfficerApproval =
        HoursOfRestSettingsRepo.instance.allowFirstOfficerApproval;
  }

  @override
  Widget build(BuildContext context) {
    final user = CurrentUser.instance;

    // Safety: only Captain / FO / HOD should ever reach this
    if (!(user.isCaptain || user.isFirstOfficer || user.isHod)) {
      return Scaffold(
        appBar: AppBar(title: const Text("Hours of Rest Settings")),
        body: const Center(child: Text("Access denied")),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text("Hours of Rest Settings")),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            "Approval",
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),

          SwitchListTile(
            title: const Text("Allow First Officer to approve"),
            subtitle: const Text(
              "When disabled, only the Captain can approve Hours of Rest submissions.",
            ),
            value: _allowFirstOfficerApproval,
            onChanged: (v) async {
              setState(() => _allowFirstOfficerApproval = v);
              await HoursOfRestSettingsRepo.instance
                  .setAllowFirstOfficerApproval(v);
            },
          ),
        ],
      ),
    );
  }
}
