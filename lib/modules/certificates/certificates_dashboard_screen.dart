import 'package:flutter/material.dart';
import '../../core/current_user.dart';
import 'certificates_repo.dart';
import 'certificates_list_screen.dart';

class CertificatesDashboardScreen extends StatefulWidget {
  final bool readOnly;

  const CertificatesDashboardScreen({super.key, this.readOnly = false});

    @override
  State<CertificatesDashboardScreen> createState() =>
      _CertificatesDashboardScreenState();
  }

  class _CertificatesDashboardScreenState extends State<CertificatesDashboardScreen> {
  @override
  Widget build(BuildContext context) {
    final repo = CertificatesRepo.instance;
    repo.seedTestData();

    final user = CurrentUser.instance;

    final expiredCritical = repo.countExpiredCritical();
    final pending = repo.countPendingForRole(
      role: user.role,
      userName: user.displayName,
    );

    return Scaffold(
      appBar: AppBar(title: const Text("Certificates")),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              leading: const Icon(Icons.badge),
              title: const Text("Certificate compliance"),
              subtitle: Text(
                pending > 0
                    ? "$pending pending verification • $expiredCritical critical expired"
                    : expiredCritical == 0
                        ? "No critical certificate issues."
                        : "$expiredCritical critical certificate(s) expired.",
              ),
              trailing: expiredCritical > 0
                  ? _pill("$expiredCritical", Colors.red)
                  : pending > 0
                      ? _pill("$pending", Colors.blue)
                      : const Icon(Icons.chevron_right),
              onTap: () async {
                final changed = await Navigator.push<bool>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => CertificatesListScreen(readOnly: widget.readOnly),
                  ),
                );

                if (changed == true && mounted) {
                  setState(() {});
                }
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _pill(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}