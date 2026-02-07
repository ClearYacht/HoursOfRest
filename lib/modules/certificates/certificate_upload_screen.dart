import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../core/current_user.dart';
import 'certificates_models.dart';
import 'certificates_repo.dart';
import 'certificate_document_input_screen.dart';
import '../crew_list/crew_list_repo.dart';

class CertificateUploadScreen extends StatefulWidget {
  final bool readOnly;

  const CertificateUploadScreen({super.key, this.readOnly = false});

  @override
  State<CertificateUploadScreen> createState() =>
      _CertificateUploadScreenState();
}

class _CertificateUploadScreenState extends State<CertificateUploadScreen> {
  final _titleController = TextEditingController();

  // Keep ownerController for display / legacy. But we will use a stable crewId.
  final _ownerController = TextEditingController();

  // NEW: stable selected crew id for crew certs
  String? _ownerCrewId;

  final _passportNumberController = TextEditingController();

  CertificateCategory _category = CertificateCategory.crew;
  Department _department = Department.deck;
  CrewCertificateFolder _crewFolder = CrewCertificateFolder.personal;

  DateTime? _expiry;
  bool _noExpiry = false;

  Uint8List? _scannedPdfBytes;
  String? _scannedExtractedText;

  @override
  void initState() {
    super.initState();

    CrewListRepo.instance.ensureSeeded();

    // Default owner to current user for crew certs.
    _ownerController.text = CurrentUser.instance.displayName;

    // Try to resolve a stable crewId immediately (best-effort).
    _ownerCrewId = _resolveOwnerCrewIdFromName(_ownerController.text);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _ownerController.dispose();
    _passportNumberController.dispose();
    super.dispose();
  }

