// lib/screens/assets/signature_settings_screen.dart

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../core/current_user.dart';
import '../../core/signatures/signature_repo.dart';
import 'signature_capture_screen.dart';
import 'package:file_picker/file_picker.dart';

class SignatureSettingsScreen extends StatefulWidget {
  const SignatureSettingsScreen({super.key});

  @override
  State<SignatureSettingsScreen> createState() =>
      _SignatureSettingsScreenState();
}

class _SignatureSettingsScreenState extends State<SignatureSettingsScreen> {
  @override
  void initState() {
    super.initState();
    SignatureRepo.instance
        .loadForCurrentUser(); // per-user, safe to call repeatedly
  }

  final TextEditingController _typedNameCtrl = TextEditingController();
  bool _loadedTypedName = false;

  @override
  void dispose() {
    _typedNameCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickSignature() async {
    try {
      final res = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ["png", "jpg", "jpeg"],
        allowMultiple: false,
        withData: false,
      );

      if (!mounted) return;
      if (res == null || res.files.isEmpty) return;

      final path = res.files.single.path;
      if (path == null || path.trim().isEmpty) return;

      await SignatureRepo.instance.setSignatureFromPickedFile(path);

      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Signature updated")));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Pick failed: $e")));
    }
  }

  Widget _previewBox(String? path, {required VoidCallback onTap}) {
    final p = (path ?? "").trim();
    final ok = p.isNotEmpty && File(p).existsSync();

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          height: 120,
          width: double.infinity,
          decoration: BoxDecoration(
            color: const Color(0xFFECF1F6),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.black.withOpacity(0.06)),
          ),
          alignment: Alignment.center,
          child: ok
              ? ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Image.file(
                    File(p),
                    fit: BoxFit.contain,
                    width: double.infinity,
                    height: double.infinity,
                  ),
                )
              : Text(
                  "No signature set",
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: Colors.black.withOpacity(0.55),
                  ),
                ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = CurrentUser.instance;

    return Scaffold(
      appBar: AppBar(title: const Text("Signature")),
      body: AnimatedBuilder(
        animation: SignatureRepo.instance,
        builder: (context, _) {
          final sigPath = SignatureRepo.instance.path;

          final typedName = SignatureRepo.instance.typedName ?? "";

          if (!_loadedTypedName) {
            _typedNameCtrl.text = typedName;
            _loadedTypedName = true;
          }

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                "Signature for ${(SignatureRepo.instance.typedName ?? user.displayName).trim()}",
                style: const TextStyle(fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 6),
              Text(
                "Saved only on this device. Used for PDF signing sections.",
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: Colors.black.withOpacity(0.60),
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 12),
              const SizedBox(height: 12),
              Text(
                "Typed name (shown under signature in PDFs)",
                style: const TextStyle(fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _typedNameCtrl,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  hintText: "e.g. John Smith",
                  border: OutlineInputBorder(),
                ),
                onChanged: (v) async {
                  // save immediately per keystroke (simple + reliable)
                  await SignatureRepo.instance.setTypedNameForCurrentUser(v);
                },
              ),
              _previewBox(
                sigPath,
                onTap: () async {
                  final bytes = await Navigator.of(context).push<Uint8List>(
                    MaterialPageRoute(
                      builder: (_) => const SignatureCaptureScreen(),
                    ),
                  );

                  if (!mounted) return;
                  if (bytes == null || bytes.isEmpty) return;

                  try {
                    await SignatureRepo.instance.setSignatureFromPngBytes(
                      bytes,
                    );
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text("Signature updated")),
                    );
                  } catch (e) {
                    if (!mounted) return;
                    ScaffoldMessenger.of(
                      context,
                    ).showSnackBar(SnackBar(content: Text("Save failed: $e")));
                  }
                },
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      icon: const Icon(Icons.upload_file),
                      label: const Text("Upload signature from file"),
                      onPressed: _pickSignature,
                    ),
                  ),
                  const SizedBox(width: 10),
                  OutlinedButton(
                    onPressed: () async {
                      await SignatureRepo.instance.clearForCurrentUser();
                      if (!mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text("Signature cleared")),
                      );
                    },
                    child: const Text("Clear"),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}
