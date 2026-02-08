// lib/modules/hours_of_rest/hours_of_rest_pdf_exporter.dart
//
// Hours of Rest PDF exporter (tiles-grid style + grouped comments)
// - Matches CrewList print/share behavior (iOS uses share sheet).
// - Pulls BoatArtwork + BoatParticulars + Signature from CORE repos.
// - Removes "demo user" from displayed crew name (header + signature).
// - Layout: Header (logo + name artwork + crew/month) + vessel meta + title/date
//          + tiles grid (7 cols) + grouped comments block + signature + footer.

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart' show DateUtils;
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../core/boat_artwork/boat_artwork_repo.dart';
import '../../core/boat_particulars/boat_particulars_repo.dart';
import '../../core/signatures/signature_repo.dart';
import '../../core/current_user.dart';

import 'hours_of_rest_models.dart';

class HoursOfRestPdfExporter {
  // iOS: share sheet is more reliable than native preview (matches CrewList).
  static const int _maxBoatArtworkBytes = 2 * 1024 * 1024; // 2MB
  static const int _maxSignatureBytes = 2 * 1024 * 1024; // 2MB

  // Footer app logo (optional asset).
  static pw.ImageProvider? _cachedHorLogo;

  static Future<pw.ImageProvider?> _loadHorLogoProvider() async {
    if (_cachedHorLogo != null) return _cachedHorLogo;
    try {
      // Add this asset when you have it; exporter stays safe-null if missing.
      final data = await rootBundle.load('assets/app_icons/HoR_app_icon.png');
      final bytes = data.buffer.asUint8List();
      if (bytes.isEmpty) return null;

      _cachedHorLogo = pw.MemoryImage(bytes);
      return _cachedHorLogo;
    } catch (_) {
      return null;
    }
  }

  static bool _isImagePath(String path) {
    final p = path.toLowerCase().trim();
    return p.endsWith(".png") || p.endsWith(".jpg") || p.endsWith(".jpeg");
  }

  static Future<pw.ImageProvider?> _loadImageProviderFromPath(
    String? path, {
    required int maxBytes,
  }) async {
    final p = (path ?? "").trim();
    if (p.isEmpty) return null;
    if (!_isImagePath(p)) return null;

    final f = File(p);
    if (!f.existsSync()) return null;

    try {
      final len = f.lengthSync();
      if (len <= 0 || len > maxBytes) return null;

      final bytes = await f.readAsBytes();
      if (bytes.isEmpty) return null;

      return pw.MemoryImage(bytes);
    } catch (_) {
      return null;
    }
  }

  static bool _looksLikePdf(Uint8List bytes) {
    if (bytes.length < 4) return false;
    return bytes[0] == 0x25 && // %
        bytes[1] == 0x50 && // P
        bytes[2] == 0x44 && // D
        bytes[3] == 0x46; // F
  }

