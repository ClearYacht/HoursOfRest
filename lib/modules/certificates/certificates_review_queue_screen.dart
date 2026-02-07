import 'package:flutter/material.dart';

import '../../core/current_user.dart';
import 'certificates_models.dart';
import 'certificates_repo.dart';
import 'certificate_detail_screen.dart';

class CertificatesReviewQueueScreen extends StatefulWidget {
  const CertificatesReviewQueueScreen({super.key});

  @override
  State<CertificatesReviewQueueScreen> createState() =>
      _CertificatesReviewQueueScreenState();
}

class _CertificatesReviewQueueScreenState
    extends State<CertificatesReviewQueueScreen> {
  @override
  Widget build(BuildContext context) {
    final user = CurrentUser.instance;

    // Captain sees everything, but we only want pending approvals here.
    final visible = CertificatesRepo.instance.visibleForRole(
      role: user.role,
      userName: user.displayName,
    );

    final pending =
        visible
            .where((c) => c.status == CertificateStatus.pendingVerification)
            .toList()
          ..sort((a, b) {
            // Optional: critical first, then earliest expiry, then title
            final crit = (b.isCritical ? 1 : 0).compareTo(a.isCritical ? 1 : 0);
            if (crit != 0) return crit;

            final aDate = a.expiryDate ?? DateTime(9999, 12, 31);
            final bDate = b.expiryDate ?? DateTime(9999, 12, 31);
            final d = aDate.compareTo(bDate);
            if (d != 0) return d;

            return a.title.toLowerCase().compareTo(b.title.toLowerCase());
          });

    return Scaffold(
      appBar: AppBar(title: const Text("Certificates • Pending approval")),
      body: pending.isEmpty
          ? const Center(child: Text("No certificates waiting for approval."))
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: pending.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, i) {
                final c = pending[i];

                final expiryText = c.expiryDate == null
                    ? "No expiry"
                    : "Expires: ${c.expiryDate!.toLocal().toString().split(' ').first}";

                return Card(
                  child: ListTile(
                    leading: Icon(
                      c.isCritical ? Icons.priority_high : Icons.description,
                      color: c.isCritical ? Colors.red : null,
                    ),
                    title: Text(c.title),
                    subtitle: Text(
                      [
                        c.category.name.toUpperCase(),
                        if ((c.ownerUserName ?? "").isNotEmpty)
                          "Owner: ${c.ownerUserName}",
                        expiryText,
                      ].join(" • "),
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () async {
                      final changed = await Navigator.push<bool>(
                        context,
                        MaterialPageRoute(
                          builder: (_) => CertificateDetailScreen(
                            certificate: c,
                            readOnly: false,
                          ),
                        ),
                      );

                      if (changed == true && mounted) {
                        setState(() {});
                      }
                    },
                  ),
                );
              },
            ),
    );
  }
}
