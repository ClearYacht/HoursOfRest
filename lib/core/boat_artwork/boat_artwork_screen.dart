import 'dart:io';

import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';

import '../../core/current_user.dart';
import 'boat_artwork_repo.dart';

class BoatArtworkScreen extends StatefulWidget {
  const BoatArtworkScreen({super.key});

  @override
  State<BoatArtworkScreen> createState() => _BoatArtworkScreenState();
}

class _BoatArtworkScreenState extends State<BoatArtworkScreen> {
  @override
  void initState() {
    super.initState();
    BoatArtworkRepo.instance.load(); // safe to call repeatedly
  }

  Future<void> _pickImage({
    required String title,
    required Future<void> Function(String? path) onPicked,
  }) async {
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

      await onPicked(path);

      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("$title updated")));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Pick failed: $e")));
    }
  }

  Widget _previewBox(String? path) {
    final p = (path ?? "").trim();
    final ok = p.isNotEmpty && File(p).existsSync();

    return Container(
      height: 86,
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
              "Not set",
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: Colors.black.withOpacity(0.55),
              ),
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final repo = BoatArtworkRepo.instance;

    final user = CurrentUser.instance;
    final canEdit = user.isCaptain || user.isFirstOfficer;

    return Scaffold(
      appBar: AppBar(title: const Text("Boat Artwork")),
      body: AnimatedBuilder(
        animation: repo,
        builder: (context, _) {
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Text(
                "Used on PDFs (crew list, hours of rest, etc.)",
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              if (!canEdit) ...[
                const SizedBox(height: 8),
                Text(
                  "Only Captain / First Officer can edit boat artwork.",
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: Colors.black.withOpacity(0.60),
                    fontSize: 12,
                  ),
                ),
              ],
              const SizedBox(height: 14),

              // ----------------------------
              // Logo
              // ----------------------------
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        "Boat logo",
                        style: TextStyle(fontWeight: FontWeight.w900),
                      ),
                      const SizedBox(height: 8),
                      _previewBox(repo.logoPath),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              icon: const Icon(Icons.upload_file),
                              label: const Text("Upload logo"),
                              onPressed: canEdit
                                  ? () => _pickImage(
                                      title: "Logo",
                                      onPicked: repo.setLogoPath,
                                    )
                                  : null,
                            ),
                          ),
                          const SizedBox(width: 10),
                          OutlinedButton(
                            onPressed: canEdit
                                ? () async {
                                    await repo.setLogoPath(null);
                                    if (!mounted) return;
                                  }
                                : null,
                            child: const Text("Clear"),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 12),

              // ----------------------------
              // Name artwork
              // ----------------------------
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        "Boat name artwork",
                        style: TextStyle(fontWeight: FontWeight.w900),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        "Optional. Upload the stylised boat-name image you want shown on PDFs.",
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: Colors.black.withOpacity(0.60),
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _previewBox(repo.nameArtworkPath),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              icon: const Icon(Icons.upload_file),
                              label: const Text("Upload name artwork"),
                              onPressed: canEdit
                                  ? () => _pickImage(
                                      title: "Name artwork",
                                      onPicked: repo.setNameArtworkPath,
                                    )
                                  : null,
                            ),
                          ),
                          const SizedBox(width: 10),
                          OutlinedButton(
                            onPressed: canEdit
                                ? () async {
                                    await repo.setNameArtworkPath(null);
                                    if (!mounted) return;
                                    setState(() {});
                                  }
                                : null,
                            child: const Text("Clear"),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
