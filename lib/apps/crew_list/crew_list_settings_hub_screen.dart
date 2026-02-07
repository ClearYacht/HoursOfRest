import 'package:flutter/material.dart';

import '../../core/current_user.dart';
import '../../core/app_theme.dart';
import '../../core/boat_artwork/boat_artwork_screen.dart';
import '../../screens/assets/boat_particulars_screen.dart';
import '../../screens/assets/signature_settings_screen.dart';

class CrewListSettingsHubScreen extends StatelessWidget {
  const CrewListSettingsHubScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = CurrentUser.instance;

    return Scaffold(
      appBar: AppBar(title: const Text("Crew List Settings")),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            "Demo user: ${user.displayName} (${user.role})",
            style: TextStyle(
              fontWeight: FontWeight.w800,
              color: AppTheme.navy.withOpacity(0.85),
            ),
          ),
          const SizedBox(height: 16),

          _tile(
            context,
            title: "Boat particulars",
            subtitle: "Vessel name, IMO, flag state",
            icon: Icons.directions_boat,
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const BoatParticularsScreen(),
                ),
              );
            },
          ),

          const SizedBox(height: 12),

          _tile(
            context,
            title: "Boat artwork",
            subtitle: "Upload logo and vessel artwork",
            icon: Icons.image,
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const BoatArtworkScreen()),
              );
            },
          ),

          const SizedBox(height: 12),

          _tile(
            context,
            title: "Signature",
            subtitle: "Draw or upload signature for PDFs",
            icon: Icons.draw,
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const SignatureSettingsScreen(),
                ),
              );
            },
          ),

          const SizedBox(height: 24),

          Text(
            "More settings will appear here later.",
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: AppTheme.navy.withOpacity(0.55),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tile(
    BuildContext context, {
    required String title,
    required String subtitle,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppTheme.surface2,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppTheme.divider),
        ),
        child: Row(
          children: [
            Icon(icon, color: AppTheme.navy),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      color: AppTheme.navy,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppTheme.navy.withOpacity(0.65),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: AppTheme.navy.withOpacity(0.45)),
          ],
        ),
      ),
    );
  }
}
