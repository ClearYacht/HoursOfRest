// lib/modules/crew_list/crew_member_detail_screen.dart

import 'package:flutter/material.dart';
import 'crew_list_models.dart';

enum CrewMemberDetailMode { create, viewOrEdit }

class CrewMemberDetailScreen extends StatefulWidget {
  final CrewMemberDetailMode mode;
  final CrewMember? existing;
  final Department? lockedDepartment;
  final bool canEdit;

  const CrewMemberDetailScreen({
    super.key,
    required this.mode,
    this.existing,
    this.lockedDepartment,
    this.canEdit = true,
  });

  @override
  State<CrewMemberDetailScreen> createState() => _CrewMemberDetailScreenState();
}

class _CrewMemberDetailScreenState extends State<CrewMemberDetailScreen> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _firstName;
  late TextEditingController _surname;
  late TextEditingController _nationality;
  late TextEditingController _passportNumber;

  late TextEditingController _position;
  late TextEditingController _cert;
  late TextEditingController _notes;

  DateTime? _dateOfBirth;

  late Department _department;

  bool _active = true;
  bool _onBoard = true;
  bool _onLeave = false;
  bool _watchEligible = true;

  bool get _isCreate => widget.mode == CrewMemberDetailMode.create;

  @override
  void initState() {
    super.initState();

    final existing = widget.existing;

    _firstName = TextEditingController(text: existing?.firstName ?? "");
    _surname = TextEditingController(text: existing?.surname ?? "");
    _nationality = TextEditingController(text: existing?.nationality ?? "");
    _dateOfBirth = existing?.dateOfBirth;
    _passportNumber = TextEditingController(
      text: existing?.passportNumber ?? "",
    );
    _position = TextEditingController(text: existing?.position ?? "");
    _cert = TextEditingController(text: existing?.certificateLevel ?? "");
    _notes = TextEditingController(text: existing?.notes ?? "");

    _department =
        widget.lockedDepartment ?? existing?.department ?? Department.deck;

    _active = existing?.isActive ?? true;
    _onBoard = existing?.isOnBoard ?? true;
    _onLeave = existing?.isOnLeave ?? false;
    _watchEligible = existing?.watchEligible ?? true;

    // Safety: if someone is On Leave, they should not be On Board.
    if (_onLeave) _onBoard = false;
  }

  @override
  void dispose() {
    _firstName.dispose();
    _surname.dispose();
    _nationality.dispose();
    _position.dispose();
    _passportNumber.dispose();
    _cert.dispose();
    _notes.dispose();
    super.dispose();
  }

  static const TextStyle _valueTextStyle = TextStyle(
    fontWeight: FontWeight.w800,
    color: Colors.black,
  );

  @override
  Widget build(BuildContext context) {
    final canEdit = widget.canEdit;

    return Scaffold(
      appBar: AppBar(
        title: Text(_isCreate ? "Add crew member" : "Crew member"),
        actions: [
          if (!_isCreate && canEdit)
            IconButton(
              tooltip: _active ? "Deactivate" : "Activate",
              onPressed: () => setState(() => _active = !_active),
              icon: Icon(_active ? Icons.pause_circle : Icons.play_circle),
            ),
          if (canEdit)
            IconButton(
              tooltip: "Save",
              onPressed: _save,
              icon: const Icon(Icons.check),
            ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _firstName,
                    enabled: canEdit,
                    style: _valueTextStyle,
                    decoration: const InputDecoration(
                      labelText: "First name",
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? "Required" : null,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _surname,
                    enabled: canEdit,
                    style: _valueTextStyle,
                    decoration: const InputDecoration(
                      labelText: "Surname",
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? "Required" : null,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            TextFormField(
              controller: _nationality,
              enabled: canEdit,
              style: _valueTextStyle,
              decoration: const InputDecoration(
                labelText: "Nationality",
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),

            TextFormField(
              controller: _passportNumber,
              enabled: canEdit,
              style: _valueTextStyle,
              decoration: const InputDecoration(
                labelText: "Passport number",
                border: OutlineInputBorder(),
              ),
            ),

            const SizedBox(height: 12),

            InkWell(
              onTap: !canEdit
                  ? null
                  : () async {
                      final initial = _dateOfBirth ?? DateTime(1990, 1, 1);
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: initial,
                        firstDate: DateTime(1900),
                        lastDate: DateTime.now(),
                      );
                      if (picked == null) return;
                      setState(
                        () => _dateOfBirth = DateTime(
                          picked.year,
                          picked.month,
                          picked.day,
                        ),
                      );
                    },
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: "Date of birth",
                  border: OutlineInputBorder(),
                ),
                child: Text(
                  _dateOfBirth == null
                      ? "Not set"
                      : "${_dateOfBirth!.year.toString().padLeft(4, '0')}-"
                            "${_dateOfBirth!.month.toString().padLeft(2, '0')}-"
                            "${_dateOfBirth!.day.toString().padLeft(2, '0')}",
                  style: _valueTextStyle.copyWith(
                    color: _dateOfBirth == null ? Colors.black54 : Colors.black,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            InputDecorator(
              decoration: const InputDecoration(
                labelText: "Department",
                border: OutlineInputBorder(),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<Department>(
                  value: _department,
                  onChanged: (!canEdit || widget.lockedDepartment != null)
                      ? null
                      : (v) => setState(() => _department = v!),
                  items: Department.values
                      .map(
                        (d) => DropdownMenuItem(
                          value: d,
                          child: Text(d.label, style: _valueTextStyle),
                        ),
                      )
                      .toList(),
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _position,
              enabled: canEdit,
              style: _valueTextStyle,
              decoration: const InputDecoration(
                labelText: "Position / rank",
                hintText: "e.g. OOW, AB, Chief Engineer",
                border: OutlineInputBorder(),
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? "Required" : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _cert,
              enabled: canEdit,
              style: _valueTextStyle,
              decoration: const InputDecoration(
                labelText: "Certificate level",
                hintText: "e.g. OOW <3000, EOOW (optional for now)",
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _notes,
              enabled: canEdit,
              style: _valueTextStyle,
              minLines: 3,
              maxLines: 6,
              decoration: const InputDecoration(
                labelText: "Notes",
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                "Currently on board",
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: const Text("Included on the Sign In/Out board"),
              value: _onBoard,
              onChanged: canEdit
                  ? (v) {
                      setState(() {
                        _onBoard = v;
                        if (v) _onLeave = false;
                      });
                    }
                  : null,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                "On leave",
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: const Text("Excluded from the Sign In/Out board"),
              value: _onLeave,
              onChanged: canEdit
                  ? (v) {
                      setState(() {
                        _onLeave = v;
                        if (v) _onBoard = false;
                      });
                    }
                  : null,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                "Watch eligible",
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: const Text("Included in watch rotations/assignments"),
              value: _watchEligible,
              onChanged: canEdit
                  ? (v) => setState(() => _watchEligible = v)
                  : null,
            ),
            const SizedBox(height: 12),
            if (!_isCreate)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  "Active",
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  _active
                      ? "Active crew member"
                      : "Inactive (hidden by default)",
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _save() {
    if (!widget.canEdit) return;
    if (!_formKey.currentState!.validate()) return;

    final id =
        widget.existing?.id ?? DateTime.now().microsecondsSinceEpoch.toString();

    final member = CrewMember(
      id: id,
      firstName: _firstName.text.trim(),
      surname: _surname.text.trim(),
      nationality: _nationality.text.trim(),
      dateOfBirth: _dateOfBirth,
      passportNumber: _passportNumber.text.trim(),
      department: _department,
      position: _position.text.trim(),
      certificateLevel: _cert.text.trim(),
      isActive: _active,
      isOnBoard: _onBoard,
      isOnLeave: _onLeave,
      watchEligible: _watchEligible,
      notes: _notes.text.trim(),
      pin: widget.existing?.pin ?? "",
    );

    Navigator.of(context).pop(member);
  }
}
