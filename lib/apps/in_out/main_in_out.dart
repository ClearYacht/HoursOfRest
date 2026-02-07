// lib/apps/in_out/main_in_out.dart

import 'package:flutter/material.dart';

import '../../modules/crew_sign_in_out/crew_sign_in_out_kiosk_screen.dart';
import 'package:flutter/services.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // ✅ Full-screen kiosk mode (hides status bar + bottom system UI where possible)
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

  // ✅ Keep status bar icons readable on dark-ish backgrounds
  SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.light);

  runApp(const InOutApp());
}

class InOutApp extends StatelessWidget {
  const InOutApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'In/Out Board',
      home: const CrewSignInOutKioskScreen(),
    );
  }
}
