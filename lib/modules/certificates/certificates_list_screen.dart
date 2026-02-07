import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import '../../core/current_user.dart';
import 'certificates_repo.dart';
import 'certificates_models.dart';
import 'certificate_detail_screen.dart';
import 'certificate_upload_screen.dart';

class CertificatesListScreen extends StatefulWidget {
  final bool readOnly;

  const CertificatesListScreen({super.key, this.readOnly = false});

  @override
  State<CertificatesListScreen> createState() => _CertificatesListScreenState();
}

class _CertificatesListScreenState extends State<CertificatesListScreen> {
  @override
  void initState() {
    super.initState();

    // Seed once (temporary) - DEBUG ONLY
    if (kDebugMode) {
      CertificatesRepo.instance.seedTestData();
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = CurrentUser.instance;
    final certs = CertificatesRepo.instance.visibleForRole(
      role: user.role,
      userName: user.displayName,
    );

    final filteredCerts = user.isCrew
        ? certs.where((c) => c.category == CertificateCategory.crew).toList()
        : certs;

    return Scaffold(
      appBar: AppBar(title: const Text("Certificates")),
      floatingActionButton: widget.readOnly
          ? null
          : FloatingActionButton(
              onPressed: () async {
                final changed = await Navigator.push<bool>(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        CertificateUploadScreen(readOnly: widget.readOnly),
                  ),
                );

                if (changed == true && mounted) {
                  setState(() {});
                }
              },
              child: const Icon(Icons.add),
            ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _Section(
            title: "Personal certificates",
            certs: _sortedByUrgency(
              filteredCerts
                  .where(
                    (c) =>
                        c.category == CertificateCategory.crew &&
                        c.crewFolder == CrewCertificateFolder.personal,
                  )
                  .toList(),
            ),
            readOnly: widget.readOnly,
            onChanged: () => setState(() {}),
          ),
          const SizedBox(height: 16),

          _Section(
            title: "Passport",
            certs: _sortedByUrgency(
              filteredCerts
                  .where(
                    (c) =>
                        c.category == CertificateCategory.crew &&
                        c.crewFolder == CrewCertificateFolder.passport,
                  )
                  .toList(),
            ),
            readOnly: widget.readOnly,
            onChanged: () => setState(() {}),
          ),
          const SizedBox(height: 16),

          _Section(
            title: "Drivers license",
            certs: _sortedByUrgency(
              filteredCerts
                  .where(
                    (c) =>
                        c.category == CertificateCategory.crew &&
                        c.crewFolder == CrewCertificateFolder.driversLicense,
                  )
                  .toList(),
            ),
            readOnly: widget.readOnly,
            onChanged: () => setState(() {}),
          ),
          if (!user.isCrew) ...[
            const SizedBox(height: 16),
            _Section(
              title: "Vessel Certificates",
              certs: _sortedByUrgency(
                certs
                    .where((c) => c.category == CertificateCategory.vessel)
                    .toList(),
              ),
              readOnly: widget.readOnly,
              onChanged: () => setState(() {}),
            ),
            const SizedBox(height: 16),
            _Section(
              title: "Equipment Certificates",
              certs: _sortedByUrgency(
                certs
                    .where((c) => c.category == CertificateCategory.equipment)
                    .toList(),
              ),
              readOnly: widget.readOnly,
              onChanged: () => setState(() {}),
            ),
          ],
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  final String title;
  final List<CertificateRecord> certs;
  final bool readOnly;
  final VoidCallback onChanged;

  const _Section({
    required this.title,
    required this.certs,
    required this.readOnly,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    if (certs.isEmpty) {
      return Card(
        child: ListTile(
          title: Text(title),
          subtitle: const Text("No certificates"),
        ),
      );
    }

    return Card(
      child: ExpansionTile(
        title: Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
            ),
            _SectionFlag(status: _sectionStatus(certs)),
          ],
        ),
        subtitle: Text("${certs.length} certificate(s)"),
        children: [
          const Divider(height: 1),
          for (final c in certs)
            ListTile(
              title: Text(c.title),
              subtitle: c.expiryDate == null
                  ? const Text("No expiry")
                  : Text(
                      "Expires: ${c.expiryDate!.toLocal().toString().split(' ').first}",
                    ),
              trailing: _StatusBadge(status: c.status),
              onTap: () async {
                final changed = await Navigator.push<bool>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => CertificateDetailScreen(
                      certificate: c,
                      readOnly: readOnly,
                    ),
                  ),
                );

                if (changed == true) {
                  onChanged();
                }
              },
            ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final CertificateStatus status;

  const _StatusBadge({required this.status});

  @override
  Widget build(BuildContext context) {
    late final Color color;
    late final String text;

    switch (status) {
      case CertificateStatus.pendingVerification:
        color = Colors.blue;
        text = "PENDING";
        break;
      case CertificateStatus.valid:
        color = Colors.green;
        text = "VALID";
        break;
      case CertificateStatus.expiring:
        color = Colors.orange;
        text = "EXPIRING";
        break;
      case CertificateStatus.expired:
        color = Colors.red;
        text = "EXPIRED";
        break;
      case CertificateStatus.archived:
        color = Colors.grey;
        text = "ARCHIVED";
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w800,
          fontSize: 12,
        ),
      ),
    );
  }
}

enum _SectionStatus { green, amber, red }

List<CertificateRecord> _sortedByUrgency(List<CertificateRecord> input) {
  final list = [...input];

  int rank(CertificateStatus s) {
    switch (s) {
      case CertificateStatus.expired:
        return 0;
      case CertificateStatus.pendingVerification:
        return 1;
      case CertificateStatus.expiring:
        return 2;
      case CertificateStatus.valid:
        return 3;
      case CertificateStatus.archived:
        return 4;
    }
  }

  DateTime farFuture() => DateTime(9999, 12, 31);

  list.sort((a, b) {
    final r = rank(a.status).compareTo(rank(b.status));
    if (r != 0) return r;

    // Earlier expiry first; null expiry goes last
    final ad = a.expiryDate ?? farFuture();
    final bd = b.expiryDate ?? farFuture();
    final d = ad.compareTo(bd);
    if (d != 0) return d;

    return a.title.toLowerCase().compareTo(b.title.toLowerCase());
  });

  return list;
}

_SectionStatus _sectionStatus(List<CertificateRecord> certs) {
  if (certs.any((c) => c.status == CertificateStatus.expired)) {
    return _SectionStatus.red;
  }

  if (certs.any(
    (c) =>
        c.status == CertificateStatus.expiring ||
        c.status == CertificateStatus.pendingVerification,
  )) {
    return _SectionStatus.amber;
  }

  return _SectionStatus.green;
}

class _SectionFlag extends StatelessWidget {
  final _SectionStatus status;

  const _SectionFlag({required this.status});

  @override
  Widget build(BuildContext context) {
    late final Color color;
    late final String text;

    switch (status) {
      case _SectionStatus.green:
        color = Colors.green;
        text = "OK";
        break;
      case _SectionStatus.amber:
        color = Colors.orange;
        text = "ATTN";
        break;
      case _SectionStatus.red:
        color = Colors.red;
        text = "ISSUE";
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w800,
          fontSize: 11,
        ),
      ),
    );
  }
}
