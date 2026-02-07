import 'package:flutter/material.dart';
import '../core/onboarding/onboarding_gate.dart';
import 'dashboard_screen.dart';

class HomeShell extends StatelessWidget {
  const HomeShell({super.key});

  @override
  Widget build(BuildContext context) {
    return const OnboardingGate(child: DashboardScreen());
  }
}
