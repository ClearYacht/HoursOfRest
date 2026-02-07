// lib/modules/schengen_days/schengen_module.dart
import 'package:flutter/material.dart';

import '../../core/module_definition.dart';
import 'schengen_screen.dart';

class SchengenDaysModule {
  static const ModuleDefinition definition = ModuleDefinition(
    key: "schengen_days",
    title: "Schengen Days",
    icon: Icons.public,
    builder: _build,
  );

  static Widget _build(BuildContext context) {
    return const SchengenDaysScreen();
  }
}
