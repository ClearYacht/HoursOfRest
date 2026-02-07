// lib/apps/crew_list/main_crew_list.dart

import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../core/current_user.dart';
import '../../core/global_chart_background.dart';

import '../../core/boat_artwork/boat_artwork_repo.dart';
import '../../core/boat_particulars/boat_particulars_repo.dart';
import '../../core/signatures/signature_repo.dart';

import '../../modules/crew_list/crew_list_repo.dart';
import '../../modules/crew_list/crew_list_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // ✅ Single-user TestFlight demo: always enter as Captain
  CurrentUser.instance.role = "Captain";
  CurrentUser.instance.displayName = "";

  // ✅ Load required PDF assets/settings data
  await BoatArtworkRepo.instance.load();
  await BoatParticularsRepo.instance.load();
  await SignatureRepo.instance.loadForCurrentUser();

  // ❌ No demo seeding for TestFlight release
  // CrewListRepo.instance.ensureSeeded();

  runApp(const CrewListApp());
}

class CrewListApp extends StatelessWidget {
  const CrewListApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Crew List',
      theme: AppTheme.build(),
      builder: (context, child) {
        if (child == null) return const SizedBox.shrink();
        return GlobalChartBackground(child: child);
      },
      home: const CrewListScreen(),
    );
  }
}
