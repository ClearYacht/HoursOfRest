// lib/screens/dashboard_screen.dart
import 'package:flutter/material.dart';

import '../core/current_user.dart';
import '../core/module_registry.dart';
import '../core/app_theme.dart';
import '../core/hod_alert_settings.dart';
import '../core/notification_service.dart';

import '../modules/hours_of_rest/hours_of_rest_repo.dart';
import '../modules/crew_list/crew_list_screen.dart';

import '../modules/crew_watch_planner/planner_repo.dart';
import '../modules/crew_watch_planner/planner_models.dart';
import '../modules/crew_watch_planner/watch_planner_template_repo.dart';
import '../modules/crew_list/crew_list_repo.dart';

import '../modules/hours_of_rest/hours_of_rest_template_repo.dart';
import '../modules/hours_of_rest/hours_of_rest_settings_repo.dart';

import '../modules/crew_sign_in_out/crew_sign_in_out_repo.dart'; // counts only
import 'role_selection_screen.dart';
import '../core/onboarding/onboarding_settings_hub_screen.dart';

import '../core/notifications/notification_store.dart';
import '../core/notifications/notification_inbox_screen.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  static bool _templateLoaded = false;
  static bool _horSettingsLoaded = false;
  static bool _watchPlannerTemplateLoaded = false;

  // Option 3 geometry
  static const double _tileRadius = 22;
  static const double _tileGap = 10;

  @override
  Widget build(BuildContext context) {
    final user = CurrentUser.instance;

    // Keep existing loads exactly as you had them
    if (!_horSettingsLoaded) {
      _horSettingsLoaded = true;
      HoursOfRestSettingsRepo.instance.load();
    }
    if (!_templateLoaded) {
      _templateLoaded = true;
      HoursOfRestTemplateRepo.instance.load();
    }
    if (!_watchPlannerTemplateLoaded) {
      _watchPlannerTemplateLoaded = true;
      WatchPlannerTemplateRepo.instance.load();
    }

    NotificationStore.instance.load();

    final modules = ModuleRegistry.modulesForRole(user.role);
    final isHod = user.isHod;

    final now = DateTime.now();
    final currentMonth = DateTime(now.year, now.month, 1);
    final violationCount = HoursOfRestRepo.instance.countRestViolationsForMonth(
      currentMonth,
    );

    // ------------------------------------------------------------
    // "My planned schedule" badge count (approved periods only)
    // ------------------------------------------------------------
    final allCrew = CrewListRepo.instance.getAll(includeInactive: true);
    final meCrew = allCrew
        .where((c) => c.fullName.trim() == user.displayName.trim())
        .toList();
    final myId = meCrew.isNotEmpty ? meCrew.first.id : null;

    bool matchesMe(String v) {
      final vv = v.trim();
      return (myId != null && vv == myId) || vv == user.displayName.trim();
    }

    bool isCrewInOffCharterPeriod(String periodId) {
      final includeCaptain = PlannerRepo.instance.offIncludeCaptain(periodId);
      if (user.isCaptain && !includeCaptain) return false;

      final separateEng = PlannerRepo.instance.offSeparateEngineering(periodId);

      final mainMap = PlannerRepo.instance.offMainAssignments(periodId);
      final engMap = PlannerRepo.instance.offEngineeringAssignments(periodId);
      final punishMap = PlannerRepo.instance.offPunishments(periodId);

      if (mainMap.values.any(matchesMe)) return true;
      if (separateEng && engMap.values.any(matchesMe)) return true;

      for (final ids in punishMap.values) {
        if (ids.any(matchesMe)) return true;
      }
      return false;
    }

    final offCharterCount = (myId == null)
        ? 0
        : PlannerRepo.instance.periods
              .where((p) => p.mode == PlannerMode.offCharterWeekly)
              .where((p) => PlannerRepo.instance.isOffCharterApproved(p.id))
              .where((p) => isCrewInOffCharterPeriod(p.id))
              .length;

    final onCharterCount = (user.department == null)
        ? 0
        : PlannerRepo.instance.periods
              .where((p) => p.mode == PlannerMode.onCharter)
              .where((p) => p.status == PlannerStatus.approved)
              .where((p) {
                final deptPlans = PlannerRepo.instance.deptPlansFor(p.id);
                return deptPlans.any((dp) => dp.department == user.department);
              })
              .length;

    final myPlannedBadgeCount = offCharterCount + onCharterCount;

    // ------------------------------------------------------------
    // Dashboard tile ordering
    // ------------------------------------------------------------
    final byTitle = <String, dynamic>{for (final m in modules) m.title: m};

    final orderedTitles = <String>[
      "Captain Dashboard",
      "Certificates",
      "Crew list",
      "Watch planner",
      "My planned schedule",
      "Crew sign in/out",
      "Hours of Rest",
      "Schengen Days",
    ];

    return Scaffold(
      // We keep AppBar actions, but move branding into the body header (like Option 3).
      appBar: AppBar(
        title: const Text(""),
        actions: [
          IconButton(
            tooltip: "Switch profile (testing)",
            icon: const Icon(Icons.switch_account),
            onPressed: () {
              Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute(builder: (_) => const RoleSelectionScreen()),
                (route) => false,
              );
            },
          ),
        ],
      ),

      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 18),
        children: [
          // Header
          _TopBanner(userName: user.displayName, role: user.role),
          const SizedBox(height: 14),

          AnimatedBuilder(
            animation: NotificationStore.instance,
            builder: (_, __) {
              final unread = NotificationStore.instance.unreadCount;

              return ListTile(
                leading: const Icon(Icons.notifications),
                title: const Text("Notifications"),
                subtitle: const Text("Last 7 days"),
                trailing: unread == 0
                    ? const Icon(Icons.chevron_right)
                    : Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.red,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          "$unread",
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                          ),
                        ),
                      ),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const NotificationInboxScreen(),
                    ),
                  );
                },
              );
            },
          ),

          // HOD: dedicated Crew List tile only (keeps your requested order clean)
          if (isHod) ...[
            _BridgeTile(
              title: "Crew list",
              icon: Icons.groups,
              tint: _TileTint.blue,
              trailing: const SizedBox.shrink(),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const CrewListScreen()),
                );
              },
            ),
            const SizedBox(height: _tileGap),
          ],

          // Ordered dashboard tiles
          for (final title in orderedTitles) ...[
            // If HOD tile already shows Crew list, skip the module tile.
            if (!(isHod && title == "Crew list") && byTitle[title] != null)
              _BridgeTile(
                title: title,
                icon: byTitle[title].icon,
                tint: _tintForModuleTitle(title),
                trailing: _moduleTrailing(
                  title: title,
                  myPlannedBadgeCount: myPlannedBadgeCount,
                  inCount: 0,
                  outCount: 0,
                ),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (ctx) => byTitle[title].builder(ctx),
                    ),
                  );
                },
              ),

            if (!(isHod && title == "Crew list") && byTitle[title] != null)
              const SizedBox(height: _tileGap),

            // Insert HOD alerts right after "Hours of Rest"
            if (isHod && title == "Hours of Rest") ...[
              _BridgeTile(
                title: "Hours of Rest – HOD alerts",
                icon: Icons.warning_amber,
                tint: _TileTint.red,
                trailing: violationCount > 0
                    ? _PillBadge(
                        text: "$violationCount",
                        background: AppTheme.danger,
                        foreground: Colors.white,
                      )
                    : const SizedBox.shrink(),
                onTap: () async {
                  final (h, m) = await HodAlertSettings.getAlertTime();

                  await NotificationService.instance.scheduleDailyHodAlert(
                    hour: h,
                    minute: m,
                    title: "Hours of Rest – HOD alert",
                    body: violationCount == 0
                        ? "No rest violations recorded."
                        : "$violationCount rest violation(s) recorded. Open the app to review.",
                  );

                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        "Daily HOD alert scheduled for ${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}",
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: _tileGap),
            ],
          ],

          // Settings
          _BridgeTile(
            title: "Settings",
            icon: Icons.settings,
            tint: _TileTint.slate,
            trailing: const SizedBox.shrink(),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const OnboardingSettingsHubScreen(),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  static _TileTint _tintForModuleTitle(String title) {
    switch (title) {
      case "Captain Dashboard":
        return _TileTint.navy;
      case "Crew sign in/out":
        return _TileTint.green;
      case "Hours of Rest":
        return _TileTint.red;
      case "Watch planner":
        return _TileTint.blue;
      case "Certificates":
        return _TileTint.slate;
      case "Schengen Days":
        return _TileTint.blue;
      case "My planned schedule":
        return _TileTint.green;
      case "Crew list":
        return _TileTint.blue;
      default:
        return _TileTint.slate;
    }
  }

  static Widget _moduleTrailing({
    required String title,
    required int myPlannedBadgeCount,
    required int inCount,
    required int outCount,
  }) {
    // Keep planned schedule as-is (it already rebuilds when you open the dashboard).
    if (title == "My planned schedule" && myPlannedBadgeCount > 0) {
      return _PillBadge(
        text: "$myPlannedBadgeCount",
        background: const Color(0xFF1E8E3E),
        foreground: Colors.white,
      );
    }

    // Crew sign in/out should be LIVE.
    if (title == "Crew sign in/out") {
      return AnimatedBuilder(
        animation: Listenable.merge([
          CrewSignInOutRepo.instance,
          CrewListRepo.instance,
        ]),
        builder: (_, __) {
          final eligible = CrewSignInOutRepo.instance.eligibleCrew();
          final liveInCount = eligible
              .where(
                (c) => CrewSignInOutRepo.instance.statusFor(c.id).isSignedIn,
              )
              .length;
          final liveOutCount = eligible.length - liveInCount;

          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _PillBadge(
                text: "$liveInCount",
                background: const Color(0xFF1E8E3E),
                foreground: Colors.white,
              ),
              const SizedBox(width: 6),
              _PillBadge(
                text: "$liveOutCount",
                background: const Color(0xFFC5221F),
                foreground: Colors.white,
              ),
            ],
          );
        },
      );
    }

    return const SizedBox.shrink();
  }
}

