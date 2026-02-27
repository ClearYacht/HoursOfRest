import 'dart:io';
import 'dart:ui';

import 'package:flutter/material.dart';

import '../visitors_repo.dart';

class VisitorsIdDocumentScreen extends StatelessWidget {
  final String visitorId;

  const VisitorsIdDocumentScreen({super.key, required this.visitorId});

  @override
  Widget build(BuildContext context) {
    final v = VisitorsRepo.instance.byId(visitorId);

    if (v == null) {
      return Stack(
        children: [
          _kioskBackground(),
          Scaffold(
            backgroundColor: Colors.transparent,
            appBar: AppBar(
              backgroundColor: Colors.transparent,
              elevation: 0,
              title: const Text("Visitor ID"),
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

    final path = v.idImagePath;
    final hasFile =
        path != null && path.trim().isNotEmpty && File(path).existsSync();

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
              "ID: ${v.fullName}",
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
              child: hasFile
                  ? _glassPanel(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: InteractiveViewer(
                          minScale: 1,
                          maxScale: 4,
                          child: Image.file(File(path), fit: BoxFit.contain),
                        ),
                      ),
                    )
                  : const Center(
                      child: Text(
                        "No ID document saved for this visitor.",
                        style: TextStyle(color: Colors.white70),
                        textAlign: TextAlign.center,
                      ),
                    ),
            ),
          ),
        ),
      ],
    );
  }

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
}
