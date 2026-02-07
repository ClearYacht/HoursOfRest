import 'package:flutter/material.dart';

import '../../modules/crew_list/crew_list_screen.dart';
import 'crew_list_settings_hub_screen.dart';

class CrewListHomeScreen extends StatelessWidget {
  const CrewListHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // The module stays exactly as-is visually/behaviorally
        const CrewListScreen(),

        // Overlay a settings button in the top-left, matching your dark AppBar.
        // This avoids modifying the module file itself.
        Positioned(
          top: MediaQuery.of(context).padding.top + 6,
          left: 8,
          child: Material(
            color: Colors.transparent,
            child: IconButton(
              tooltip: "Crew List Settings",
              icon: const Icon(Icons.settings, color: Colors.white),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const CrewListSettingsHubScreen(),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}
