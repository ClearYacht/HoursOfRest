import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import '../../core/current_user.dart';
import 'certificates_models.dart';
import 'certificates_repo.dart';
import 'certificate_pdf_viewer_screen.dart';
import '../../core/certificates_settings_store.dart';

class CertificateDetailScreen extends StatefulWidget {
  final CertificateRecord certificate;
  final bool readOnly;

  const CertificateDetailScreen({
    super.key,
    required this.certificate,
    this.readOnly = false,
  });

  @override
  State<CertificateDetailScreen> createState() =>
      _CertificateDetailScreenState();
}

class _CertificateDetailScreenState extends State<CertificateDetailScreen> {
  late CertificateRecord _cert;

  late final TextEditingController _titleController;

  late bool _isCritical;
  DateTime? _expiry;
  bool _noExpiry = false;

  bool _saving = false;

  bool get _isPending => _cert.status == CertificateStatus.pendingVerification;

  bool get _canEditPending => !_saving && !widget.readOnly && _isPending;

  @override
  void initState() {
    super.initState();
    _cert = widget.certificate;

    _titleController = TextEditingController(text: _cert.title);

    _isCritical = _cert.isCritical;
    _expiry = _cert.expiryDate;
    _noExpiry = _cert.expiryDate == null;
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  Future<void> _pickExpiry() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _expiry ?? now.add(const Duration(days: 180)),
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 15),
    );
    if (picked == null) return;
    setState(() {
      _expiry = picked;
      _noExpiry = false;
    });
  }

  void _saveEditsToRepo() {
    if (!_canEditPending) return;

    final title = _titleController.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Title is required.")));
      return;
    }

    if (!_noExpiry && _expiry == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Select an expiry date or choose No expiry."),
        ),
      );
      return;
    }

    final updated = CertificateRecord(
      id: _cert.id,
      category: _cert.category,
      department: _cert.department,
      ownerUserName: _cert.ownerUserName,
      title: title,
      expiryDate: _noExpiry ? null : _expiry,
      status: CertificateStatus.pendingVerification,
      isCritical: _isCritical,
      verifiedBy: _cert.verifiedBy,
      verifiedAt: _cert.verifiedAt,
      scannedPdfBytes: _cert.scannedPdfBytes,
      scannedExtractedText: _cert.scannedExtractedText,
    );

    final ok = CertificatesRepo.instance.updatePendingCertificate(updated);
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Could not save edits (not pending or missing)."),
        ),
      );
      return;
    }

    setState(() => _cert = updated);

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text("Edits saved.")));
  }

  Future<void> _printPdf() async {
    final bytes = _cert.scannedPdfBytes;
    if (bytes == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("No scanned PDF to print.")));
      return;
    }

    setState(() => _saving = true);
    try {
      await Printing.layoutPdf(onLayout: (_) async => bytes);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _saveToShipServerPlaceholder() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          "Ship server not configured yet. Saving will be added later.",
        ),
      ),
    );
  }

  Future<void> _approve() async {
    if (widget.readOnly) return;
    if (!_isPending) return;

    final title = _titleController.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Title is required before approving.")),
      );
      return;
    }

    if (!_noExpiry && _expiry == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Select an expiry date or choose No expiry."),
        ),
      );
      return;
    }

    // NOTE:
    // Right now we ONLY verify in repo. Repo persistence of edits (title/expiry/critical)
    // will be implemented next (repo update method).
    setState(() => _saving = true);

    try {
      // Persist any current edits before verifying
      _saveEditsToRepo();
      await CertificatesSettingsStore.instance.loadOnce();

      final user = CurrentUser.instance;

      final CertificateApprovedRole roleStamp = user.isCaptain
          ? CertificateApprovedRole.captain
          : CertificateApprovedRole.firstOfficer;

      await CertificatesRepo.instance.verifyCertificate(
        certificateId: _cert.id,
        verifiedBy: user.displayName,
        approvedRole: roleStamp,
      );

      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Approve failed: $e")));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final expiryText = _noExpiry
        ? "No expiry / lifetime"
        : (_expiry == null
              ? "Not selected"
              : _expiry!.toLocal().toString().split(' ').first);

    return Scaffold(
      appBar: AppBar(title: const Text("Certificate details")),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // -----------------------------
          // Editable card (pending only)
          // -----------------------------
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _isPending ? "Pending review (editable)" : "Details",
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                      if (_saving)
                        const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  TextField(
                    controller: _titleController,
                    enabled: _canEditPending,
                    decoration: const InputDecoration(
                      labelText: "Title",
                      border: OutlineInputBorder(),
                    ),
                  ),

                  const SizedBox(height: 12),

                  SwitchListTile(
                    value: _isCritical,
                    onChanged: _canEditPending
                        ? (v) => setState(() => _isCritical = v)
                        : null,
                    title: const Text("Critical"),
                    subtitle: const Text(
                      "Critical certificates are higher priority",
                    ),
                  ),

                  const SizedBox(height: 8),

                  SwitchListTile(
                    value: _noExpiry,
                    onChanged: _canEditPending
                        ? (v) => setState(() {
                            _noExpiry = v;
                            if (v) _expiry = null;
                          })
                        : null,
                    title: const Text("No expiry / lifetime"),
                  ),

                  if (!_noExpiry) ...[
                    Card(
                      child: ListTile(
                        leading: const Icon(Icons.event),
                        title: const Text("Expiry date"),
                        subtitle: Text(expiryText),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: _canEditPending ? _pickExpiry : null,
                      ),
                    ),
                  ],

                  if (_isPending && !widget.readOnly) ...[
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: _canEditPending ? _saveEditsToRepo : null,
                      icon: const Icon(Icons.save),
                      label: const Text("Save edits"),
                    ),
                    const SizedBox(height: 8),
                    ElevatedButton.icon(
                      onPressed: _saving
                          ? null
                          : () async {
                              final user = CurrentUser.instance;

                              if (user.isFirstOfficer) {
                                await CertificatesSettingsStore.instance
                                    .loadOnce();
                                if (!CertificatesSettingsStore
                                    .instance
                                    .allowFoApprove) {
                                  if (!mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        "First Officer approval is disabled by the Captain.",
                                      ),
                                    ),
                                  );
                                  return;
                                }
                              }

                              await _approve();
                            },
                      icon: const Icon(Icons.verified),
                      label: const Text("Approve & activate notifications"),
                    ),
                  ],
                ],
              ),
            ),
          ),

          const SizedBox(height: 12),

          // -----------------------------
          // Read-only info tiles
          // -----------------------------
          _InfoTile(
            label: "Category",
            value: _cert.category.name.toUpperCase(),
          ),
          _InfoTile(
            label: "Status",
            value: _statusText(_cert.status),
            color: _statusColor(_cert.status),
          ),
          _InfoTile(label: "Approved by", value: _approvedByText()),
          _InfoTile(label: "Expiry date", value: expiryText),

          const SizedBox(height: 16),
          const Divider(),

          const SizedBox(height: 8),
          const Text(
            "Documents",
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),

          if (_cert.scannedPdfBytes != null ||
              _cert.scannedExtractedText != null)
            Card(
              child: ListTile(
                leading: const Icon(Icons.picture_as_pdf),
                title: const Text("Scanned certificate (not saved)"),
                subtitle: Text(
                  [
                    if (_cert.scannedPdfBytes != null) "PDF ready",
                    if (_cert.scannedExtractedText != null)
                      "Extracted text: ${_cert.scannedExtractedText!.length} chars",
                  ].join(" • "),
                ),
              ),
            ),

          if (_cert.scannedPdfBytes != null) ...[
            const SizedBox(height: 8),

            // View in-app (with print/share options)
            ElevatedButton.icon(
              onPressed: _saving
                  ? null
                  : () {
                      final bytes = _cert.scannedPdfBytes;
                      if (bytes == null) return;

                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => CertificatePdfViewerScreen(
                            pdfBytes: bytes,
                            fileName: "Certificate - ${_cert.title}.pdf",
                          ),
                        ),
                      );
                    },
              icon: const Icon(Icons.picture_as_pdf),
              label: const Text("View scanned PDF"),
            ),

            const SizedBox(height: 8),

            // Keep your existing print button too (optional but handy)
            OutlinedButton.icon(
              onPressed: _saving ? null : _printPdf,
              icon: const Icon(Icons.print),
              label: const Text("Print scanned PDF"),
            ),

            const SizedBox(height: 8),

            OutlinedButton.icon(
              onPressed: _saveToShipServerPlaceholder,
              icon: const Icon(Icons.cloud_upload),
              label: const Text("Save to ship server (coming soon)"),
            ),
          ],

          const SizedBox(height: 12),

          Card(
            child: ListTile(
              leading: const Icon(Icons.description),
              title: const Text("Certificate document"),
              subtitle: Text(
                widget.readOnly
                    ? "View-only"
                    : "Tap to view (upload/replace later)",
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                final bytes = _cert.scannedPdfBytes;

                if (bytes == null) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text("No PDF attached to this certificate yet."),
                    ),
                  );
                  return;
                }

                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => CertificatePdfViewerScreen(
                      pdfBytes: bytes,
                      fileName: "Certificate - ${_cert.title}.pdf",
                    ),
                  ),
                );
              },
            ),
          ),

          if (widget.readOnly)
            const Padding(
              padding: EdgeInsets.only(top: 16),
              child: Card(
                child: ListTile(
                  leading: Icon(Icons.visibility),
                  title: Text("Read-only"),
                  subtitle: Text(
                    "You can view certificate details but cannot modify them.",
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  String _approvedByText() {
    if (_cert.verifiedAt == null) return "Not approved yet";

    final role = _cert.approvedRole == CertificateApprovedRole.captain
        ? "Captain"
        : (_cert.approvedRole == CertificateApprovedRole.firstOfficer
              ? "First Officer"
              : "Unknown");

    final by = (_cert.verifiedBy ?? "").trim();
    final date = _cert.verifiedAt!.toLocal().toString().split(' ').first;

    if (by.isEmpty) return "$role • $date";
    return "$role • $by • $date";
  }

  String _statusText(CertificateStatus status) {
    switch (status) {
      case CertificateStatus.pendingVerification:
        return "PENDING VERIFICATION";
      case CertificateStatus.valid:
        return "VALID";
      case CertificateStatus.expiring:
        return "EXPIRING";
      case CertificateStatus.expired:
        return "EXPIRED";
      case CertificateStatus.archived:
        return "ARCHIVED";
    }
  }

  Color _statusColor(CertificateStatus status) {
    switch (status) {
      case CertificateStatus.pendingVerification:
        return Colors.blueGrey;
      case CertificateStatus.valid:
        return Colors.green;
      case CertificateStatus.expiring:
        return Colors.orange;
      case CertificateStatus.expired:
        return Colors.red;
      case CertificateStatus.archived:
        return Colors.grey;
    }
  }
}

class _InfoTile extends StatelessWidget {
  final String label;
  final String value;
  final Color? color;

  const _InfoTile({required this.label, required this.value, this.color});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        title: Text(label),
        subtitle: Text(
          value,
          style: TextStyle(fontWeight: FontWeight.w600, color: color),
        ),
      ),
    );
  }
}
