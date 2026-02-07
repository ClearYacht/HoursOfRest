// lib/modules/crew_sign_in_out/crew_sign_in_out_personal_screen.dart

import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/current_user.dart';
import '../../core/notification_service.dart';
import '../crew_list/crew_list_repo.dart';
import 'crew_pin_service.dart';
import 'crew_sign_in_out_models.dart';
import 'crew_sign_in_out_repo.dart';
import 'yacht_network_config.dart';
import 'yacht_network_service.dart';
import '../../screens/role_selection_screen.dart';
import 'crew_sign_in_out_kiosk_screen.dart';
import 'crew_sign_in_out_roster_screen.dart';

class CrewSignInOutPersonalScreen extends StatefulWidget {
  const CrewSignInOutPersonalScreen({super.key});

  @override
  State<CrewSignInOutPersonalScreen> createState() =>
      _CrewSignInOutPersonalScreenState();
}

class _CrewSignInOutPersonalScreenState
    extends State<CrewSignInOutPersonalScreen>
    with WidgetsBindingObserver {
  // --- Network reminder notification IDs ---
  static const int _leftWhileInNotifId = 2101;
  static const int _backWhileOutNotifId = 2102;

  StreamSubscription<bool>? _netSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    // TEMP: make sure test crew exists (so displayName lookup works)
    CrewListRepo.instance.ensureSeeded();

    YachtNetworkService.instance.start();

    _netSub = YachtNetworkService.instance.changes.listen((reachable) async {
      final user = CurrentUser.instance;

      final crew = CrewListRepo.instance
          .getAll(includeInactive: false)
          .where((c) => c.fullName.trim() == user.displayName.trim())
          .toList(growable: false);

      final me = crew.isEmpty ? null : crew.first;
      if (me == null) return;
      if (!me.isActive || !me.isOnBoard || me.isOnLeave) return;

      final signedIn = CrewSignInOutRepo.instance.isSignedIn(me.id);

      if (!reachable) {
        // Left yacht network
        await NotificationService.instance.cancelById(_backWhileOutNotifId);

        if (signedIn) {
          await NotificationService.instance.scheduleInMinutes(
            id: _leftWhileInNotifId,
            minutes: 3,
            title: "Sign out reminder",
            body:
                "You left the yacht network but you are still signed IN. Please sign OUT.",
          );
        }
      } else {
        // Back on yacht network
        await NotificationService.instance.cancelById(_leftWhileInNotifId);

        if (!signedIn) {
          await NotificationService.instance.scheduleInMinutes(
            id: _backWhileOutNotifId,
            minutes: 10,
            title: "Sign in reminder",
            body:
                "You are back on the yacht network. Please sign IN if you are on board.",
          );
        }
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      YachtNetworkService.instance.start();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _netSub?.cancel();
    super.dispose();
  }

  void _switchProfileForTesting(BuildContext context) {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const RoleSelectionScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    // Force PIN setup on the user's own device (not kiosk).
    return FutureBuilder<bool>(
      future: CrewPinService.instance.hasPin(),
      builder: (context, snap) {
        final hasPin = snap.data == true;

        if (snap.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (!hasPin) {
          return Scaffold(
            appBar: AppBar(title: const Text("Sign in/out PIN")),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      "Set your 4-digit PIN",
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      "This PIN is stored on your device and is required for remote sign-out.",
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: FilledButton(
                        onPressed: () async {
                          final ok = await _setNewPin(context);
                          if (ok && context.mounted) setState(() {});
                        },
                        child: const Text("Set PIN"),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        return _buildMain(context);
      },
    );
  }

  Widget _buildMain(BuildContext context) {
    final user = CurrentUser.instance;

    final crew = CrewListRepo.instance
        .getAll(includeInactive: false)
        .where((c) => c.fullName.trim() == user.displayName.trim())
        .toList(growable: false);

    final me = crew.isEmpty ? null : crew.first;

    if (me == null) {
      return Scaffold(
        appBar: AppBar(title: const Text("Sign in/out")),
        body: const Center(
          child: Text("No crew record matches your display name."),
        ),
      );
    }

    if (!me.isOnBoard || me.isOnLeave || !me.isActive) {
      return Scaffold(
        appBar: AppBar(title: const Text("Sign in/out")),
        body: const Center(
          child: Text("You are currently not marked as on board."),
        ),
      );
    }

    return AnimatedBuilder(
      animation: CrewSignInOutRepo.instance,
      builder: (_, __) {
        final signedIn = CrewSignInOutRepo.instance.isSignedIn(me.id);

        return Scaffold(
          appBar: AppBar(
            title: const Text("Sign in/out"),
            actions: [
              // 🔁 TEMP (testing only): switch profile
              IconButton(
                tooltip: "Switch profile (testing)",
                icon: const Icon(Icons.switch_account),
                onPressed: () => _switchProfileForTesting(context),
              ),

              // 🔐 Change PIN
              IconButton(
                tooltip: "Change PIN",
                icon: const Icon(Icons.lock),
                onPressed: () async {
                  final ok = await _setNewPin(context);
                  if (ok && context.mounted) setState(() {});
                },
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              SizedBox(
                width: double.infinity,
                height: 64,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: signedIn ? Colors.green : Colors.red,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () async {
                    if (signedIn) {
                      // Remote sign-out only (PIN-protected)
                      final ok = await _promptForPin(context);
                      if (!ok) return;

                      CrewSignInOutRepo.instance.setSigned(
                        crewId: me.id,
                        signedIn: false,
                        method: SignEventMethod.remoteSignOut,
                        performedByDisplayName: user.displayName,
                      );
                      return;
                    }

                    // Enforce: Sign IN only when on yacht network AND configured
                    final configured = await YachtNetworkConfig.instance
                        .isConfigured();
                    final reachable = YachtNetworkService.instance.isReachable;
                    final devMode = await YachtNetworkConfig.instance
                        .isDevTestingMode();

                    if (!configured) {
                      await showDialog<void>(
                        context: context,
                        builder: (_) => AlertDialog(
                          title: const Text("Yacht network not set up"),
                          content: const Text(
                            "Sign IN is only available after yacht onboarding is completed "
                            "(archive host/port). Use the kiosk for now.",
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(context),
                              child: const Text("OK"),
                            ),
                          ],
                        ),
                      );
                      return;
                    }

                    if (!reachable && !devMode) {
                      await showDialog<void>(
                        context: context,
                        builder: (_) => AlertDialog(
                          title: const Text("Sign in unavailable"),
                          content: const Text(
                            "Sign IN is only available when connected to the yacht network "
                            "(or via the kiosk).",
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(context),
                              child: const Text("OK"),
                            ),
                          ],
                        ),
                      );
                      return;
                    }

                    CrewSignInOutRepo.instance.setSigned(
                      crewId: me.id,
                      signedIn: true,
                      method: SignEventMethod.selfButton,
                      performedByDisplayName: user.displayName,
                    );
                  },
                  child: Text(signedIn ? "IN" : "OUT"),
                ),
              ),
              const SizedBox(height: 16),

              // --- Captain/FO/HOD roster tile ---
              if (user.isCaptain || user.isFirstOfficer || user.isHod)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.list),
                    title: Text(
                      user.isHod
                          ? "View department sign in/out"
                          : "View all crew sign in/out",
                    ),
                    subtitle: Text(
                      user.isHod
                          ? "Department roster (view only)"
                          : "Full roster (view only)",
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => CrewSignInOutRosterScreen(
                            departmentScope: user.isHod
                                ? user.department
                                : null,
                            showKioskLauncher:
                                user.isCaptain || user.isFirstOfficer,
                            onOpenKiosk: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) =>
                                      const CrewSignInOutKioskScreen(),
                                ),
                              );
                            },
                          ),
                        ),
                      );
                    },
                  ),
                ),

              // --- Captain/FO kiosk tile ---
              if (user.isCaptain || user.isFirstOfficer)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.tablet_mac),
                    title: const Text("Open kiosk board (iPad)"),
                    subtitle: const Text(
                      "Anyone can sign anyone in/out on the kiosk",
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const CrewSignInOutKioskScreen(),
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Future<bool> _promptForPin(BuildContext context) async {
    final controller = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text("Enter 4-digit PIN"),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          maxLength: 4,
          obscureText: true,
          decoration: const InputDecoration(hintText: "••••"),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text("Cancel"),
          ),
          FilledButton(
            onPressed: () async {
              final pin = controller.text.trim();
              final valid = await CrewPinService.instance.verifyPin(pin);
              if (context.mounted) Navigator.pop(context, valid);
            },
            child: const Text("Confirm"),
          ),
        ],
      ),
    );

    return ok == true;
  }

  Future<bool> _setNewPin(BuildContext context) async {
    final c1 = TextEditingController();
    final c2 = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text("Set 4-digit PIN"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: c1,
              keyboardType: TextInputType.number,
              maxLength: 4,
              obscureText: true,
              decoration: const InputDecoration(labelText: "PIN"),
            ),
            TextField(
              controller: c2,
              keyboardType: TextInputType.number,
              maxLength: 4,
              obscureText: true,
              decoration: const InputDecoration(labelText: "Confirm PIN"),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text("Cancel"),
          ),
          FilledButton(
            onPressed: () async {
              final p1 = c1.text.trim();
              final p2 = c2.text.trim();

              final valid =
                  p1.length == 4 &&
                  p2.length == 4 &&
                  p1 == p2 &&
                  int.tryParse(p1) != null;

              if (!valid) {
                if (context.mounted) Navigator.pop(context, false);
                return;
              }

              await CrewPinService.instance.setPin(p1);
              if (context.mounted) Navigator.pop(context, true);
            },
            child: const Text("Save"),
          ),
        ],
      ),
    );

    return ok == true;
  }
}