  Future<void> _pickExpiry() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: now.add(const Duration(days: 180)),
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 15),
    );
    if (picked == null) return;
    setState(() => _expiry = picked);
  }

  Future<void> _scanCertificate() async {
    if (widget.readOnly) return;

    final result = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(builder: (_) => const CertificateDocumentInputScreen()),
    );

    if (result == null) return;

    final pdfBytes = result["pdfBytes"];
    final suggestedTitle = result["suggestedTitle"];
    final extractedExpiryIso = result["extractedExpiry"];
    final extractedText = result["extractedText"];
    final extractedPassportNumber = result["extractedPassportNumber"];

    // Store scan artifacts in memory (NOT saved to disk yet)
    setState(() {
      _scannedPdfBytes = pdfBytes is Uint8List ? pdfBytes : null;
      _scannedExtractedText = extractedText is String ? extractedText : null;

      if (suggestedTitle is String && suggestedTitle.trim().isNotEmpty) {
        _titleController.text = suggestedTitle.trim();
      }

      if (extractedExpiryIso is String && extractedExpiryIso.isNotEmpty) {
        final dt = DateTime.tryParse(extractedExpiryIso);
        if (dt != null) {
          _expiry = DateTime(dt.year, dt.month, dt.day);
          _noExpiry = false;
        }
      }
    });

    // Auto-fill passport number ONLY if:
    // - we're in Passport folder
    // - user hasn't typed one
    // - scan screen returned an extracted passport number
    if (_crewFolder == CrewCertificateFolder.passport &&
        _passportNumberController.text.trim().isEmpty &&
        extractedPassportNumber is String &&
        extractedPassportNumber.trim().isNotEmpty) {
      setState(
        () => _passportNumberController.text = extractedPassportNumber.trim(),
      );
    }

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text("Scan imported. PDF ready to print.")),
    );
  }

  String? _resolveOwnerCrewIdFromName(String ownerName) {
    final name = ownerName.trim();
    if (name.isEmpty) return null;

    final crew = CrewListRepo.instance.getAll(includeInactive: true);

    // Exact match first
    final exact = crew.where((c) => c.fullName.trim() == name).toList();
    if (exact.isNotEmpty) return exact.first.id;

    // Case-insensitive match fallback
    final lower = name.toLowerCase();
    final ci = crew
        .where((c) => c.fullName.trim().toLowerCase() == lower)
        .toList();
    if (ci.isNotEmpty) return ci.first.id;

    return null;
  }

  void _submit() {
    if (widget.readOnly) return;

    final title = _titleController.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Title is required.")));
      return;
    }

    if (_scannedPdfBytes == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Please scan the certificate first (PDF + OCR)."),
        ),
      );
      return;
    }

    final user = CurrentUser.instance;

    // Crew certificates require an owner name (who it belongs to)
    String? owner;
    if (_category == CertificateCategory.crew) {
      owner = _ownerController.text.trim();
      // NEW: resolve stable crew id if possible (preferred)
      // If not found, we store null for now (still allowed).
      if (owner.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Crew owner name is required.")),
        );
        return;
      }

      // Enforce: Crew can only upload their own certificates.
      if (user.isCrew && owner != user.displayName) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Crew can only upload their own certificates."),
          ),
        );
        return;
      }
    }

    final String? ownerCrewId = (_category == CertificateCategory.crew)
        ? _ownerCrewId
        : null;

    final String? passportNumber =
        (_category == CertificateCategory.crew &&
            _crewFolder == CrewCertificateFolder.passport)
        ? _passportNumberController.text.trim()
        : null;

    // Expiry logic
    final expiryDate = _noExpiry ? null : _expiry;
    if (!_noExpiry && expiryDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Select an expiry date or choose No expiry."),
        ),
      );
      return;
    }

    // Create pending verification record
    final record = CertificateRecord(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      category: _category,
      department: _department,
      ownerUserName: owner,

      // NEW
      ownerCrewId: ownerCrewId,
      passportNumber: (passportNumber != null && passportNumber.isEmpty)
          ? null
          : passportNumber,

      crewFolder: _crewFolder,
      title: title,
      expiryDate: expiryDate,
      status: CertificateStatus.pendingVerification,
      isCritical: false,
      scannedPdfBytes: _scannedPdfBytes,
      scannedExtractedText: _scannedExtractedText,
    );

    CertificatesRepo.instance.add(record);

    Navigator.pop(context, true);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text("Certificate uploaded (pending verification)."),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = CurrentUser.instance;
    final canUpload = user.canUploadCertificates && !widget.readOnly;

    return Scaffold(
      appBar: AppBar(title: const Text("Upload certificate")),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              leading: const Icon(Icons.add_to_photos),
              title: const Text("Add certificate document"),
              subtitle: const Text("Scan • Camera → PDF • Import existing PDF"),
              onTap: canUpload ? _scanCertificate : null,
            ),
          ),
          ElevatedButton.icon(
            onPressed: canUpload ? _scanCertificate : null,
            icon: const Icon(Icons.document_scanner),
            label: const Text("Scan certificate, upload PDF or Print"),
          ),
          const SizedBox(height: 16),
          const Text("Details", style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),

          TextField(
            controller: _titleController,
            decoration: const InputDecoration(
              labelText: "Certificate title",
              border: OutlineInputBorder(),
            ),
            enabled: canUpload,
          ),
          const SizedBox(height: 12),

          DropdownButtonFormField<CertificateCategory>(
            value: _category,
            items: CertificateCategory.values
                .map(
                  (c) => DropdownMenuItem(
                    value: c,
                    child: Text(c.name.toUpperCase()),
                  ),
                )
                .toList(),
            onChanged: canUpload
                ? (v) {
                    if (v == null) return;
                    setState(() => _category = v);

                    // If crew cert, default owner to current user and default folder.
                    if (v == CertificateCategory.crew) {
                      _ownerController.text = CurrentUser.instance.displayName;
                      _ownerCrewId = _resolveOwnerCrewIdFromName(
                        _ownerController.text,
                      );
                      setState(
                        () => _crewFolder = CrewCertificateFolder.personal,
                      );
                    } else {
                      // Not crew → folder irrelevant, reset it anyway
                      setState(
                        () => _crewFolder = CrewCertificateFolder.personal,
                      );
                    }

                    // Always clear passport number when category changes
                    _passportNumberController.text = "";
                  }
                : null,
            decoration: const InputDecoration(
              labelText: "Category",
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),

          DropdownButtonFormField<Department>(
            value: _department,
            items: Department.values
                .map(
                  (d) => DropdownMenuItem(
                    value: d,
                    child: Text(d.name.toUpperCase()),
                  ),
                )
                .toList(),
            onChanged: canUpload
                ? (v) {
                    if (v == null) return;
                    setState(() => _department = v);
                  }
                : null,
            decoration: const InputDecoration(
              labelText: "Department",
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),

          if (_category == CertificateCategory.crew) ...[
            DropdownButtonFormField<CrewCertificateFolder>(
              value: _crewFolder,
              items: CrewCertificateFolder.values
                  .map(
                    (f) => DropdownMenuItem(
                      value: f,
                      child: Text(switch (f) {
                        CrewCertificateFolder.personal => "PERSONAL",
                        CrewCertificateFolder.passport => "PASSPORT",
                        CrewCertificateFolder.driversLicense =>
                          "DRIVERS LICENSE",
                      }),
                    ),
                  )
                  .toList(),
              onChanged: canUpload
                  ? (v) {
                      if (v == null) return;
                      setState(() => _crewFolder = v);

                      // If leaving passport folder, clear the passport field
                      if (v != CrewCertificateFolder.passport) {
                        _passportNumberController.text = "";
                      }
                    }
                  : null,
              decoration: const InputDecoration(
                labelText: "Crew folder",
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),

            TextField(
              controller: _ownerController,
              decoration: const InputDecoration(
                labelText: "Crew member name (owner)",
                border: OutlineInputBorder(),
              ),
              enabled: canUpload && !user.isCrew, // crew cannot change owner
              onChanged: (v) {
                // Keep stable ID in sync (best-effort)
                _ownerCrewId = _resolveOwnerCrewIdFromName(v);
              },
            ),
            const SizedBox(height: 12),
          ],
          if (_crewFolder == CrewCertificateFolder.passport) ...[
            TextField(
              controller: _passportNumberController,
              decoration: const InputDecoration(
                labelText: "Passport number (optional)",
                border: OutlineInputBorder(),
              ),
              enabled: canUpload && !widget.readOnly,
            ),
            const SizedBox(height: 12),
          ],

          SwitchListTile(
            value: _noExpiry,
            onChanged: canUpload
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
                subtitle: Text(
                  _expiry == null
                      ? "Not selected"
                      : _expiry!.toLocal().toString().split(' ').first,
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: canUpload ? _pickExpiry : null,
              ),
            ),
          ],

          const SizedBox(height: 16),

          if (!canUpload)
            const Card(
              child: ListTile(
                leading: Icon(Icons.lock),
                title: Text("Upload disabled"),
                subtitle: Text(
                  "You do not have permission to upload certificates.",
                ),
              ),
            ),

          const SizedBox(height: 12),

          ElevatedButton.icon(
            onPressed: canUpload ? _submit : null,
            icon: const Icon(Icons.upload),
            label: const Text("Upload (Pending verification)"),
          ),
        ],
      ),
    );
  }
}
