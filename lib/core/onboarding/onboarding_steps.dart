import 'package:flutter/material.dart';

typedef StepBuilder = Widget Function(BuildContext context);

class OnboardingStep {
  final String key;
  final String title;
  final String description;
  final IconData icon;
  final StepBuilder builder;

  const OnboardingStep({
    required this.key,
    required this.title,
    required this.description,
    required this.icon,
    required this.builder,
  });
}
