// lib/modules/certificates/certificate_scan_screen.dart

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

// IMPORTANT:
// The document_scanner package entrypoint file name varies by package version.
// If your IDE says this import doesn't exist, do Step 2.2 below.
import 'package:document_scanner/document_scanner.dart';

class CertificateScanScreen extends StatefulWidget {
  const CertificateScanScreen({super.key});

  @override
  State<CertificateScanScreen> createState() => _CertificateScanScreenState();
}

class _CertificateScanScreenState extends State<CertificateScanScreen> {
  bool _busy = false;
  String? _status;

  Uint8List? _pdfBytes;
  String? _extractedText;
  DateTime? _extractedExpiry;
  String? _suggestedTitle;
  String? _extractedPassportNumber;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Scan certificate")),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_status != null) ...[
            Text(_status!, style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 12),
          ],

          if (_pdfBytes == null) ...[
            ElevatedButton.icon(
              onPressed: _busy ? null : _startScan,
              icon: const Icon(Icons.document_scanner),
              label: Text(_busy ? "Scanning..." : "Start scan"),
            ),
            const SizedBox(height: 12),
            const Text(
              "This will scan a certificate, generate a PDF, and allow printing.\n"
              "Nothing is saved yet (saving will be added later).",
            ),
          ] else ...[
            Card(
              child: ListTile(
                leading: const Icon(Icons.picture_as_pdf),
                title: const Text("PDF generated"),
                subtitle: Text(
                  [
                    if (_suggestedTitle != null) "Title: $_suggestedTitle",
                    if (_extractedExpiry != null)
                      "Expiry: ${_extractedExpiry!.toIso8601String().split('T').first}",
                    if (_extractedPassportNumber != null &&
                        _extractedPassportNumber!.trim().isNotEmpty)
                      "Passport: $_extractedPassportNumber",
                    if (_extractedText != null)
                      "Text extracted: ${_extractedText!.length} chars",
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
              onPressed: _busy
                  ? null
                  : () {
                      Navigator.pop(context, {
                        "pdfBytes": _pdfBytes,
                        "suggestedTitle": _suggestedTitle,
                        "extractedExpiry": _extractedExpiry?.toIso8601String(),
                        "extractedText": _extractedText,
                        "extractedPassportNumber": _extractedPassportNumber,
                      });
                    },
              icon: const Icon(Icons.check),
              label: const Text("Use this scan"),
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
              child: const Text("Scan again"),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _startScan() async {
    setState(() {
      _busy = true;
      _status = "Opening scanner…";
    });

    try {
      bool scanned = false;

      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (scanContext) => Scaffold(
            appBar: AppBar(
              title: const Text("Scan document"),
              leading: IconButton(
                icon: const Icon(Icons.arrow_back),
                tooltip: "Cancel",
                onPressed: () {
                  Navigator.of(scanContext).pop(); // ✅ back/cancel
                },
              ),
            ),
            body: DocumentScanner(
              onDocumentScanned: (doc) async {
                scanned = true;

                // Close scanner UI first
                Navigator.of(scanContext).pop();

                setState(() {
                  _status = "Processing scan…";
                });

                final images = await _docToImageBytes(doc);

                if (images.isEmpty) {
                  if (!mounted) return;
                  setState(() {
                    _status = "No images returned from scanner.";
                    _busy = false;
                  });
                  return;
                }

                final pdfBytes = await _buildPdfFromImages(images);
                final ocr = await _ocrFirstPage(images.first);

                if (!mounted) return;
                setState(() {
                  _pdfBytes = pdfBytes;
                  _extractedText = ocr.text;
                  _extractedExpiry = ocr.expiry;
                  _suggestedTitle = ocr.title;
                  _extractedPassportNumber = ocr.passportNumber;
                  _status = "Done.";
                  _busy = false;
                });
              },
            ),
          ),
        ),
      );

      // If user backed out before scanning, reset state
      if (!mounted) return;
      if (!scanned && _pdfBytes == null) {
        setState(() {
          _busy = false;
          _status = "Scan cancelled.";
        });
      }
    } catch (e) {
      setState(() {
        _status = "Scan failed: $e";
        _busy = false;
      });
    }
  }

  Future<void> _printPdf() async {
    final bytes = _pdfBytes;
    if (bytes == null) return;

    setState(() {
      _busy = true;
      _status = "Opening print dialog…";
    });

    try {
      await Printing.layoutPdf(onLayout: (_) async => bytes);
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _status = "Done.";
        });
      }
    }
  }

  // ---------------------------
  // Helpers
  // ---------------------------

  Future<List<Uint8List>> _docToImageBytes(dynamic doc) async {
    try {
      if (doc is List<Uint8List>) return doc;
      if (doc is Uint8List) return [doc];

      if (doc is List<File>) {
        final out = <Uint8List>[];
        for (final f in doc) {
          out.add(await f.readAsBytes());
        }
        return out;
      }

      if (doc is File) return [await doc.readAsBytes()];

      if (doc is String) {
        final f = File(doc);
        if (await f.exists()) return [await f.readAsBytes()];
      }

      if (doc is List<String>) {
        final out = <Uint8List>[];
        for (final p in doc) {
          final f = File(p);
          if (await f.exists()) out.add(await f.readAsBytes());
        }
        return out;
      }

      if (doc is Map) {
        final v = doc["images"] ?? doc["imagePaths"] ?? doc["paths"];
        if (v is List<Uint8List>) return v;
        if (v is List<String>) {
          final out = <Uint8List>[];
          for (final p in v) {
            final f = File(p);
            if (await f.exists()) out.add(await f.readAsBytes());
          }
          return out;
        }
      }
    } catch (_) {
      // fall through
    }

    setState(() {
      _status =
          "Scanner returned unsupported type: ${doc.runtimeType}\nValue: $doc";
    });
    return const <Uint8List>[];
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

  Future<_OcrResult> _ocrFirstPage(Uint8List firstImageBytes) async {
    final dir = await getTemporaryDirectory();
    final file = File(
      "${dir.path}/cert_scan_${DateTime.now().millisecondsSinceEpoch}.jpg",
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

  String? _guessPassportNumberFromText(String text) {
    final normalized = text.toUpperCase();

    final patterns = <RegExp>[
      RegExp(r'PASSPORT\s*(NO|NUMBER)?\s*[:#]?\s*([A-Z0-9]{6,9})'),
      RegExp(r'\bNO\.?\s*([A-Z0-9]{6,9})\b'),
      RegExp(r'\bP<\s*([A-Z0-9]{6,9})'),
      RegExp(r'\b([A-Z]{1,2}[0-9]{6,7})\b'),
    ];

    for (final p in patterns) {
      final m = p.firstMatch(normalized);
      if (m == null) continue;

      final candidate = (m.groupCount >= 2 ? m.group(2) : m.group(1)) ?? "";
      final value = candidate.trim();
      if (value.length >= 6 && value.length <= 9) return value;
    }

    return null;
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
