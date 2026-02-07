import 'package:flutter/material.dart';

import '../current_user.dart';
import 'onboarding_steps_registry.dart';

import '../../screens/settings_screen.dart';

class OnboardingSettingsHubScreen extends StatelessWidget {
  final bool force; // keep for future use; not used for startup right now
  const OnboardingSettingsHubScreen({super.key, this.force = false});

  @override
  Widget build(BuildContext context) {
    final user = CurrentUser.instance;
    final steps = OnboardingStepsRegistry.stepsFor(user);

    return Scaffold(
      appBar: AppBar(
        title: const Text("Settings"),
        automaticallyImplyLeading: !force,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            "Welcome, ${user.displayName}",
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          Text(
            "Manage setup and app options for ${user.role}.",
            style: TextStyle(color: Colors.grey.shade700),
          ),
          const SizedBox(height: 16),

          // -----------------------------
          // Setup / Onboarding steps list
          // -----------------------------
          for (final step in steps)
            Card(
              child: ListTile(
                leading: Icon(step.icon),
                title: Text(step.title),
                subtitle: Text(step.description),
                trailing: const Icon(Icons.chevron_right),
                onTap: () async {
                  final done = await Navigator.push<bool>(
                    context,
                    MaterialPageRoute(builder: (ctx) => step.builder(ctx)),
                  );

                  // refresh by rebuilding this screen
                  if (done == true && context.mounted) {
                    Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            OnboardingSettingsHubScreen(force: force),
                      ),
                    );
                  }
                },
              ),
            ),

          const SizedBox(height: 18),
          const Divider(),
          const SizedBox(height: 12),

          // -----------------------------
          // Existing settings tiles
          // -----------------------------
          const _SettingsSectionHeader(title: "Module & Document Settings"),
          const SizedBox(height: 10),

          // Reuse your existing SettingsScreen content inside this page
          // (This keeps all your current functions, without duplicating code)
          const _EmbeddedLegacySettings(),
        ],
      ),
    );
  }
}

class _SettingsSectionHeader extends StatelessWidget {
  final String title;
  const _SettingsSectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
    );
  }
}

/// This embeds the current SettingsScreen tiles inside the hub without
/// showing a second AppBar / Scaffold.
class _EmbeddedLegacySettings extends StatelessWidget {
  const _EmbeddedLegacySettings();

  @override
  Widget build(BuildContext context) {
    return const LegacySettingsBody();
  }
}
