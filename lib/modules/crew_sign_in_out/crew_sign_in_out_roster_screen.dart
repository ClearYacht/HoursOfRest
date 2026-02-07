import 'package:flutter/material.dart';
import '../crew_list/crew_list_models.dart';
import '../crew_list/crew_list_repo.dart';
import 'crew_sign_in_out_repo.dart';

class CrewSignInOutRosterScreen extends StatelessWidget {
  final Department? departmentScope;
  final bool showKioskLauncher;
  final VoidCallback? onOpenKiosk;

  const CrewSignInOutRosterScreen({
    super.key,
    required this.departmentScope,
    required this.showKioskLauncher,
    required this.onOpenKiosk,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
     animation: Listenable.merge([CrewSignInOutRepo.instance, CrewListRepo.instance]),
      builder: (_, __) {
        var crew = CrewSignInOutRepo.instance.eligibleCrew();

        if (departmentScope != null) {
          crew = crew.where((c) => c.department == departmentScope).toList(growable: false);
        }

        return Scaffold(
          appBar: AppBar(
            title: Text(departmentScope == null ? "Crew sign in/out" : "Department sign in/out"),
            actions: [
              if (showKioskLauncher && onOpenKiosk != null)
                IconButton(
                  tooltip: "Open kiosk board (iPad)",
                  icon: const Icon(Icons.tablet_mac),
                  onPressed: onOpenKiosk,
                ),
            ],
          ),
          body: crew.isEmpty
              ? const Center(child: Text("No eligible crew found."))
              : ListView.separated(
                  itemCount: crew.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (_, i) {
                    final c = crew[i];
                    final st = CrewSignInOutRepo.instance.statusFor(c.id);

                    return ListTile(
                      title: Text(c.fullName),
                      subtitle: Text("${c.department.label} • ${c.position}"),
                      trailing: _statusChip(st.isSignedIn),
                    );
                  },
                ),
        );
      },
    );
  }

  Widget _statusChip(bool signedIn) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: signedIn ? Colors.green : Colors.grey.shade400,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        signedIn ? "IN" : "OUT",
        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
      ),
    );
  }
}