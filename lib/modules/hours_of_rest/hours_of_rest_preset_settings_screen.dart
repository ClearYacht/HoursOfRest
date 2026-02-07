import 'package:flutter/material.dart';
import 'hours_of_rest_models.dart';
import 'hours_of_rest_repo.dart';

const int kQuarterHourDivisions = 96; // 15-min increments

class HoursOfRestPresetSettingsScreen extends StatefulWidget {
  const HoursOfRestPresetSettingsScreen({super.key});

  @override
  State<HoursOfRestPresetSettingsScreen> createState() =>
      _HoursOfRestPresetSettingsScreenState();
}

class _HoursOfRestPresetSettingsScreenState
    extends State<HoursOfRestPresetSettingsScreen> {
  @override
  Widget build(BuildContext context) {
    final presets = HoursOfRestRepo.instance.presets();

    return Scaffold(
      appBar: AppBar(title: const Text("Hours Presets Settings")),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            "Edit preset working hours. These are used for bulk fill and the dropdown.",
            style: TextStyle(fontSize: 13),
          ),
          const SizedBox(height: 12),

          for (final p in presets)
            _PresetCard(
              preset: p,
              onChanged: (updated) {
                HoursOfRestRepo.instance.upsertPreset(updated);
                setState(() {});
              },
            ),
        ],
      ),
    );
  }
}

class _PresetCard extends StatefulWidget {
  final HoursPreset preset;
  final ValueChanged<HoursPreset> onChanged;

  const _PresetCard({required this.preset, required this.onChanged});

  @override
  State<_PresetCard> createState() => _PresetCardState();
}

class _PresetCardState extends State<_PresetCard> {
  late List<WorkPeriod> periods;

  @override
  void initState() {
    super.initState();
    periods = widget.preset.periods
        .map((p) => WorkPeriod(start: p.start, end: p.end))
        .toList();
    if (periods.isEmpty) {
      periods = [const WorkPeriod(start: 9, end: 17)];
    }
  }

  String _fmt(double h) {
    final hour = h.floor();
    final min = ((h - hour) * 60).round();
    return "${hour.toString().padLeft(2, '0')}:${min.toString().padLeft(2, '0')}";
  }

  void _save() {
    widget.onChanged(widget.preset.copyWith(periods: periods));
  }

  @override
  Widget build(BuildContext context) {
    final p1 = periods[0];
    final hasP2 = periods.length > 1;
    final p2 = hasP2 ? periods[1] : null;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.preset.label,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),

            Text("Period 1: ${_fmt(p1.start)} → ${_fmt(p1.end)}"),
            RangeSlider(
              values: RangeValues(p1.start, p1.end),
              min: 0,
              max: 24,
              divisions: kQuarterHourDivisions,
              onChanged: (v) {
                setState(() {
                  periods[0] = WorkPeriod(start: v.start, end: v.end);
                });
              },
            ),

            if (!hasP2)
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: () {
                    setState(() {
                      periods = [
                        periods[0],
                        const WorkPeriod(start: 18, end: 20),
                      ];
                    });
                  },
                  icon: const Icon(Icons.add),
                  label: const Text("Add second period"),
                ),
              ),

            if (hasP2 && p2 != null) ...[
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text("Period 2: ${_fmt(p2.start)} → ${_fmt(p2.end)}"),
                  TextButton.icon(
                    onPressed: () {
                      setState(() {
                        periods = [periods[0]];
                      });
                    },
                    icon: const Icon(Icons.close),
                    label: const Text("Remove"),
                  ),
                ],
              ),
              RangeSlider(
                values: RangeValues(p2.start, p2.end),
                min: 0,
                max: 24,
                divisions: kQuarterHourDivisions,
                onChanged: (v) {
                  setState(() {
                    periods[1] = WorkPeriod(start: v.start, end: v.end);
                  });
                },
              ),
            ],

            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: ElevatedButton(
                onPressed: _save,
                child: const Text("Save preset"),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
