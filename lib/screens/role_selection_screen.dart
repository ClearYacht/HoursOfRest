import 'package:flutter/material.dart';
import '../core/current_user.dart';
import '../modules/crew_list/crew_list_repo.dart';
import '../modules/crew_list/crew_list_models.dart';
import 'dashboard_screen.dart';
import '../core/build_flags.dart';
import '../core/demo/demo_lock.dart';

void applyRoleDepartmentScope() {
  final user = CurrentUser.instance;
  user.department = null;

  final r = user.role.trim();

  // First Officer = Deck HOD
  if (r == "First Officer") {
    user.department = Department.deck;
    return;
  }

  // Other HoDs are marked with (HOD)
  if (!r.contains("(HOD)")) return;

  if (r.startsWith("Engineering")) {
    user.department = Department.engineering;
    return;
  }

  if (r.startsWith("Interior")) {
    user.department = Department.interior;
    return;
  }

  if (r.startsWith("Galley")) {
    user.department = Department.galley;
    return;
  }
}

class RoleSelectionScreen extends StatefulWidget {
  const RoleSelectionScreen({super.key});

  @override
  State<RoleSelectionScreen> createState() => _RoleSelectionScreenState();
}

class _RoleSelectionScreenState extends State<RoleSelectionScreen> {
  String _roleForCrewMember(CrewMember c) {
    final pos = c.position.trim();

    if (pos == "Captain") return "Captain";
    if (pos == "First Officer") return "First Officer";

    // HOD mapping (based on department)
    if (pos == "Chief Engineer") return "Engineering (HOD)";
    if (pos == "Chief Stewardess") return "Interior (HOD)";
    if (pos == "Chef") return "Galley (HOD)";

    // Everyone else is crew for now
    return "Crew";
  }

  @override
  Widget build(BuildContext context) {
    // TEMP: seed crew so we can pick profiles during development/testing
    CrewListRepo.instance.ensureSeeded();
    final crew = CrewListRepo.instance.getAll(includeInactive: false);

    return Scaffold(
      appBar: AppBar(title: const Text("Select Your Role")),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text("Role", style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          const Text(
            "Select your profile",
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),

          for (final c in crew)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: ElevatedButton(
                onPressed: () {
                  final role = _roleForCrewMember(c);

                  CurrentUser.instance.displayName = c.fullName;
                  CurrentUser.instance.role = role;

                  applyRoleDepartmentScope();

                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const DashboardScreen()),
                  );
                },
                child: Text("${c.position} — ${c.fullName}"),
              ),
            ),

          const SizedBox(height: 12),

          // Keep these for testing/admin access (optional)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: OutlinedButton(
              onPressed: () {
                CurrentUser.instance.displayName = "Management";
                CurrentUser.instance.role = "Management";
                applyRoleDepartmentScope();
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const DashboardScreen()),
                );
              },
              child: const Text("Management"),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: OutlinedButton(
              onPressed: () {
                CurrentUser.instance.displayName = "Admin";
                CurrentUser.instance.role = "Admin";
                applyRoleDepartmentScope();
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const DashboardScreen()),
                );
              },
              child: const Text("Admin"),
            ),
          ),
        ],
      ),
    );
  }
}
