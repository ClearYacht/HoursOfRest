// lib/modules/visitors/screens/visitors_add_expected_screen.dart

import 'dart:ui';

import 'package:flutter/material.dart';

import '../../crew_sign_in_out/crew_sign_in_out_repo.dart';

import '../models/visitor_models.dart';
import '../visitors_repo.dart';

class VisitorsAddExpectedScreen extends StatefulWidget {
  const VisitorsAddExpectedScreen({super.key});

  @override
  State<VisitorsAddExpectedScreen> createState() =>
      _VisitorsAddExpectedScreenState();
}

class _VisitorsAddExpectedScreenState extends State<VisitorsAddExpectedScreen> {
  final _formKey = GlobalKey<FormState>();

  final _name = TextEditingController();
  final _company = TextEditingController();
  final _purpose = TextEditingController();

  DateTime _from = DateTime.now();
  DateTime _to = DateTime.now().add(const Duration(hours: 4));

  String? _responsible;

  @override
  void initState() {
    super.initState();

    // Pull responsible people from the kiosk crew list (same as In/Out board)
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await CrewSignInOutRepo.instance.ensureKioskLoaded();
      if (!mounted) return;

      final crew = CrewSignInOutRepo.instance.eligibleCrew();

      // Default responsible:
      // 1) Captain / Chief
      // 2) else first eligible
      // 3) else null (UI will show empty)
      String? candidate;
      if (crew.isNotEmpty) {
        final best = crew.firstWhere(
          (c) => c.position == "Captain" || c.position.contains("Chief"),
          orElse: () => crew.first,
        );
        candidate = best.fullName;
      }

      setState(() => _responsible = candidate);
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _company.dispose();
    _purpose.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final crew = CrewSignInOutRepo.instance.eligibleCrew();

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
              "Add expected visitor",
              style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 0.3),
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
                        "Visitor details",
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          fontSize: 16,
                        ),
                      ),
                      SizedBox(height: 6),
                      Text(
                        "Add a visitor expected onboard. You can scan ID on arrival later.",
                        style: TextStyle(color: Colors.white70, height: 1.3),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Input area: paler “glass” so fields stay very readable
                _palePanel(
                  child: Form(
                    key: _formKey,
                    child: Column(
                      children: [
                        _kioskTextFormField(
                          controller: _name,
                          label: "Visitor full name",
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? "Required"
                              : null,
                        ),
                        const SizedBox(height: 12),
                        _kioskTextFormField(
                          controller: _company,
                          label: "Company",
                        ),
                        const SizedBox(height: 12),
                        _kioskTextFormField(
                          controller: _purpose,
                          label: "Purpose",
                        ),
                        const SizedBox(height: 12),

                        if (crew.isEmpty)
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 14,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.06),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: Colors.white.withOpacity(0.18),
                              ),
                            ),
                            child: const Text(
                              "No crew added yet. Open Setup on the In/Out board to add crew.",
                              style: TextStyle(
                                color: Colors.white70,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          )
                        else
                          _kioskDropdown(
                            value: _responsible,
                            label: "Responsible person",
                            items: crew
                                .map(
                                  (c) => DropdownMenuItem(
                                    value: c.fullName,
                                    child: Text(
                                      "${c.position} — ${c.fullName}",
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) => setState(() => _responsible = v),
                          ),

                        const SizedBox(height: 12),

                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: Colors.white,
                                  side: BorderSide(
                                    color: Colors.white.withOpacity(0.22),
                                  ),
                                  backgroundColor: Colors.white.withOpacity(
                                    0.06,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                onPressed: () async {
                                  final picked = await showDatePicker(
                                    context: context,
                                    initialDate: _from,
                                    firstDate: DateTime.now().subtract(
                                      const Duration(days: 30),
                                    ),
                                    lastDate: DateTime.now().add(
                                      const Duration(days: 365),
                                    ),
                                  );
                                  if (picked != null) {
                                    setState(() => _from = picked);
                                  }
                                },
                                child: Text("From: ${_fmt(_from)}"),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: Colors.white,
                                  side: BorderSide(
                                    color: Colors.white.withOpacity(0.22),
                                  ),
                                  backgroundColor: Colors.white.withOpacity(
                                    0.06,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                onPressed: () async {
                                  final picked = await showDatePicker(
                                    context: context,
                                    initialDate: _to,
                                    firstDate: DateTime.now().subtract(
                                      const Duration(days: 30),
                                    ),
                                    lastDate: DateTime.now().add(
                                      const Duration(days: 365),
                                    ),
                                  );
                                  if (picked != null) {
                                    setState(() => _to = picked);
                                  }
                                },
                                child: Text("To: ${_fmt(_to)}"),
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 16),

                        SizedBox(
                          width: double.infinity,
                          height: 54,
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: Colors.white.withOpacity(0.14),
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            onPressed: _save,
                            child: const Text(
                              "Save expected visitor",
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
                          ),
                        ),
                      ],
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

  void _save() {
    if (!_formKey.currentState!.validate()) return;

    final id = VisitorsRepo.instance.newId();

    VisitorsRepo.instance.addExpected(
      ExpectedVisitor(
        id: id,
        fullName: _name.text.trim(),
        company: _company.text.trim(),
        purpose: _purpose.text.trim(),
        expectedFrom: _from,
        expectedTo: _to,
        responsibleDisplayName: (_responsible ?? "Captain").trim(),
        status: VisitorStatus.expected,
      ),
    );

    Navigator.of(context).pop(true);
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

  // Paler panel for form fields so text is clearly readable
  Widget _palePanel({required Widget child}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.12),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withOpacity(0.14)),
          ),
          padding: const EdgeInsets.all(12),
          child: child,
        ),
      ),
    );
  }

  Widget _kioskTextFormField({
    required TextEditingController controller,
    required String label,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      validator: validator,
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
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: Colors.red.withOpacity(0.65)),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: Colors.red.withOpacity(0.85)),
        ),
      ),
    );
  }

  Widget _kioskDropdown({
    required String? value,
    required String label,
    required List<DropdownMenuItem<String>> items,
    required ValueChanged<String?> onChanged,
  }) {
    return DropdownButtonFormField<String>(
      value: value,
      items: items,
      onChanged: onChanged,
      dropdownColor: const Color(0xFF223A5A),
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
      iconEnabledColor: Colors.white70,
    );
  }

  static String _fmt(DateTime d) {
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return "$y-$m-$day";
  }
}
