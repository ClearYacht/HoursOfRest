import 'package:flutter/material.dart';
import 'module_definition.dart';

import '../modules/captain_dashboard.dart';
import '../modules/certificates/certificates_dashboard_screen.dart';
import '../modules/crew_list/crew_list_screen.dart';
import '../modules/crew_watch_planner/planner_dashboard_screen.dart';
import '../modules/crew_watch_planner/my_planned_schedule_screen.dart';
import '../modules/crew_sign_in_out/crew_sign_in_out_entry_screen.dart';
import '../modules/schengen_days/schengen_module.dart';
import '../modules/hours_of_rest/hours_of_rest_home_screen.dart';

class ModuleRegistry {
  static List<ModuleDefinition> modulesForRole(String role) {
    final normalized = role.trim();

    final isCaptain = normalized == "Captain";
    final isFirstOfficer = normalized == "First Officer";
    final isHod = normalized.contains("(HOD)") || isFirstOfficer;
    final isManagement = normalized == "Management";
    final isCrew = normalized == "Crew";

    final modules = <ModuleDefinition>[
      const ModuleDefinition(
        key: "hours_of_rest",
        title: "Hours of Rest",
        icon: Icons.access_time,
        builder: _buildHoursOfRest,
      ),
      const ModuleDefinition(
        key: "certificates",
        title: "Certificates",
        icon: Icons.badge,
        builder: _buildCertificates,
      ),

      // Schengen days (available to all roles)
      SchengenDaysModule.definition,
    ];

    // Crew sign in/out
    if (isCrew || isCaptain || isFirstOfficer || isHod) {
      modules.add(
        const ModuleDefinition(
          key: "crew_sign_in_out",
          title: "Crew sign in/out",
          icon: Icons.how_to_reg,
          builder: _buildCrewSignInOut,
        ),
      );
    }

    // Watch planner
    if (isCaptain || isFirstOfficer || isHod || isManagement) {
      modules.add(
        const ModuleDefinition(
          key: "watch_planner",
          title: "Watch planner",
          icon: Icons.calendar_month,
          builder: _buildWatchPlanner,
        ),
      );
    }

    // Crew personal schedule
    if (isCrew || isHod || isCaptain || isFirstOfficer || isManagement) {
      modules.add(
        const ModuleDefinition(
          key: "my_planned_schedule",
          title: "My planned schedule",
          icon: Icons.schedule,
          builder: _buildMyPlannedSchedule,
        ),
      );
    }

    // Crew list
    if (isCaptain || isFirstOfficer || isHod || isManagement) {
      modules.add(
        const ModuleDefinition(
          key: "crew_list",
          title: "Crew list",
          icon: Icons.groups,
          builder: _buildCrewList,
        ),
      );
    }

    // Captain-only modules
    if (isCaptain) {
      modules.insert(
        0,
        const ModuleDefinition(
          key: "captain_dashboard",
          title: "Captain Dashboard",
          icon: Icons.dashboard,
          builder: _buildCaptainDashboard,
        ),
      );
    }

    return modules;
  }

  static Widget _buildCaptainDashboard(BuildContext context) =>
      const CaptainDashboardScreen();

  static Widget _buildHoursOfRest(BuildContext context) =>
      const HoursOfRestHomeScreen();

  static Widget _buildCrewList(BuildContext context) => const CrewListScreen();

  static Widget _buildCertificates(BuildContext context) =>
      const CertificatesDashboardScreen();

  static Widget _buildWatchPlanner(BuildContext context) =>
      const PlannerDashboardScreen();

  static Widget _buildMyPlannedSchedule(BuildContext context) =>
      const MyPlannedScheduleScreen();

  static Widget _buildCrewSignInOut(BuildContext context) =>
      const CrewSignInOutEntryScreen();
}