// -------------------- Brand header --------------------

class _TopBanner extends StatelessWidget {
  final String userName;
  final String role;

  const _TopBanner({required this.userName, required this.role});

  @override
  Widget build(BuildContext context) {
    // Banner height controls how “deep” it feels.
    // Increase/decrease this one value to taste.
    const double bannerHeight = 86;

    return ClipRRect(
      borderRadius: const BorderRadius.only(
        bottomLeft: Radius.circular(20),
        bottomRight: Radius.circular(20),
      ),
      child: Container(
        height: bannerHeight,
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.30),
          border: Border(
            bottom: BorderSide(color: AppTheme.navy.withOpacity(0.14)),
          ),
        ),
        child: Row(
          children: [
            // Center content (title + user line)
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Title row + logo that fills banner height
                  SizedBox(
                    height:
                        44, // gives the banner a consistent height so logo can fill it
                    child: Row(
                      children: [
                        const Expanded(
                          child: Center(
                            child: Text(
                              "CLEAR YACHT",
                              style: TextStyle(
                                color: AppTheme.navy,
                                fontWeight: FontWeight.w800,
                                fontSize: 16,
                                letterSpacing: 2.2,
                                height: 1.0,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 4),

                  // Single line: name + role
                  Text(
                    "Welcome back, $role · $userName",
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppTheme.navy.withOpacity(0.78),
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                      height: 1.1,
                    ),
                  ),
                ],
              ),
            ),

            // Logo fills full banner height
            SizedBox(
              height: bannerHeight,
              width: bannerHeight, // square so it feels strong and fills height
              child: Align(
                alignment: Alignment.centerRight,
                child: const _LogoMark(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LogoMark extends StatelessWidget {
  const _LogoMark();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: double.infinity, // fills the available banner height
      child: Image.asset(
        'assets/icon/clear_yacht_icon_trimmed.png',
        fit: BoxFit.contain, // never crops
        alignment: Alignment.centerRight,
      ),
    );
  }
}

// -------------------- Tile styling --------------------

enum _TileTint { navy, blue, green, red, slate }

class _BridgeTile extends StatelessWidget {
  final String title;
  final IconData icon;
  final _TileTint tint;
  final Widget trailing;
  final VoidCallback onTap;

  const _BridgeTile({
    required this.title,
    required this.icon,
    required this.tint,
    required this.trailing,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bg = _tintBackground(tint);

    return InkWell(
      borderRadius: BorderRadius.circular(DashboardScreen._tileRadius),
      onTap: onTap,
      child: Container(
        height: 62,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(DashboardScreen._tileRadius),
          border: Border.all(color: AppTheme.navy.withOpacity(0.10)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.10),
              blurRadius: 16,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Row(
          children: [
            // ---- LEFT ICON ----
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: AppTheme.navy.withOpacity(0.10),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.navy.withOpacity(0.14)),
              ),
              child: Icon(icon, size: 18, color: AppTheme.navy),
            ),

            const SizedBox(width: 12),

            // ---- TITLE (center-left aligned) ----
            Expanded(
              child: Text(
                title.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppTheme.navy,
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                  letterSpacing: 0.8,
                ),
              ),
            ),

            // ---- BADGES (if any) ----
            trailing,

            const SizedBox(width: 8),

            // ---- RIGHT CHEVRON ----
            Icon(Icons.chevron_right, color: AppTheme.navy.withOpacity(0.6)),
          ],
        ),
      ),
    );
  }

  static Color _tintBackground(_TileTint tint) {
    switch (tint) {
      case _TileTint.navy:
        return const Color(0xFFE6EEF7);
      case _TileTint.blue:
        return const Color(0xFFE2F0FB);
      case _TileTint.green:
        return const Color(0xFFE4F6EC);
      case _TileTint.red:
        return const Color(0xFFFFE5E5);
      case _TileTint.slate:
        return const Color(0xFFECF1F6);
    }
  }
}

class _PillBadge extends StatelessWidget {
  final String text;
  final Color background;
  final Color foreground;

  const _PillBadge({
    required this.text,
    required this.background,
    required this.foreground,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: foreground,
          fontWeight: FontWeight.w900,
          fontSize: 12,
          letterSpacing: 0.2,
        ),
      ),
    );
  }
}
