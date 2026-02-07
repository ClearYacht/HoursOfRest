import 'package:flutter/material.dart';

import 'screens/role_selection_screen.dart';
import 'core/app_theme.dart';
import 'core/notification_service.dart';
import 'modules/crew_list/crew_list_repo.dart';
import 'modules/crew_sign_in_out/yacht_network_config.dart';
import 'core/onboarding/onboarding_store.dart';
import 'modules/crew_watch_planner/planner_repo.dart';
import 'modules/hours_of_rest/hours_of_rest_repo.dart';
import 'core/global_chart_background.dart';
import 'core/boat_artwork/boat_artwork_repo.dart';
import 'core/current_user.dart';
import 'core/notifications/notification_store.dart';
import 'modules/crew_list/crew_list_screen.dart';
import 'core/build_flags.dart';

// DEV toggle: set true only when you want to skip onboarding steps during testing.
// Keeping it top-level avoids analyzer "dead_code" warnings.
bool kDevSkipOnboarding = false;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ISMApp());
}

class ISMApp extends StatefulWidget {
  const ISMApp({super.key});

  @override
  State<ISMApp> createState() => _ISMAppState();
}

class _ISMAppState extends State<ISMApp> {
  bool _initStarted = false;

  // Simple in-memory de-dupe for planner notifications.
  // Prevents rapid duplicate OS notifications for the same logical event.
  final Map<String, DateTime> _recentPlannerNotificationKeys = {};

  bool _shouldSendPlannerNotification(
    String key, {
    Duration cooldown = const Duration(minutes: 5),
  }) {
    final now = DateTime.now();

    // Clean out old entries (cheap + keeps map small)
    _recentPlannerNotificationKeys.removeWhere(
      (_, t) => now.difference(t) > cooldown,
    );

    final last = _recentPlannerNotificationKeys[key];
    if (last != null && now.difference(last) <= cooldown) {
      return false;
    }

    _recentPlannerNotificationKeys[key] = now;
    return true;
  }

