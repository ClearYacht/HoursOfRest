import 'package:flutter/material.dart';
import '../current_user.dart';
import 'onboarding_steps.dart';

// Import module onboarding screens here (we will add Crew Sign In/Out one next)
import '../../modules/crew_sign_in_out/onboarding/crew_signinout_onboarding_screen.dart';
import '../../modules/hours_of_rest/hours_of_rest_approval_settings_screen.dart';
import '../../modules/hours_of_rest/hours_of_rest_settings_screen.dart';

class OnboardingStepsRegistry {
  static List<OnboardingStep> stepsFor(CurrentUser user) {
    final isCaptain = user.isCaptain;
    final isFirstOfficer = user.isFirstOfficer;
    final isHod = user.isHod;
    final isCrew = user.isCrew;

    final steps = <OnboardingStep>[];

    // Crew Sign In/Out onboarding:
    // - Crew: nothing (they can’t configure yacht network)
    // - HOD/FO/Captain: yes (they may be responsible onboard)
    if (isCaptain || isFirstOfficer || isHod) {
      steps.add(
        const OnboardingStep(
          key: "crew_signinout_network",
          title: "Crew Sign In/Out – Yacht network",
          description: "Set yacht network detection (archive drive host/port).",
          icon: Icons.wifi,
          builder: _buildCrewSigninOutOnboarding,
        ),
      );
    }

    // Hours of Rest onboarding:
    // - Captain: yes (default approver)
    // - First Officer: optional approval toggle is configured here
    // - HOD/Crew: no (they don’t configure approval policy)
    if (isCaptain || isFirstOfficer) {
      steps.add(
        const OnboardingStep(
          key: "hours_of_rest_approval",
          title: "Hours of Rest – Approval settings",
          description: "Choose who can approve (Captain only by default).",
          icon: Icons.fact_check,
          builder: _buildHoursOfRestApprovalSettings,
        ),
      );
    }

    if (isCaptain || isFirstOfficer || isHod) {
      steps.add(
        const OnboardingStep(
          key: "hours_of_rest_settings",
          title: "Hours of Rest – Settings",
          description:
              "Configure approval rules and document templates for Hours of Rest.",
          icon: Icons.access_time,
          builder: _buildHoursOfRestSettings,
        ),
      );
    }

    // Example placeholders you’ll fill later:
    if (isCrew) {
      // steps.add(...)
    }

    if (isCaptain || isFirstOfficer || isHod) {
      // steps.add(...)
    }

    return steps;
  }

  static Widget _buildCrewSigninOutOnboarding(BuildContext context) =>
      const CrewSigninOutOnboardingScreen();

  static Widget _buildHoursOfRestApprovalSettings(BuildContext context) =>
      const HoursOfRestApprovalSettingsScreen();

  static Widget _buildHoursOfRestSettings(BuildContext context) =>
      const HoursOfRestSettingsScreen();
}
