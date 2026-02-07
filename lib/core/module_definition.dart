import 'package:flutter/material.dart';

typedef ModuleBuilder = Widget Function(BuildContext context);

class ModuleDefinition {
  final String key;
  final String title;
  final IconData icon;
  final ModuleBuilder builder;

  const ModuleDefinition({
    required this.key,
    required this.title,
    required this.icon,
    required this.builder,
  });
}
