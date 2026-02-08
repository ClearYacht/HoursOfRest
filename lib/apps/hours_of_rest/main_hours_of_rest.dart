// lib/apps/hours_of_rest/main_hours_of_rest.dart

import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../core/current_user.dart';
import '../../core/global_chart_background.dart';

import '../../core/boat_artwork/boat_artwork_repo.dart';
import '../../core/boat_particulars/boat_particulars_repo.dart';
import '../../core/signatures/signature_repo.dart';

import '../../modules/hours_of_rest/hours_of_rest_repo.dart';
import '../../modules/hours_of_rest/hours_of_rest_settings_repo.dart';
import '../../modules/hours_of_rest/hours_of_rest_home_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // ✅ Single-user TestFlight demo defaults
  // (We can swap this to a role picker later)
  CurrentUser.instance.role = "Crew";
  CurrentUser.instance.displayName = "Demo Crew";

  // ✅ Load shared assets/settings used by PDFs (logo, boat particulars, signatures)
  await BoatArtworkRepo.instance.load();
  await BoatParticularsRepo.instance.load();
  await SignatureRepo.instance.loadForCurrentUser();

  // ✅ HoR settings (approval rules etc.)
  await HoursOfRestSettingsRepo.instance.load();

  // ✅ If your HoR repo has any async init, do it here (safe if it’s sync today)
  // ignore: unawaited_futures
  HoursOfRestRepo.instance;

  runApp(const HoursOfRestApp());
}

class HoursOfRestApp extends StatelessWidget {
  const HoursOfRestApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Hours of Rest',
      theme: AppTheme.build(),
      builder: (context, child) {
        if (child == null) return const SizedBox.shrink();
        return GlobalChartBackground(child: child);
      },
      home: const HoursOfRestHomeScreen(),
    );
  }
}