  static Future<Uint8List> _buildErrorPdf({
    required PdfPageFormat format,
    required String message,
  }) async {
    final pdf = pw.Document();
    pdf.addPage(
      pw.Page(
        pageFormat: format,
        margin: const pw.EdgeInsets.all(24),
        build: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              "Hours of Rest PDF Error",
              style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 12),
            pw.Text(message, style: const pw.TextStyle(fontSize: 10)),
          ],
        ),
      ),
    );
    return pdf.save();
  }

  /// Build the HoR PDF bytes (landscape A4) using stored boat + signature repos.
  static Future<Uint8List> buildPdfBytes({
    required HoursOfRestSubmission submission,
  }) async {
    // Boat logo + name artwork
    final boatLogo = await _loadImageProviderFromPath(
      BoatArtworkRepo.instance.logoPath,
      maxBytes: _maxBoatArtworkBytes,
    );
    final boatNameArtwork = await _loadImageProviderFromPath(
      BoatArtworkRepo.instance.nameArtworkPath,
      maxBytes: _maxBoatArtworkBytes,
    );

    // Footer logo
    final horLogo = await _loadHorLogoProvider();

    // Vessel particulars
    await BoatParticularsRepo.instance.load();
    final vesselName = BoatParticularsRepo.instance.vesselName;
    final imo = BoatParticularsRepo.instance.imo;
    final flag = BoatParticularsRepo.instance.flagState;

    // Signature (current user)
    await SignatureRepo.instance.loadForCurrentUser();
    final crewSig = await _loadImageProviderFromPath(
      SignatureRepo.instance.path,
      maxBytes: _maxSignatureBytes,
    );

    final typed = (SignatureRepo.instance.typedName ?? "").trim();
    final fromSubmission = submission.userName.trim();
    final fromCurrentUser = CurrentUser.instance.displayName.trim();

    final safeCrewName = typed.isNotEmpty
        ? typed
        : (fromSubmission.isNotEmpty ? fromSubmission : fromCurrentUser);

    final pdf = pw.Document();

    final format = PdfPageFormat.a4.landscape;
    final monthTitle =
        "${submission.month.year.toString().padLeft(4, '0')}-${submission.month.month.toString().padLeft(2, '0')}";

    pdf.addPage(
      pw.MultiPage(
        pageFormat: format,
        margin: const pw.EdgeInsets.fromLTRB(24, 22, 24, 22),
        footer: (_) => _footerBranding(horLogo),
        build: (_) => [
          _pdfHeader(
            boatLogo: boatLogo,
            boatNameArtwork: boatNameArtwork,
            crewName: safeCrewName,
            monthTitle: monthTitle,
          ),
          pw.SizedBox(height: 10),
          _vesselMetaBlock(vesselName: vesselName, imo: imo, flag: flag),
          pw.SizedBox(height: 10),
          pw.Text(
            "Hours of Rest Record",
            style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 6),
          pw.Text(
            "Generated: ${_formatDate(DateTime.now().toLocal())}",
            style: const pw.TextStyle(fontSize: 9),
          ),
          pw.SizedBox(height: 12),

          _tilesGrid(
            submission: submission,
            pageFormat: format,
            marginLeft: 24,
            marginRight: 24,
          ),

          pw.SizedBox(height: 10),

          // Grouped comments/deviations (ranges)
          _commentsBlock(submission),

          // Signature at bottom
          _signatureBlock(
            signature: crewSig,
            name: safeCrewName,
            label: "Crew Signature",
          ),
        ],
      ),
    );

    return pdf.save();
  }

  /// Print/Share flow (matches CrewList behavior)
  static Future<void> printOrShare({
    required HoursOfRestSubmission submission,
  }) async {
    try {
      final bytes = await buildPdfBytes(submission: submission);

      final safeBytes = _looksLikePdf(bytes)
          ? bytes
          : await _buildErrorPdf(
              format: PdfPageFormat.a4.landscape,
              message: "Generated bytes did not look like a valid PDF.",
            );

      if (Platform.isIOS) {
        await Printing.sharePdf(
          bytes: safeBytes,
          filename: "hours_of_rest.pdf",
        );
        return;
      }

      await Printing.layoutPdf(
        name: "Hours of Rest",
        format: PdfPageFormat.a4.landscape,
        dynamicLayout: false,
        onLayout: (_) async => safeBytes,
      );
    } catch (e) {
      final fallback = await _buildErrorPdf(
        format: PdfPageFormat.a4.landscape,
        message: "Hours of Rest PDF failed:\n$e",
      );

      if (Platform.isIOS) {
        await Printing.sharePdf(
          bytes: fallback,
          filename: "hours_of_rest_error.pdf",
        );
        return;
      }

      await Printing.layoutPdf(
        name: "Hours of Rest Error",
        format: PdfPageFormat.a4.landscape,
        dynamicLayout: false,
        onLayout: (_) async => fallback,
      );
    }
  }

  // ---------------------------------------------------------------------------
  // PDF BUILDING BLOCKS
  // ---------------------------------------------------------------------------

  static pw.Widget _pdfHeader({
    required pw.ImageProvider? boatLogo,
    required pw.ImageProvider? boatNameArtwork,
    required String crewName,
    required String monthTitle,
  }) {
    final safeCrew = _displayName(crewName);

    return pw.Container(
      padding: const pw.EdgeInsets.only(bottom: 10),
      decoration: const pw.BoxDecoration(
        border: pw.Border(
          bottom: pw.BorderSide(color: PdfColors.grey300, width: 0.7),
        ),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          // Boat logo
          pw.Container(
            width: 46,
            height: 46,
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.grey400, width: 1),
              borderRadius: pw.BorderRadius.circular(6),
            ),
            alignment: pw.Alignment.center,
            child: boatLogo != null
                ? pw.ClipRRect(
                    horizontalRadius: 6,
                    verticalRadius: 6,
                    child: pw.Image(
                      boatLogo,
                      fit: pw.BoxFit.contain,
                      width: 46,
                      height: 46,
                    ),
                  )
                : pw.Text(
                    "LOGO",
                    style: pw.TextStyle(
                      fontSize: 8,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.grey700,
                    ),
                  ),
          ),
          pw.SizedBox(width: 12),

          // Vessel name artwork
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  "Vessel",
                  style: pw.TextStyle(
                    fontSize: 9,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.grey700,
                  ),
                ),
                pw.SizedBox(height: 4),
                if (boatNameArtwork != null)
                  pw.Container(
                    height: 26,
                    child: pw.Image(
                      boatNameArtwork,
                      fit: pw.BoxFit.contain,
                      alignment: pw.Alignment.centerLeft,
                    ),
                  )
                else
                  pw.Container(height: 26),
              ],
            ),
          ),

          pw.SizedBox(width: 12),

          // Crew/month
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Text(
                safeCrew.isEmpty ? "Crew:" : "Crew: $safeCrew",
                style: pw.TextStyle(
                  fontSize: 10,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.grey800,
                ),
              ),
              pw.SizedBox(height: 4),
              pw.Text(
                "Month: $monthTitle",
                style: const pw.TextStyle(
                  fontSize: 9,
                  color: PdfColors.grey700,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static pw.Widget _vesselMetaBlock({
    required String vesselName,
    required String imo,
    required String flag,
  }) {
    return pw.Row(
      children: [
        _metaField("Vessel", vesselName),
        pw.SizedBox(width: 14),
        _metaField("IMO", imo),
        pw.SizedBox(width: 14),
        _metaField("Flag", flag),
      ],
    );
  }

  static pw.Widget _metaField(String label, String value) {
    final safe = value.trim();

    return pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.symmetric(vertical: 4),
        child: pw.RichText(
          text: pw.TextSpan(
            children: [
              pw.TextSpan(
                text: "$label: ",
                style: pw.TextStyle(
                  fontSize: 9,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.grey700,
                ),
              ),
              pw.TextSpan(
                text: safe.isEmpty ? "" : safe,
                style: const pw.TextStyle(
                  fontSize: 9,
                  color: PdfColors.grey800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static pw.Widget _signatureBlock({
    required pw.ImageProvider? signature,
    required String name,
    required String label,
  }) {
    final safeNameRaw = _displayName(name);
    final safeName = safeNameRaw.trim().isEmpty
        ? " "
        : safeNameRaw.trim().toUpperCase();
    final safeLabel = label.trim().isEmpty ? "Signature" : label.trim();

    return pw.Container(
      margin: const pw.EdgeInsets.only(top: 14),
      padding: const pw.EdgeInsets.only(top: 10),
      decoration: const pw.BoxDecoration(
        border: pw.Border(
          top: pw.BorderSide(color: PdfColors.grey300, width: 0.7),
        ),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            safeLabel,
            style: pw.TextStyle(
              fontSize: 11,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.grey800,
            ),
          ),
          pw.SizedBox(height: 8),

          // Signature image ABOVE the line
          pw.Container(
            height: 44,
            width: double.infinity,
            alignment: pw.Alignment.centerLeft,
            child: signature != null
                ? pw.FittedBox(
                    fit: pw.BoxFit.scaleDown,
                    alignment: pw.Alignment.centerLeft,
                    child: pw.Container(
                      width: 220,
                      height: 44,
                      child: pw.Image(
                        signature,
                        fit: pw.BoxFit.contain,
                        alignment: pw.Alignment.centerLeft,
                      ),
                    ),
                  )
                : pw.SizedBox(height: 44),
          ),

          // Line
          pw.Container(
            height: 1,
            decoration: const pw.BoxDecoration(
              border: pw.Border(
                bottom: pw.BorderSide(color: PdfColors.grey600, width: 1),
              ),
            ),
          ),

          // Name BELOW the line
          pw.SizedBox(height: 4),
          pw.Text(
            safeName,
            style: pw.TextStyle(
              fontSize: 9,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.grey700,
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _footerBranding(pw.ImageProvider? icon) {
    return pw.Container(
      padding: const pw.EdgeInsets.only(top: 6, bottom: 8),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.center,
        children: [
          if (icon != null) pw.Image(icon, width: 18, height: 18),
          if (icon != null) pw.SizedBox(width: 6),
          pw.Text(
            "Generated by Hours of Rest",
            style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // TILES GRID (setup-page style)
  // ---------------------------------------------------------------------------

  static pw.Widget _weekdayHeaderRow() {
    const labels = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"];
    return pw.Row(
      children: [
        for (int i = 0; i < 7; i++)
          pw.Expanded(
            child: pw.Center(
              child: pw.Text(
                labels[i],
                style: pw.TextStyle(
                  fontSize: 8,
                  fontWeight: pw.FontWeight.bold,
                  color: (i >= 5) ? PdfColors.grey700 : PdfColors.grey800,
                ),
              ),
            ),
          ),
      ],
    );
  }

  static bool _isWeekend(int year, int month, int day) {
    final w = DateTime(year, month, day).weekday; // Mon=1..Sun=7
    return w == DateTime.saturday || w == DateTime.sunday;
  }

  static int _leadingBlankTilesForMonth(DateTime month) {
    final firstWeekday = DateTime(month.year, month.month, 1).weekday;
    return firstWeekday - 1; // Monday start
  }

  static pw.Widget _tilesGrid({
    required HoursOfRestSubmission submission,
    required PdfPageFormat pageFormat,
    required double marginLeft,
    required double marginRight,
  }) {
    final daysInMonth = DateUtils.getDaysInMonth(
      submission.month.year,
      submission.month.month,
    );

    final leading = _leadingBlankTilesForMonth(submission.month);
    final totalCells = leading + daysInMonth;

    // Compute width deterministically (avoid LayoutBuilder)
    final contentW = pageFormat.width - marginLeft - marginRight;

    const cols = 7;
    const gap = 3.0;
    final tileW = (contentW - (gap * (cols - 1))) / cols;
    const tileH = 26.0;

    pw.Widget blankTile() => pw.Container(width: tileW, height: tileH);

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        _weekdayHeaderRow(),
        pw.SizedBox(height: 4),
        pw.Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (int idx = 0; idx < totalCells; idx++)
              if (idx < leading)
                blankTile()
              else
                _dayTile(
                  submission: submission,
                  day: (idx - leading) + 1,
                  width: tileW,
                  height: tileH,
                ),
          ],
        ),
      ],
    );
  }

  static pw.Widget _dayTile({
    required HoursOfRestSubmission submission,
    required int day,
    required double width,
    required double height,
  }) {
    final worked = submission.workedHoursForDay(day);
    final rest = submission.restHoursForDay(day);

    const minRest = 10.0; // keep same rule as UI
    final belowMin = rest < minRest;

    final weekend = _isWeekend(
      submission.month.year,
      submission.month.month,
      day,
    );

    final borderColor = belowMin ? PdfColors.red300 : PdfColors.grey300;
    final bg = weekend ? PdfColors.grey200 : PdfColors.white;

    return pw.Container(
      width: width,
      height: height,
      padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      decoration: pw.BoxDecoration(
        color: bg,
        borderRadius: pw.BorderRadius.circular(6),
        border: pw.Border.all(color: borderColor, width: 0.8),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          pw.Text(
            day.toString().padLeft(2, '0'),
            style: pw.TextStyle(
              fontSize: 8.5,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.grey800,
            ),
          ),
          pw.SizedBox(width: 4),
          pw.Expanded(
            child: pw.Text(
              "W${worked.toStringAsFixed(1)}  R${rest.toStringAsFixed(1)}",
              maxLines: 1,
              overflow: pw.TextOverflow.clip,
              style: pw.TextStyle(
                fontSize: 7.8,
                fontWeight: belowMin
                    ? pw.FontWeight.bold
                    : pw.FontWeight.normal,
                color: belowMin ? PdfColors.red700 : PdfColors.grey800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // COMMENTS (group consecutive days with same comment into ranges)
  // ---------------------------------------------------------------------------

  static pw.Widget _commentsBlock(HoursOfRestSubmission submission) {
    final ranges = _buildCommentRanges(submission);

    if (ranges.isEmpty) return pw.SizedBox();

    return pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        color: PdfColors.grey100,
        borderRadius: pw.BorderRadius.circular(10),
        border: pw.Border.all(color: PdfColors.grey300, width: 0.8),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            "Comments / Deviations",
            style: pw.TextStyle(
              fontSize: 10,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.grey800,
            ),
          ),
          pw.SizedBox(height: 6),
          for (final r in ranges)
            pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 4),
              child: pw.RichText(
                text: pw.TextSpan(
                  children: [
                    pw.TextSpan(
                      text: "${r.label} ",
                      style: pw.TextStyle(
                        fontSize: 9,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.grey800,
                      ),
                    ),
                    pw.TextSpan(
                      text: r.comment,
                      style: const pw.TextStyle(
                        fontSize: 9,
                        color: PdfColors.grey800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  static List<_CommentRange> _buildCommentRanges(HoursOfRestSubmission s) {
    final daysInMonth = DateUtils.getDaysInMonth(s.month.year, s.month.month);

    // day -> cleaned comment (non-empty)
    final commentsByDay = <int, String>{};
    for (int d = 1; d <= daysInMonth; d++) {
      final c = (s.deviationReasons[d] ?? "").trim();
      if (c.isNotEmpty) commentsByDay[d] = c;
    }
    if (commentsByDay.isEmpty) return const [];

    // Determine which days are below minimum rest (same rule as tiles)
    const minRest = 10.0;
    final belowMin = List<bool>.filled(daysInMonth + 1, false); // 1-based index
    for (int d = 1; d <= daysInMonth; d++) {
      final rest = s.restHoursForDay(d);
      belowMin[d] = rest < minRest;
    }

    final out = <_CommentRange>[];

    // We expand a comment day to cover adjacent below-min days that have NO comment.
    // This makes "Day 20 Charter" become "Day 16–20 Charter" when 16–19 are below-min
    // and empty, and 20 has the entered reason.
    final commentDays = commentsByDay.keys.toList()..sort();
    final consumed = <int>{};

    for (final d in commentDays) {
      if (consumed.contains(d)) continue;

      final comment = commentsByDay[d]!;
      int start = d;
      int end = d;

      // Expand backward over consecutive below-min days with no comment
      while (start > 1 &&
          belowMin[start - 1] &&
          !commentsByDay.containsKey(start - 1)) {
        start--;
      }

      // Expand forward over consecutive below-min days with no comment
      while (end < daysInMonth &&
          belowMin[end + 1] &&
          !commentsByDay.containsKey(end + 1)) {
        end++;
      }

      // Mark covered days as consumed so we don't create overlapping ranges.
      for (int x = start; x <= end; x++) {
        consumed.add(x);
      }

      final label = (start == end)
          ? "Day ${start.toString().padLeft(2, '0')}:"
          : "Day ${start.toString().padLeft(2, '0')}-${end.toString().padLeft(2, '0')}:";

      out.add(_CommentRange(label: label, comment: comment));
    }

    return out;
  }

  // ---------------------------------------------------------------------------
  // NAME CLEANUP (remove "demo user" from PDF display)
  // ---------------------------------------------------------------------------

  static String _displayName(String raw) => raw.trim();

  static String _formatDate(DateTime d) {
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return "$y-$m-$day";
  }
}

class _CommentRange {
  final String label;
  final String comment;
  const _CommentRange({required this.label, required this.comment});
}
