import 'package:flutter/material.dart';
import 'crew_sign_in_out_repo.dart';

class KioskAddCrewScreen extends StatefulWidget {
  const KioskAddCrewScreen({super.key});

  @override
  State<KioskAddCrewScreen> createState() => _KioskAddCrewScreenState();
}

class _KioskAddCrewScreenState extends State<KioskAddCrewScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _position = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _position.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Add crew")),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Form(
            key: _formKey,
            child: Column(
              children: [
                TextFormField(
                  controller: _name,
                  decoration: const InputDecoration(
                    labelText: "Full name",
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? "Required" : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _position,
                  decoration: const InputDecoration(
                    labelText: "Position",
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: FilledButton(
                    onPressed: () {
                      if (!_formKey.currentState!.validate()) return;

                      CrewSignInOutRepo.instance.addKioskCrew(
                        fullName: _name.text,
                        position: _position.text,
                      );

                      Navigator.of(context).pop(true);
                    },
                    child: const Text("Add"),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
