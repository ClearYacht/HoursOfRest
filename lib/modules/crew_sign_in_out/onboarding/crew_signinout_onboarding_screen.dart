import 'package:flutter/material.dart';
import '../../../core/current_user.dart';
import '../../../core/onboarding/onboarding_store.dart';
import '../yacht_network_config.dart';
import '../crew_sign_in_out_repo.dart';
import '../kiosk_add_crew_screen.dart';

class CrewSigninOutOnboardingScreen extends StatefulWidget {
  const CrewSigninOutOnboardingScreen({super.key});

  @override
  State<CrewSigninOutOnboardingScreen> createState() =>
      _CrewSigninOutOnboardingScreenState();
}

class _CrewSigninOutOnboardingScreenState
    extends State<CrewSigninOutOnboardingScreen> {
  final _formKey = GlobalKey<FormState>();
  final _host = TextEditingController();
  final _port = TextEditingController(text: "80");

  bool _saving = false;
  bool _loadingCrew = true;

  static const stepKey = "crew_signinout_network";

  @override
  void initState() {
    super.initState();
    _loadExisting();
  }

  Future<void> _loadExisting() async {
    if (mounted) setState(() => _loadingCrew = true);

    final host = await YachtNetworkConfig.instance.getArchiveHost();
    final port = await YachtNetworkConfig.instance.getArchivePort();

    if (host != null) _host.text = host;
    if (port != null) _port.text = port.toString();

    // Load kiosk crew so we can manage On Leave / Remove / Reinstate
    await CrewSignInOutRepo.instance.ensureKioskLoaded();

    if (!mounted) return;
    setState(() => _loadingCrew = false);
  }

  @override
  void dispose() {
    _host.dispose();
    _port.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = CurrentUser.instance;

    final eligible = CrewSignInOutRepo.instance.eligibleCrew();
    final onLeave = CrewSignInOutRepo.instance.kioskOnLeaveCrew();

    return Scaffold(
      appBar: AppBar(title: const Text("Crew Sign In/Out setup")),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            "Yacht network detection (coming soon)",
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.grey,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            "This feature is temporarily disabled and will be enabled in a future update.",
            style: TextStyle(color: Colors.grey),
          ),
          const SizedBox(height: 16),
          Form(
            key: _formKey,
            child: Column(
              children: [
                IgnorePointer(
                  ignoring: true,
                  child: Opacity(
                    opacity: 0.4,
                    child: Column(
                      children: [
                        TextFormField(
                          controller: _host,
                          enabled: false,
                          decoration: const InputDecoration(
                            labelText: "Archive drive host / IP",
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _port,
                          enabled: false,
                          decoration: const InputDecoration(
                            labelText: "Port",
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 20),
                const Divider(),
                const SizedBox(height: 12),

                // ✅ ADD CREW (moved from main kiosk screen)
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: FilledButton.icon(
                    icon: const Icon(Icons.person_add),
                    label: const Text("Add crew"),
                    onPressed: _saving
                        ? null
                        : () async {
                            await Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const KioskAddCrewScreen(),
                              ),
                            );

                            // Refresh lists after returning
                            await CrewSignInOutRepo.instance
                                .ensureKioskLoaded();
                            if (mounted) setState(() {});
                          },
                  ),
                ),

                const SizedBox(height: 18),

                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    "Manage kiosk crew",
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  "Reinstate crew marked On Leave, or remove crew from this kiosk.",
                ),
                const SizedBox(height: 12),

                if (_loadingCrew)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else ...[
                  _sectionHeader("On leave (${onLeave.length})"),
                  const SizedBox(height: 8),
                  if (onLeave.isEmpty)
                    const Text("No crew currently on leave.")
                  else
                    ...onLeave.map((c) {
                      return Card(
                        child: ListTile(
                          title: Text(c.fullName),
                          subtitle: Text(c.position),
                          trailing: FilledButton(
                            onPressed: _saving
                                ? null
                                : () async {
                                    setState(() => _saving = true);
                                    try {
                                      await CrewSignInOutRepo.instance
                                          .reinstateKioskCrew(c.id);
                                      if (mounted) setState(() {});
                                    } finally {
                                      if (mounted) {
                                        setState(() => _saving = false);
                                      }
                                    }
                                  },
                            child: const Text("Reinstate"),
                          ),
                        ),
                      );
                    }),

                  const SizedBox(height: 14),
                  _sectionHeader("Eligible (${eligible.length})"),
                  const SizedBox(height: 8),
                  if (eligible.isEmpty)
                    const Text(
                      "No eligible crew. Use the Add crew button above.",
                    )
                  else
                    ...eligible.map((c) {
                      return Card(
                        child: ListTile(
                          title: Text(c.fullName),
                          subtitle: Text(c.position),
                          trailing: Wrap(
                            spacing: 8,
                            children: [
                              OutlinedButton(
                                onPressed: _saving
                                    ? null
                                    : () async {
                                        setState(() => _saving = true);
                                        try {
                                          await CrewSignInOutRepo.instance
                                              .setKioskCrewOnLeave(
                                                crewId: c.id,
                                                onLeave: true,
                                              );
                                          if (mounted) setState(() {});
                                        } finally {
                                          if (mounted) {
                                            setState(() => _saving = false);
                                          }
                                        }
                                      },
                                child: const Text("On leave"),
                              ),
                              IconButton(
                                tooltip: "Remove permanently",
                                onPressed: _saving
                                    ? null
                                    : () async {
                                        final ok = await showDialog<bool>(
                                          context: context,
                                          builder: (ctx) => AlertDialog(
                                            title: const Text("Remove crew?"),
                                            content: Text(
                                              "Permanently remove ${c.fullName} from this kiosk?",
                                            ),
                                            actions: [
                                              TextButton(
                                                onPressed: () => Navigator.of(
                                                  ctx,
                                                ).pop(false),
                                                child: const Text("Cancel"),
                                              ),
                                              FilledButton(
                                                onPressed: () =>
                                                    Navigator.of(ctx).pop(true),
                                                child: const Text("Remove"),
                                              ),
                                            ],
                                          ),
                                        );

                                        if (ok == true) {
                                          setState(() => _saving = true);
                                          try {
                                            await CrewSignInOutRepo.instance
                                                .removeKioskCrewPermanently(
                                                  c.id,
                                                );
                                            if (mounted) setState(() {});
                                          } finally {
                                            if (mounted) {
                                              setState(() => _saving = false);
                                            }
                                          }
                                        }
                                      },
                                icon: const Icon(Icons.delete_forever),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                ],

                const SizedBox(height: 18),

                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: FilledButton(
                    onPressed: _saving
                        ? null
                        : () => _save(user.normalizedRole),
                    child: Text(_saving ? "Saving..." : "Save & continue"),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionHeader(String text) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Text(text, style: const TextStyle(fontWeight: FontWeight.w800)),
    );
  }

  Future<void> _save(String role) async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _saving = true);
    try {
      // Yacht network detection disabled for now
      // (intentionally not saving host/port in this release)

      await OnboardingStore.instance.markDone(stepKey: stepKey, role: role);

      if (!mounted) return;
      Navigator.pop(context, true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}
