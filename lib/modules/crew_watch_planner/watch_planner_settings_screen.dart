import 'package:flutter/material.dart';

import '../../core/current_user.dart';
import 'planner_repo.dart';

class WatchPlannerSettingsScreen extends StatelessWidget {
  const WatchPlannerSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = CurrentUser.instance;

    if (!user.isCaptain) {
      return Scaffold(
        appBar: AppBar(title: const Text("Watch Planner Settings")),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Text("Only the Captain can change Watch Planner settings."),
          ),
        ),
      );
    }

    return AnimatedBuilder(
      animation: PlannerRepo.instance,
      builder: (_, __) {
        final enabled =
            PlannerRepo.instance.captainOffCharterSeparateEngineering;

        final includeCaptain =
            PlannerRepo.instance.captainOffCharterIncludeCaptain;

        return Scaffold(
          appBar: AppBar(title: const Text("Watch Planner Settings")),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: SwitchListTile(
                  title: const Text("Include Captain in watch rota"),
                  subtitle: const Text(
                    "When enabled, the Captain is included in the off-charter watch rotation.\n"
                    "This setting is controlled by the Captain only.",
                  ),
                  value: includeCaptain,
                  onChanged: (v) {
                    PlannerRepo.instance.setCaptainOffCharterIncludeCaptain(
                      v,
                      applyToExistingPeriods: true,
                    );

                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          v
                              ? "Captain included in rota."
                              : "Captain removed from rota.",
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: SwitchListTile(
                  title: const Text("Separate Engineering watch rota"),
                  subtitle: const Text(
                    "When enabled, Engineering crew get their own off-charter watch rota.\n"
                    "This setting is controlled by the Captain only.",
                  ),
                  value: enabled,
                  onChanged: (v) {
                    PlannerRepo.instance
                        .setCaptainOffCharterSeparateEngineering(
                          v,
                          applyToExistingPeriods: true,
                        );

                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          v
                              ? "Engineering rota enabled."
                              : "Engineering rota disabled.",
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
