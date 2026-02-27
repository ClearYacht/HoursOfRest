// lib/modules/visitors/screens/visitors_arrival_scan_screen.dart

import 'dart:io';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../visitors_repo.dart';

class VisitorsArrivalScanScreen extends StatefulWidget {
  final String visitorId;

  const VisitorsArrivalScanScreen({super.key, required this.visitorId});

  @override
  State<VisitorsArrivalScanScreen> createState() =>
      _VisitorsArrivalScanScreenState();
}

class _VisitorsArrivalScanScreenState extends State<VisitorsArrivalScanScreen> {
  final _docNumber = TextEditingController();
  final _nationality = TextEditingController();

  File? _image;
  String? _savedIdImagePath;
  bool _busy = false;

  @override
  void dispose() {
    _docNumber.dispose();
    _nationality.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final v = VisitorsRepo.instance.byId(widget.visitorId);

    if (v == null) {
      return Stack(
        children: [
          _kioskBackground(),
          Scaffold(
            backgroundColor: Colors.transparent,
            appBar: AppBar(
              backgroundColor: Colors.transparent,
              elevation: 0,
              title: const Text("Visitor arrival"),
            ),
            body: const Center(
              child: Text(
                "Visitor not found.",
                style: TextStyle(color: Colors.white70),
              ),
            ),
          ),
        ],
      );
    }

    return Stack(
      children: [
        _kioskBackground(),
        Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            centerTitle: true,
            title: Text(
              "Arrival: ${v.fullName}",
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
              children: [
                _glassPanel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      Text(
                        "Scan ID (optional for now)",
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                      SizedBox(height: 6),
                      Text(
                        "Take a photo of an ID. We'll try to extract the document number automatically.",
                        style: TextStyle(color: Colors.white70, height: 1.3),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 54,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: BorderSide(color: Colors.white.withOpacity(0.22)),
                      backgroundColor: Colors.white.withOpacity(0.06),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: _busy ? null : _takePhotoAndReadText,
                    icon: const Icon(Icons.document_scanner),
                    label: Text(_busy ? "Scanning..." : "Scan ID (camera)"),
                  ),
                ),
                const SizedBox(height: 12),
                if (_image != null)
                  _glassPanel(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Image.file(
                        _image!,
                        height: 220,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
                _glassPanel(
                  child: Column(
                    children: [
                      _kioskTextField(
                        controller: _docNumber,
                        label: "Document number",
                      ),
                      const SizedBox(height: 10),
                      _kioskTextField(
                        controller: _nationality,
                        label: "Nationality",
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 54,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white.withOpacity(0.14),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: () {
                      VisitorsRepo.instance.markArrived(
                        id: widget.visitorId,
                        documentNumber: _docNumber.text.trim().isEmpty
                            ? null
                            : _docNumber.text.trim(),
                        nationality: _nationality.text.trim().isEmpty
                            ? null
                            : _nationality.text.trim(),
                        idImagePath: _savedIdImagePath, // ✅ new
                      );
                      Navigator.of(context).pop(true);
                    },
                    child: const Text(
                      "Confirm arrival (add to kiosk)",
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ---------- Kiosk styling helpers ----------

  Widget _kioskBackground() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1A2A44), Color(0xFF223A5A), Color(0xFF14243A)],
        ),
      ),
    );
  }

  Widget _glassPanel({required Widget child}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.08),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withOpacity(0.12)),
          ),
          padding: const EdgeInsets.all(12),
          child: child,
        ),
      ),
    );
  }

  Widget _kioskTextField({
    required TextEditingController controller,
    required String label,
  }) {
    return TextField(
      controller: controller,
      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: Colors.white.withOpacity(0.70)),
        filled: true,
        fillColor: Colors.white.withOpacity(0.06),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: Colors.white.withOpacity(0.18)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: Colors.white.withOpacity(0.32)),
        ),
      ),
    );
  }

  // ---------- Scan logic ----------

  Future<void> _takePhotoAndReadText() async {
    setState(() => _busy = true);
    try {
      final picker = ImagePicker();
      final x = await picker.pickImage(
        source: ImageSource.camera,
        imageQuality: 85,
      );
      if (x == null) return;

      final file = File(x.path);

      // ✅ Persist into app Documents so we can view it later
      final docs = await getApplicationDocumentsDirectory();
      final idsDir = Directory(p.join(docs.path, 'visitor_ids'));
      if (!idsDir.existsSync()) {
        idsDir.createSync(recursive: true);
      }

      final destPath = p.join(
        idsDir.path,
        '${widget.visitorId}_${DateTime.now().millisecondsSinceEpoch}.jpg',
      );

      final saved = await file.copy(destPath);

      setState(() {
        _image = saved;
        _savedIdImagePath = saved.path;
      });

      // OCR
      final input = InputImage.fromFile(saved);
      final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
      final result = await recognizer.processImage(input);
      await recognizer.close();

      final text = result.text;

      final doc = _guessDocNumber(text);
      if (doc != null && _docNumber.text.trim().isEmpty) {
        _docNumber.text = doc;
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String? _guessDocNumber(String text) {
    final tokens = text
        .replaceAll('\n', ' ')
        .split(RegExp(r'\s+'))
        .map((t) => t.trim())
        .where((t) => t.length >= 6)
        .toList();

    for (final t in tokens) {
      final cleaned = t.replaceAll(RegExp(r'[^A-Za-z0-9]'), '');
      final hasDigit = cleaned.contains(RegExp(r'\d'));
      if (cleaned.length >= 6 && hasDigit) return cleaned;
    }
    return null;
  }
}
