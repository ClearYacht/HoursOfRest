import 'package:flutter/material.dart';
import '../current_user.dart';
import '../../screens/dashboard_screen.dart';
import 'onboarding_steps_registry.dart';
import 'onboarding_store.dart';

class OnboardingHubScreen extends StatefulWidget {
  const OnboardingHubScreen({super.key});

  @override
  State<OnboardingHubScreen> createState() => _OnboardingHubScreenState();
}

class _OnboardingHubScreenState extends State<OnboardingHubScreen> {
  @override
  Widget build(BuildContext context) {
    final user = CurrentUser.instance;
    final steps = OnboardingStepsRegistry.stepsFor(user);

    return Scaffold(
      appBar: AppBar(
        title: const Text("Onboarding & setup"),
      ),
      body: FutureBuilder<Map<String, bool>>(
        future: _loadDoneMap(user, steps),
        builder: (context, snap) {
          final doneMap = snap.data ?? {};
          final doneCount = steps.where((s) => doneMap[s.key] == true).length;

          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }

          if (steps.isEmpty) {
            return _finishBody(context, "No setup steps required for this role.");
          }

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                "Progress: $doneCount / ${steps.length}",
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),

              for (final s in steps)
                Card(
                  child: ListTile(
                    leading: Icon(s.icon),
                    title: Text(s.title),
                    subtitle: Text(s.description),
                    trailing: doneMap[s.key] == true
                        ? const Icon(Icons.check_circle, color: Colors.green)
                        : const Icon(Icons.chevron_right),
                    onTap: () async {
                      final result = await Navigator.of(context).push<bool>(
                        MaterialPageRoute(builder: (ctx) => s.builder(ctx)),
                      );
                      if (!mounted) return;
                      if (result == true) setState(() {});
                    },
                  ),
                ),

              const SizedBox(height: 16),

              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  onPressed: doneCount == steps.length
                      ? () => _finish(context)
                      : null,
                  child: const Text("Finish setup"),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _finishBody(BuildContext context, String text) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(text, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton(
                onPressed: () => _finish(context),
                child: const Text("Continue"),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<Map<String, bool>> _loadDoneMap(CurrentUser user, List steps) async {
  final map = <String, bool>{};

  for (final s in steps) {
    map[s.key] = await OnboardingStore.instance.isDone(
      stepKey: s.key,
      role: user.normalizedRole,
    );
  }

  return map;
}

  void _finish(BuildContext context) {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const DashboardScreen()),
      (route) => false,
    );
  }
}