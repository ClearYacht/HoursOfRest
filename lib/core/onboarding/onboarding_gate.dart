import 'package:flutter/material.dart';
import '../current_user.dart';
import 'onboarding_screen.dart';
import 'onboarding_steps_registry.dart';
import 'onboarding_store.dart';

class OnboardingGate extends StatefulWidget {
  final Widget child;
  const OnboardingGate({super.key, required this.child});

  @override
  State<OnboardingGate> createState() => _OnboardingGateState();
}

class _OnboardingGateState extends State<OnboardingGate> {
  Future<bool> _needsOnboarding() async {
    final user = CurrentUser.instance;
    final steps = OnboardingStepsRegistry.stepsFor(user);

    for (final s in steps) {
      final done = await OnboardingStore.instance.isDone(
        stepKey: s.key,
        role: user.normalizedRole,
      );
      if (!done) return true;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: _needsOnboarding(),
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }

        final needs = snap.data == true;
        if (needs) {
          return const OnboardingScreen(force: true);
        }

        return widget.child;
      },
    );
  }
}