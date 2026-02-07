// lib/modules/crew_sign_in_out/crew_sign_in_out_entry_screen.dart

import 'package:flutter/material.dart';
import '../../core/current_user.dart';
import 'crew_sign_in_out_personal_screen.dart';

class CrewSignInOutEntryScreen extends StatelessWidget {
  const CrewSignInOutEntryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = CurrentUser.instance;

    if (user.isManagement) {
      return Scaffold(
        appBar: AppBar(title: const Text("Crew sign in/out")),
        body: const Center(
          child: Text("You do not have access to this module."),
        ),
      );
    }

    // Crew/Captain/FO/HOD all use the personal screen (it contains the roster + kiosk tiles
    // for Captain/FO/HOD when applicable).
    return const CrewSignInOutPersonalScreen();
  }
}
