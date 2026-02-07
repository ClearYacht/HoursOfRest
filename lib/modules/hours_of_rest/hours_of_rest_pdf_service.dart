import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'hours_of_rest_models.dart';

class HoursOfRestPdfService {
  HoursOfRestPdfService._();
  static final HoursOfRestPdfService instance = HoursOfRestPdfService._();

  /// v1: Uses a PNG template (logo/layout baked in) and overlays text.
  /// Next iteration: add configurable coordinates + render the daily table.
  Future<String> buildApprovedPdf({
    required HoursOfRestSubmissionSnapshot snapshot,
    required String templatePngPath,
  }) async {
    final templateBytes = await File(templatePngPath).readAsBytes();
    final bg = pw.MemoryImage(templateBytes);

    final doc = pw.Document();

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        build: (_) {
          return pw.Stack(
            children: [
              pw.Positioned.fill(child: pw.Image(bg, fit: pw.BoxFit.cover)),

              // ---- Basic stamps (placeholder coordinates for now) ----
              pw.Positioned(
                left: 70,
                top: 90,
                child: pw.Text(
                  snapshot.userName,
                  style: const pw.TextStyle(fontSize: 12),
                ),
              ),
              pw.Positioned(
                left: 400,
                top: 90,
                child: pw.Text(
                  "${snapshot.month.month.toString().padLeft(2, '0')}/${snapshot.month.year}",
                  style: const pw.TextStyle(fontSize: 12),
                ),
              ),
              pw.Positioned(
                left: 70,
                top: 110,
                child: pw.Text(
                  "Captain: ${snapshot.captainNameStamp}",
                  style: const pw.TextStyle(fontSize: 10),
                ),
              ),
              pw.Positioned(
                left: 400,
                top: 110,
                child: pw.Text(
                  "Approved: ${snapshot.decisionAt.toLocal()}",
                  style: const pw.TextStyle(fontSize: 8),
                ),
              ),

              // TODO (next pass): draw daily work/rest table from snapshot.workPeriods
            ],
          );
        },
      ),
    );

    final bytes = await doc.save();
    return _savePdf(bytes, snapshot);
  }

  Future<String> _savePdf(
    Uint8List bytes,
    HoursOfRestSubmissionSnapshot snapshot,
  ) async {
    final dir = await getApplicationDocumentsDirectory();
    final safeUser = snapshot.userName.replaceAll(
      RegExp(r'[^a-zA-Z0-9_-]'),
      "_",
    );
    final fileName =
        "hor_${safeUser}_${snapshot.month.year}_${snapshot.month.month.toString().padLeft(2, '0')}.pdf";
    final outPath = p.join(dir.path, fileName);

    final out = File(outPath);
    await out.writeAsBytes(bytes, flush: true);
    return outPath;
  }
}
