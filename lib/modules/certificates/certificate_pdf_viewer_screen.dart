import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

class CertificatePdfViewerScreen extends StatelessWidget {
  final Uint8List pdfBytes;
  final String fileName;

  const CertificatePdfViewerScreen({
    super.key,
    required this.pdfBytes,
    required this.fileName,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(fileName)),
      body: PdfPreview(
        build: (_) async => pdfBytes,
        canChangePageFormat: false,
        canChangeOrientation: false,
        allowPrinting: true,
        allowSharing: true,
      ),
    );
  }
}