  @override
  void initState() {
    super.initState();

    // Run startup work only AFTER the first frame is rendered.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initialiseOnce();
    });
  }

  String? _resolveCurrentCrewId() {
    final user = CurrentUser.instance;

    // If your CurrentUser already has a crewId field, prefer it.
    // If not, fall back to matching by displayName.
    if (BuildFlags.testFlightSingleUser) {
      CurrentUser.instance.role = "Captain";
      CurrentUser.instance.displayName = "Demo User";
      CurrentUser.instance.department = null;
    }
    try {
      final dynamic u = user;
      final String? direct = u.crewId as String?;
      if (direct != null && direct.trim().isNotEmpty) return direct;
    } catch (_) {
      // ignore
    }

    final all = CrewListRepo.instance.getAll(includeInactive: true);

    // Match by full name (displayName). This is your best available fallback.
    final match = all.where(
      (c) => c.fullName.trim() == user.displayName.trim(),
    );
    if (match.isNotEmpty) return match.first.id;

    return null;
  }

  Future<void> _initialiseOnce() async {
    if (_initStarted) return;
    _initStarted = true;

    CurrentUser.instance.ensureDemoUser();

    // TestFlight single-user build: skip modules not needed for Crew List demo.
    if (BuildFlags.testFlightSingleUser) {
      await BoatArtworkRepo.instance.load();
      CrewListRepo.instance
          .ensureSeeded(); // or comment this out if you want empty by default
      debugPrint("✅ TestFlight single-user init complete (Crew List only)");
      return;
    }

    try {
      // 1) Notifications (plugin) — do not run before runApp on iOS cold start
      await NotificationService.instance.init();
      await NotificationStore.instance.load();

      // ------------------------------------------------------------
      // Watch planner approval/rejection notifications (HoD targeted)
      // ------------------------------------------------------------
      PlannerRepo.instance.onEvent = (event) {
        final currentCrewId = _resolveCurrentCrewId();

        // If targets were supplied, only notify intended recipients.
        if (event.targetCrewIds.isNotEmpty && currentCrewId != null) {
          if (!event.targetCrewIds.contains(currentCrewId)) return;
        }

        // ✅ RECORD in inbox (7-day store)
        NotificationStore.instance.add(
          type: event.type,
          title: event.title,
          message: event.message,
        );

        // ✅ Fire OS notification only once per logical event
        final notificationKey =
            "planner_event_${event.type}_${event.title}_${event.message}";

        final id = NotificationService.instance.idFromKey(notificationKey);

        // ✅ De-dupe locally (NotificationService may not implement de-dupe)
        if (_shouldSendPlannerNotification(notificationKey)) {
          NotificationService.instance.scheduleInMinutes(
            id: id,
            minutes: 0,
            title: event.title,
            body: event.message,
            channelId: "planner_events",
            channelName: "Planner events",
            channelDescription: "Approvals, rejections and schedule events",
          );
        }
      };

      // 2) Dev defaults
      await YachtNetworkConfig.instance.ensureDevDefaultsForTesting();
      await YachtNetworkConfig.instance.ensureTemporaryDefaultsForTesting();
      await BoatArtworkRepo.instance.load();

      // 3) Seed test crew
      CrewListRepo.instance.ensureSeeded(); // TEMP: seed test crew at startup

      // 4) TEMP (testing): disable this by default.
      // Set to true ONLY when you want to skip onboarding during quick testing.
      if (kDevSkipOnboarding) {
        const stepKey = "crew_signinout_network";
        await OnboardingStore.instance.markDone(
          stepKey: stepKey,
          role: "Engineering (HOD)",
        );
        await OnboardingStore.instance.markDone(
          stepKey: stepKey,
          role: "First Officer",
        );
        await OnboardingStore.instance.markDone(
          stepKey: stepKey,
          role: "Captain",
        );
        await OnboardingStore.instance.markDone(
          stepKey: stepKey,
          role: "Interior (HOD)",
        );
        await OnboardingStore.instance.markDone(
          stepKey: stepKey,
          role: "Galley (HOD)",
        );
      }

      // 5) Wire Planner -> HoR ingestion callback
      PlannerRepo.instance.onPeriodApproved = (period) {
        try {
          // Clear old drafts for this period (prevents stale drafts if re-approved)
          HoursOfRestRepo.instance.clearPlannerDraftsForPeriod(period.id);

          // Cache crew list once (safer + faster)
          final allCrew = CrewListRepo.instance.getAll(includeInactive: true);

          String crewNameFor(String crewId) {
            final match = allCrew.where((c) => c.id == crewId);
            if (match.isEmpty) return "Unknown";
            return match.first.fullName;
          }

          // Ingest all shifts for this period into HoR drafts
          for (final deptPlan in PlannerRepo.instance.deptPlansFor(period.id)) {
            final shifts = PlannerRepo.instance.shiftsForDeptPlan(deptPlan.id);

            for (final s in shifts) {
              for (final crewId in s.assignedCrewIds) {
                HoursOfRestRepo.instance.ingestPlannedShiftFromPlanner(
                  periodId: period.id,
                  departmentPlanId: deptPlan.id,
                  shiftId: s.id,
                  crewId: crewId,
                  crewName: crewNameFor(crewId),
                  start: s.start,
                  end: s.end,
                  label: s.label,
                );
              }
            }
          }

          // Auto-populate HoR months for each crew member touched in this period
          final touchedCrewNames = <String>{};

          final draftsForThisPeriod = HoursOfRestRepo.instance
              .allPlannerDrafts()
              .where((d) => d.periodId == period.id)
              .toList();

          for (final d in draftsForThisPeriod) {
            touchedCrewNames.add(d.crewName);
          }

          for (final crewName in touchedCrewNames) {
            HoursOfRestRepo.instance.autoPopulateMonthFromPlannerDrafts(
              userName: crewName,
              month: period.start,
              onlyPeriodId: period.id,
            );

            if (period.start.month != period.end.month ||
                period.start.year != period.end.year) {
              HoursOfRestRepo.instance.autoPopulateMonthFromPlannerDrafts(
                userName: crewName,
                month: period.end,
                onlyPeriodId: period.id,
              );
            }
          }

          debugPrint(
            "✅ Planner approved + HoR drafts ingested + months populated for period=${period.id}",
          );
        } catch (e, st) {
          debugPrint("❌ onPeriodApproved crashed: $e\n$st");
        }
      };

      debugPrint("✅ Startup init complete");
    } catch (e, st) {
      debugPrint("❌ Startup init failed: $e\n$st");
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Clear Yacht',
      theme: AppTheme.build(),
      builder: (context, child) {
        if (child == null) return const SizedBox.shrink();
        return GlobalChartBackground(child: child);
      },
      home: BuildFlags.testFlightSingleUser
          ? const CrewListScreen()
          : const RoleSelectionScreen(),
    );
  }
}
