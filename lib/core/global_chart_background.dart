import 'package:flutter/material.dart';

/// Wraps the entire app in the nautical chart background so every screen gets it.
class GlobalChartBackground extends StatelessWidget {
  final Widget child;

  const GlobalChartBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // Background image
        Positioned.fill(
          child: Image.asset(
            'assets/backgrounds/chart_background.png',
            fit: BoxFit.cover,
          ),
        ),

        // Gentle veil for readability across all screens
        Positioned.fill(
          child: Container(color: Colors.white.withOpacity(0.18)),
        ),

        // The actual app UI on top
        Material(type: MaterialType.transparency, child: child),
      ],
    );
  }
}
