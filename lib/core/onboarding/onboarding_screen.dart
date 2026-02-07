import 'package:flutter/material.dart';
import '../current_user.dart';
import 'onboarding_steps_registry.dart';
import '../../screens/settings_screen.dart';

class OnboardingScreen extends StatelessWidget {
  final bool force; // if true, user can't skip

  const OnboardingScreen({super.key, this.force = false});

  @override
  Widget build(BuildContext context) {
    final user = CurrentUser.instance;
    final steps = OnboardingStepsRegistry.stepsFor(user);

    return Scaffold(
      appBar: AppBar(
        title: const Text("Setup"),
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
            "Complete setup for the modules you use as ${user.role}.",
            style: TextStyle(color: Colors.grey.shade700),
          ),
          const SizedBox(height: 16),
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

                  // If they completed a step, refresh screen by popping+reopening
                  if (done == true && context.mounted) {
                    Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(
                        builder: (_) => OnboardingScreen(force: force),
                      ),
                    );
                  }
                },
              ),
            ),
          const SizedBox(height: 18),
          const Divider(),
          const SizedBox(height: 12),

          Card(
            child: ListTile(
              leading: const Icon(Icons.settings),
              title: const Text("Module Settings"),
              subtitle: const Text(
                "Hours of Rest, Templates, and other module options.",
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const SettingsScreen()),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
