// lib/modules/crew_watch_planner/watch_planner_models.dart
//
// Compatibility wrapper.
// Canonical planning models live in planner_models.dart.
// Keep this file so older imports don't break during refactor.

export 'planner_models.dart';

// If any older files still reference these symbols from the legacy watch planner,
// they should be migrated to PlannerRepo/PlannerPeriod/PlannerShift.
// For now, we keep the file as a pure export to avoid duplicate definitions.
