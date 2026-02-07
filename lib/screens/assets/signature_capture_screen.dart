import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

class SignatureCaptureScreen extends StatefulWidget {
  const SignatureCaptureScreen({super.key});

  @override
  State<SignatureCaptureScreen> createState() => _SignatureCaptureScreenState();
}

class _SignatureCaptureScreenState extends State<SignatureCaptureScreen> {
  final GlobalKey _boundaryKey = GlobalKey();
  final List<Offset?> _points = [];

  bool get _hasInk => _points.any((p) => p != null);

  Future<Uint8List?> _exportPngBytes() async {
    final renderObject = _boundaryKey.currentContext?.findRenderObject();
    if (renderObject is! RenderRepaintBoundary) return null;

    final ui.Image image = await renderObject.toImage(pixelRatio: 3.0);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    return byteData?.buffer.asUint8List();
  }

  void _clear() {
    setState(() => _points.clear());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Draw Signature")),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            const Text(
              "Use your finger to sign in the box.",
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),

            // Signature box (UI box NOT captured; only ink is captured)
            Expanded(
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Colors.white, // UI background (NOT exported)
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: Colors.black.withOpacity(0.12)),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: RepaintBoundary(
                    key: _boundaryKey,
                    child: GestureDetector(
                      onPanStart: (d) => setState(() {
                        _points.add(d.localPosition);
                      }),
                      onPanUpdate: (d) => setState(() {
                        _points.add(d.localPosition);
                      }),
                      onPanEnd: (_) => setState(() {
                        _points.add(null);
                      }),
                      child: CustomPaint(
                        painter: _SignaturePainter(points: _points),
                        // This stays transparent in the exported PNG (no border, no bg)
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 12),

            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _hasInk ? _clear : null,
                    icon: const Icon(Icons.refresh),
                    label: const Text("Clear"),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _hasInk
                        ? () async {
                            final bytes = await _exportPngBytes();
                            if (!mounted) return;

                            if (bytes == null || bytes.isEmpty) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text("Could not export signature."),
                                ),
                              );
                              return;
                            }

                            Navigator.of(context).pop<Uint8List>(bytes);
                          }
                        : null,
                    icon: const Icon(Icons.check),
                    label: const Text("Accept"),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SignaturePainter extends CustomPainter {
  final List<Offset?> points;
  _SignaturePainter({required this.points});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.black
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    for (int i = 0; i < points.length - 1; i++) {
      final p1 = points[i];
      final p2 = points[i + 1];
      if (p1 != null && p2 != null) {
        canvas.drawLine(p1, p2, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SignaturePainter oldDelegate) => true;
}
