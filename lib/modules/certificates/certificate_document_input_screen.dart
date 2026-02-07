import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import 'certificate_scan_screen.dart';

class CertificateDocumentInputScreen extends StatefulWidget {
  const CertificateDocumentInputScreen({super.key});

  @override
  State<CertificateDocumentInputScreen> createState() =>
      _CertificateDocumentInputScreenState();
}

class _CertificateDocumentInputScreenState
    extends State<CertificateDocumentInputScreen> {
  bool _busy = false;
  String? _status;

  String? _guessPassportNumberFromText(String text) {
    final normalized = text.toUpperCase();

    // Try strongest signals first
    final patterns = <RegExp>[
      RegExp(r'PASSPORT\s*(NO|NUMBER)?\s*[:#]?\s*([A-Z0-9]{6,9})'),
      RegExp(r'\bNO\.?\s*([A-Z0-9]{6,9})\b'),
      // MRZ style "P<" often appears on passports
      RegExp(r'\bP<\s*([A-Z0-9]{6,9})'),
      // Common UK/EU-ish formats like AB1234567 or A1234567
      RegExp(r'\b([A-Z]{1,2}[0-9]{6,7})\b'),
    ];

    for (final p in patterns) {
      final m = p.firstMatch(normalized);
      if (m == null) continue;

      // Prefer group 2 when present (PASSPORT... pattern),
      // otherwise group 1.
      final candidate = (m.groupCount >= 2 ? m.group(2) : m.group(1)) ?? "";
      final value = candidate.trim();

      if (value.length >= 6 && value.length <= 9) {
        return value;
      }
    }

    return null;
  }

  // Returned artifacts
  Uint8List? _pdfBytes;
  String? _extractedText;
  DateTime? _extractedExpiry;
  String? _suggestedTitle;
  String? _extractedPassportNumber;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Add certificate document")),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_status != null) ...[
            Text(_status!, style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
          ],

          if (_pdfBytes == null) ...[
            Card(
              child: ListTile(
                leading: const Icon(Icons.document_scanner),
                title: const Text("Scan (document scanner)"),
                subtitle: const Text("Best for multi-page scanning"),
                onTap: _busy ? null : _scanWithDocumentScanner,
              ),
            ),
            const SizedBox(height: 8),
            Card(
              child: ListTile(
                leading: const Icon(Icons.photo_camera),
                title: const Text("Camera → PDF"),
                subtitle: const Text("Take photo(s) and convert to PDF"),
                onTap: _busy ? null : _captureWithCamera,
              ),
            ),
            const SizedBox(height: 8),
            Card(
              child: ListTile(
                leading: const Icon(Icons.upload_file),
                title: const Text("Import existing PDF"),
                subtitle: const Text("Choose a PDF from Files"),
                onTap: _busy ? null : _importExistingPdf,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              "After importing/scanning, we’ll extract text and try to guess "
              "title + expiry. You can edit everything before approving.",
            ),
          ] else ...[
            Card(
              child: ListTile(
                leading: const Icon(Icons.picture_as_pdf),
                title: const Text("PDF ready"),
                subtitle: Text(
                  [
                    if (_suggestedTitle != null) "Title: $_suggestedTitle",
                    if (_extractedExpiry != null)
                      "Expiry: ${_extractedExpiry!.toLocal().toString().split(' ').first}",
                    if (_extractedPassportNumber != null &&
                        _extractedPassportNumber!.trim().isNotEmpty)
                      "Passport: $_extractedPassportNumber",
                    if (_extractedText != null)
                      "Text: ${_extractedText!.length} chars",
                  ].join("\n"),
                ),
              ),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: _busy ? null : _printPdf,
              icon: const Icon(Icons.print),
              label: const Text("Print PDF"),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _busy ? null : _useThis,
              icon: const Icon(Icons.check),
              label: const Text("Use this document"),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: _busy
                  ? null
                  : () {
                      setState(() {
                        _pdfBytes = null;
                        _extractedText = null;
                        _extractedExpiry = null;
                        _suggestedTitle = null;
                        _extractedPassportNumber = null;
                        _status = null;
                      });
                    },
              child: const Text("Start again"),
            ),
          ],
        ],
      ),
    );
  }

  // --------------------------
  // Option A: Your existing scanner screen
  // --------------------------
  Future<void> _scanWithDocumentScanner() async {
    setState(() {
      _busy = true;
      _status = "Opening scanner…";
    });

    try {
      final result = await Navigator.of(context).push<Map<String, dynamic>>(
        MaterialPageRoute(builder: (_) => const CertificateScanScreen()),
      );

      if (!mounted) return;

      if (result == null) {
        setState(() {
          _busy = false;
          _status = "Scan cancelled.";
        });
        return;
      }

      _applyResult(result);
    } catch (e) {
      setState(() {
        _busy = false;
        _status = "Scan failed: $e";
      });
    }
  }

  // --------------------------
  // Option B: Camera -> PDF
  // --------------------------
  Future<void> _captureWithCamera() async {
    setState(() {
      _busy = true;
      _status = "Opening camera…";
    });

    try {
      final picker = ImagePicker();

      // Take first photo
      final first = await picker.pickImage(source: ImageSource.camera);
      if (first == null) {
        setState(() {
          _busy = false;
          _status = "Camera cancelled.";
        });
        return;
      }

      final images = <Uint8List>[await File(first.path).readAsBytes()];

      // Allow multiple pages
      while (mounted) {
        final addAnother = await showDialog<bool>(
          context: context,
          builder: (_) => AlertDialog(
            title: const Text("Add another page?"),
            content: const Text("Take another photo to add another page?"),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text("No"),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text("Yes"),
              ),
            ],
          ),
        );

        if (addAnother != true) break;

        final next = await picker.pickImage(source: ImageSource.camera);
        if (next == null) break;
        images.add(await File(next.path).readAsBytes());
      }

      setState(() => _status = "Building PDF…");
      final pdfBytes = await _buildPdfFromImages(images);

      setState(() => _status = "Extracting text…");
      final ocr = await _ocrFirstImage(images.first);

      setState(() {
        _pdfBytes = pdfBytes;
        _extractedText = ocr.text;
        _extractedExpiry = ocr.expiry;
        _suggestedTitle = ocr.title;
        _busy = false;
        _status = "Done.";
        _extractedPassportNumber = ocr.passportNumber;
      });
    } catch (e) {
      setState(() {
        _busy = false;
        _status = "Camera import failed: $e";
      });
    }
  }

  // --------------------------
  // Option C: Import existing PDF
  // --------------------------
  Future<void> _importExistingPdf() async {
    setState(() {
      _busy = true;
      _status = "Opening files…";
    });

    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ["pdf"],
        withData: true,
      );

      if (result == null || result.files.isEmpty) {
        setState(() {
          _busy = false;
          _status = "Import cancelled.";
        });
        return;
      }

      final bytes = result.files.single.bytes;
      if (bytes == null || bytes.isEmpty) {
        setState(() {
          _busy = false;
          _status = "Could not read PDF bytes.";
        });
        return;
      }

      setState(() => _status = "Rendering first page for OCR…");

      // Render first page to an image using printing
      final stream = Printing.raster(bytes, pages: const [0], dpi: 200);
      final rasterList = await stream.toList();
      if (rasterList.isEmpty) {
        setState(() {
          _busy = false;
          _status = "Could not render PDF for OCR (page 1).";
        });
        return;
      }

      final imageBytes = await rasterList.first.toPng();

      setState(() => _status = "Extracting text…");
      final ocr = await _ocrFirstImage(imageBytes);

      setState(() {
        _pdfBytes = bytes;
        _extractedText = ocr.text;
        _extractedExpiry = ocr.expiry;
        _suggestedTitle = ocr.title;
        _busy = false;
        _status = "Done.";
        _extractedPassportNumber = ocr.passportNumber;
      });
    } catch (e) {
      setState(() {
        _busy = false;
        _status = "PDF import failed: $e";
      });
    }
  }

  void _applyResult(Map<String, dynamic> result) {
    final pdfBytes = result["pdfBytes"];
    final suggestedTitle = result["suggestedTitle"];
    final extractedExpiryIso = result["extractedExpiry"];
    final extractedText = result["extractedText"];
    final extractedPassportNumber = result["extractedPassportNumber"];

    setState(() {
      _pdfBytes = pdfBytes is Uint8List ? pdfBytes : null;
      _extractedText = extractedText is String ? extractedText : null;

      if (suggestedTitle is String && suggestedTitle.trim().isNotEmpty) {
        _suggestedTitle = suggestedTitle.trim();
      }

      if (extractedExpiryIso is String && extractedExpiryIso.isNotEmpty) {
        final dt = DateTime.tryParse(extractedExpiryIso);
        if (dt != null) _extractedExpiry = DateTime(dt.year, dt.month, dt.day);
      }

      if (extractedPassportNumber is String &&
          extractedPassportNumber.trim().isNotEmpty) {
        _extractedPassportNumber = extractedPassportNumber.trim();
      } else {
        _extractedPassportNumber = null;
      }

      _busy = false;
      _status = "Done.";
    });
  }

  Future<void> _printPdf() async {
    final bytes = _pdfBytes;
    if (bytes == null) return;

    setState(() => _busy = true);
    try {
      await Printing.layoutPdf(onLayout: (_) async => bytes);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _useThis() {
    Navigator.pop(context, {
      "pdfBytes": _pdfBytes,
      "suggestedTitle": _suggestedTitle,
      "extractedExpiry": _extractedExpiry?.toIso8601String(),
      "extractedText": _extractedText,
      "extractedPassportNumber": _extractedPassportNumber,
    });
  }

  Future<Uint8List> _buildPdfFromImages(List<Uint8List> images) async {
    final pdf = pw.Document();

    for (final bytes in images) {
      final img = pw.MemoryImage(bytes);
      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(18),
          build: (_) => pw.Center(child: pw.Image(img, fit: pw.BoxFit.contain)),
        ),
      );
    }

    return pdf.save();
  }

  Future<_OcrResult> _ocrFirstImage(Uint8List firstImageBytes) async {
    final dir = await getTemporaryDirectory();
    final file = File(
      "${dir.path}/cert_ocr_${DateTime.now().millisecondsSinceEpoch}.png",
    );
    await file.writeAsBytes(firstImageBytes);

    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);

    try {
      final input = InputImage.fromFilePath(file.path);
      final result = await recognizer.processImage(input);

      final text = result.text.trim();
      final title = _guessTitleFromText(text);
      final expiry = _guessExpiryFromText(text);
      final passport = _guessPassportNumberFromText(text);

      return _OcrResult(
        text: text,
        title: title,
        expiry: expiry,
        passportNumber: passport,
      );
    } catch (e) {
      return _OcrResult(
        text: "OCR failed: $e",
        title: null,
        expiry: null,
        passportNumber: null,
      );
    } finally {
      await recognizer.close();
    }
  }

  String? _guessTitleFromText(String text) {
    final lines = text
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();
    if (lines.isEmpty) return null;
    return lines.first.length > 60 ? lines.first.substring(0, 60) : lines.first;
  }

  DateTime? _guessExpiryFromText(String text) {
    final lower = text.toLowerCase();

    final keywords = ["expiry", "expires", "valid until", "valid to"];
    int idx = -1;
    for (final k in keywords) {
      final i = lower.indexOf(k);
      if (i != -1) {
        idx = i;
        break;
      }
    }

    final window = idx == -1
        ? text
        : text.substring(idx, (idx + 200).clamp(0, text.length));

    final re = RegExp(
      r'(\d{4}[-/]\d{1,2}[-/]\d{1,2})|(\d{1,2}[-/]\d{1,2}[-/]\d{2,4})',
    );

    final m = re.firstMatch(window);
    if (m == null) return null;

    final raw = m.group(0) ?? "";
    return _parseLooseDate(raw);
  }

  DateTime? _parseLooseDate(String raw) {
    final iso = RegExp(r'^\d{4}[-/]\d{1,2}[-/]\d{1,2}$');
    if (iso.hasMatch(raw)) {
      final parts = raw.split(RegExp(r'[-/]')).map(int.parse).toList();
      return DateTime(parts[0], parts[1], parts[2]);
    }

    final dmy = raw.split(RegExp(r'[-/]')).toList();
    if (dmy.length == 3) {
      final d = int.tryParse(dmy[0]);
      final m = int.tryParse(dmy[1]);
      var y = int.tryParse(dmy[2]);
      if (d == null || m == null || y == null) return null;
      if (y < 100) y = 2000 + y;
      return DateTime(y, m, d);
    }

    return null;
  }
}

class _OcrResult {
  final String text;
  final String? title;
  final DateTime? expiry;
  final String? passportNumber;

  const _OcrResult({
    required this.text,
    required this.title,
    required this.expiry,
    required this.passportNumber,
  });
}
