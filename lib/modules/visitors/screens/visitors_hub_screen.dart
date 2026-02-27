// lib/modules/visitors/screens/visitors_hub_screen.dart

import 'dart:ui';

import 'package:flutter/material.dart';

import '../visitors_repo.dart';
import 'visitors_add_expected_screen.dart';
import 'visitors_arrival_scan_screen.dart';
import 'visitors_id_document_screen.dart';

class VisitorsHubScreen extends StatefulWidget {
  const VisitorsHubScreen({super.key});

  @override
  State<VisitorsHubScreen> createState() => _VisitorsHubScreenState();
}

class _VisitorsHubScreenState extends State<VisitorsHubScreen> {
  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: VisitorsRepo.instance,
      builder: (_, __) {
        final expected = VisitorsRepo.instance.expectedOnly();
        final onboard = VisitorsRepo.instance.onboardOnly();

        return Stack(
          children: [
            _kioskBackground(),
            Scaffold(
              backgroundColor: Colors.transparent,
              appBar: AppBar(
                backgroundColor: Colors.transparent,
                elevation: 0,
                centerTitle: true,
                title: const Text(
                  "Visitors",
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.3,
                  ),
                ),
              ),
              floatingActionButton: FloatingActionButton.extended(
                backgroundColor: Colors.white.withOpacity(0.14),
                foregroundColor: Colors.white,
                elevation: 0,
                onPressed: () async {
                  await Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const VisitorsAddExpectedScreen(),
                    ),
                  );
                },
                icon: const Icon(Icons.person_add),
                label: const Text(
                  "Add expected",
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              body: SafeArea(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
                  children: [
                    _sectionHeader(
                      "Onboard",
                      subtitle: onboard.isEmpty
                          ? "No visitors currently onboard."
                          : null,
                    ),
                    if (onboard.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      for (final v in onboard)
                        _glassCard(
                          child: ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),

                            // ✅ LEFT BUTTON: view saved ID document
                            leading: IconButton(
                              tooltip: "View saved ID document",
                              icon: const Icon(
                                Icons.badge,
                                color: Colors.white70,
                              ),
                              onPressed: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => VisitorsIdDocumentScreen(
                                      visitorId: v.id,
                                    ),
                                  ),
                                );
                              },
                            ),

                            // ✅ Tap name also opens the ID document (nice UX)
                            title: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => VisitorsIdDocumentScreen(
                                      visitorId: v.id,
                                    ),
                                  ),
                                );
                              },
                              child: Text(
                                v.fullName,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),

                            subtitle: Text(
                              "${v.company} • ${v.purpose}",
                              style: const TextStyle(color: Colors.white70),
                            ),

                            // ✅ RIGHT BUTTON stays: Conclude
                            trailing: TextButton(
                              style: TextButton.styleFrom(
                                foregroundColor: Colors.white,
                              ),
                              onPressed: () {
                                VisitorsRepo.instance.concludeVisit(v.id);
                              },
                              child: const Text(
                                "Conclude",
                                style: TextStyle(fontWeight: FontWeight.w800),
                              ),
                            ),
                          ),
                        ),
                    ],

                    const SizedBox(height: 14),
                    Divider(color: Colors.white.withOpacity(0.18)),
                    const SizedBox(height: 14),

                    _sectionHeader(
                      "Expected",
                      subtitle: expected.isEmpty
                          ? "No expected visitors."
                          : null,
                    ),
                    if (expected.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      for (final v in expected)
                        _glassCard(
                          child: ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            leading: const Icon(
                              Icons.schedule,
                              color: Colors.white70,
                            ),
                            title: Text(
                              v.fullName,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            subtitle: Text(
                              "${v.company} • ${_fmt(v.expectedFrom)} → ${_fmt(v.expectedTo)}\nResponsible: ${v.responsibleDisplayName}",
                              style: const TextStyle(
                                color: Colors.white70,
                                height: 1.25,
                              ),
                            ),
                            isThreeLine: true,
                            trailing: FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: Colors.white.withOpacity(0.14),
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              onPressed: () async {
                                await Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => VisitorsArrivalScanScreen(
                                      visitorId: v.id,
                                    ),
                                  ),
                                );
                              },
                              child: const Text(
                                "Arrived",
                                style: TextStyle(fontWeight: FontWeight.w800),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        );
      },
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

  Widget _glassCard({required Widget child}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.08),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white.withOpacity(0.12)),
            ),
            child: child,
          ),
        ),
      ),
    );
  }

  Widget _sectionHeader(String title, {String? subtitle}) {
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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                  fontSize: 16,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 6),
                Text(subtitle, style: const TextStyle(color: Colors.white70)),
              ],
            ],
          ),
        ),
      ),
    );
  }

  static String _fmt(DateTime d) {
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return "$y-$m-$day";
  }
}
