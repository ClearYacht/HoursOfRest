import 'package:flutter/material.dart';

import '../core/current_user.dart';

// Module settings screens (only HoR + Templates wired now)
import '../modules/hours_of_rest/hours_of_rest_settings_screen.dart';
import 'templates/document_templates_screen.dart';
import 'assets/signature_settings_screen.dart';
import 'assets/boat_particulars_screen.dart';

// Existing module onboarding/settings screens you already have
import '../modules/crew_sign_in_out/onboarding/crew_signinout_onboarding_screen.dart';

import '../core/certificates_settings_store.dart';
import '../modules/certificates/captain_certificates_settings_screen.dart';

import '../modules/crew_watch_planner/watch_planner_settings_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Settings")),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: const [LegacySettingsBody()],
      ),
    );
  }
}

/// Reusable body so we can embed this inside the onboarding settings hub.
class LegacySettingsBody extends StatelessWidget {
  const LegacySettingsBody();

  @override
  Widget build(BuildContext context) {
    final user = CurrentUser.instance;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          "Logged in as ${user.role} • ${user.displayName}",
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 12),

        // -----------------------------
        // Module settings tiles
        // -----------------------------
        _SettingsTile(
          icon: Icons.access_time,
          title: "Hours of Rest",
          subtitle: "Approval rules and hours of rest settings.",
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const HoursOfRestSettingsScreen(),
              ),
            );
          },
        ),

        _SettingsTile(
          icon: Icons.how_to_reg,
          title: "Crew Sign In/Out",
          subtitle: "Yacht network detection settings.",
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const CrewSigninOutOnboardingScreen(),
              ),
            );
          },
        ),

        _SettingsTile(
          icon: Icons.badge,
          title: "Certificates",
          subtitle: user.isCaptain
              ? "Approval authority settings."
              : "No settings available for your role.",
          onTap: () async {
            if (!user.isCaptain) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    "Only the Captain can change certificate approval settings.",
                  ),
                ),
              );
              return;
            }

            await CertificatesSettingsStore.instance.loadOnce();

            if (!context.mounted) return;

            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const CaptainCertificatesSettingsScreen(),
              ),
            );
          },
        ),

        _SettingsTile(
          icon: Icons.calendar_month,
          title: "Watch Planner",
          subtitle: user.isCaptain
              ? "Captain-only watch planner settings."
              : "No settings available for your role.",
          onTap: () {
            if (!user.isCaptain) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    "Only the Captain can change Watch Planner settings.",
                  ),
                ),
              );
              return;
            }

            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const WatchPlannerSettingsScreen(),
              ),
            );
          },
        ),

        _SettingsTile(
          icon: Icons.public,
          title: "Schengen Days",
          subtitle: "Coming soon.",
          onTap: () {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text("Schengen settings coming soon.")),
            );
          },
        ),

        const SizedBox(height: 18),
        const Divider(),
        const SizedBox(height: 12),

        // -----------------------------
        // Document templates tile
        // -----------------------------
        // -----------------------------
        // Assets / Boat / Signatures
        // -----------------------------
        _SettingsTile(
          icon: Icons.draw,
          title: "Signature",
          subtitle: "Upload your signature (saved only on this device).",
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const SignatureSettingsScreen(),
              ),
            );
          },
        ),

        _SettingsTile(
          icon: Icons.directions_boat,
          title: "Boat Particulars",
          subtitle: "Boat name, IMO, port of registry, flag state.",
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const BoatParticularsScreen()),
            );
          },
        ),

        _SettingsTile(
          icon: Icons.inventory_2,
          title: "Assets",
          subtitle: "Templates and boat artwork used on PDFs.",
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const DocumentTemplatesScreen(),
              ),
            );
          },
        ),
      ],
    );
  }
}

class _SettingsTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _SettingsTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: Icon(icon),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}
