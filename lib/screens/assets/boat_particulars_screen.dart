import 'package:flutter/material.dart';

import '../../core/boat_particulars/boat_particulars_repo.dart';

class BoatParticularsScreen extends StatefulWidget {
  const BoatParticularsScreen({super.key});

  @override
  State<BoatParticularsScreen> createState() => _BoatParticularsScreenState();
}

class _BoatParticularsScreenState extends State<BoatParticularsScreen> {
  final _vessel = TextEditingController();
  final _imo = TextEditingController();
  final _port = TextEditingController();
  final _flag = TextEditingController();

  @override
  void initState() {
    super.initState();
    BoatParticularsRepo.instance.load().then((_) {
      final repo = BoatParticularsRepo.instance;
      _vessel.text = repo.vesselName;
      _imo.text = repo.imo;
      _port.text = repo.portOfRegistry;
      _flag.text = repo.flagState;
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _vessel.dispose();
    _imo.dispose();
    _port.dispose();
    _flag.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final repo = BoatParticularsRepo.instance;
    await repo.setVesselName(_vessel.text);
    await repo.setImo(_imo.text);
    await repo.setPortOfRegistry(_port.text);
    await repo.setFlagState(_flag.text);

    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text("Boat particulars saved")));
  }

  @override
  Widget build(BuildContext context) {
    final repo = BoatParticularsRepo.instance;

    return Scaffold(
      appBar: AppBar(
        title: const Text("Boat Particulars"),
        actions: [
          IconButton(
            icon: const Icon(Icons.save),
            onPressed: _save,
            tooltip: "Save",
          ),
        ],
      ),
      body: AnimatedBuilder(
        animation: repo,
        builder: (context, _) {
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Text(
                "Used on PDFs (Crew List, Hours of Rest, etc.)",
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 14),

              _field(label: "Boat name", controller: _vessel),
              const SizedBox(height: 10),

              _field(
                label: "IMO number",
                controller: _imo,
                keyboardType: TextInputType.number,
              ),
              const SizedBox(height: 10),

              _field(label: "Port of registry", controller: _port),
              const SizedBox(height: 10),

              _field(label: "Flag state", controller: _flag),
              const SizedBox(height: 16),

              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      icon: const Icon(Icons.save),
                      label: const Text("Save"),
                      onPressed: _save,
                    ),
                  ),
                  const SizedBox(width: 10),
                  OutlinedButton(
                    onPressed: () async {
                      await repo.clearAll();
                      _vessel.text = "";
                      _imo.text = "";
                      _port.text = "";
                      _flag.text = "";
                      if (!mounted) return;
                      ScaffoldMessenger.of(
                        context,
                      ).showSnackBar(const SnackBar(content: Text("Cleared")));
                      setState(() {});
                    },
                    child: const Text("Clear"),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _field({
    required String label,
    required TextEditingController controller,
    TextInputType? keyboardType,
  }) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
    );
  }
}
