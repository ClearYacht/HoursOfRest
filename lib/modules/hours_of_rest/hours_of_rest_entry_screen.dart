// lib/modules/hours_of_rest/hours_of_rest_entry_screen.dart

import 'package:flutter/material.dart';
import '../../core/current_user.dart';
import 'hours_of_rest_models.dart';
import 'hours_of_rest_repo.dart';
import 'hours_of_rest_preset_settings_screen.dart';

class HoursOfRestEntryScreen extends StatefulWidget {
  const HoursOfRestEntryScreen({super.key});

  @override
  State<HoursOfRestEntryScreen> createState() => _HoursOfRestEntryScreenState();
}

class _HoursOfRestEntryScreenState extends State<HoursOfRestEntryScreen> {
  static const int minRest = 10;

  late DateTime _month;
  int _selectedDay = 1;

  String _selectedPresetKey = "off_charter";

  // Working data for this screen (by day)
  final Map<int, List<WorkPeriod>> _work = {};
  final Map<int, String> _reasons = {};

  // Track which days the user has edited locally so repo updates don't overwrite them.
  final Set<int> _dirtyDays = {};
  void _markDirty(int day) => _dirtyDays.add(day);

  // Range-fill state (tap start day, then end day to fill inclusive range)
  bool _rangeFillEnabled = false;
  int? _rangeStartDay;

  static const int _cols = 7;
  static const double _cellH = 56;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _month = DateTime(now.year, now.month, 1);
    _selectedDay = now.day;

    // Live updates from repo (e.g. Planner approval auto-populates HoR)
    HoursOfRestRepo.instance.addListener(_syncFromRepoIfSafe);

    final user = CurrentUser.instance;

    // Pull planner drafts into this month’s submission (if any)
    HoursOfRestRepo.instance.autoPopulateMonthFromPlannerDrafts(
      userName: user.displayName,
      month: _month,
      // onlyPeriodId: null, // keep null so it includes any approved planner periods
    );

    // Load initial data (if exists)
    _loadFromRepoInitial();
  }

  @override
  void dispose() {
    HoursOfRestRepo.instance.removeListener(_syncFromRepoIfSafe);
    super.dispose();
  }

  void _loadFromRepoInitial() {
    final user = CurrentUser.instance;
    final id = _idFor(user.displayName, _month);
    final existing = HoursOfRestRepo.instance.getById(id);

    if (existing != null) {
      _work
        ..clear()
        ..addAll(existing.workPeriods.map((k, v) => MapEntry(k, List.of(v))));
      _reasons
        ..clear()
        ..addAll(existing.deviationReasons);
    } else {
      _work[_selectedDay] = const [WorkPeriod(start: 9, end: 17)];
    }
  }

  void _syncFromRepoIfSafe() {
    final user = CurrentUser.instance;
    final id = _idFor(user.displayName, _month);
    final existing = HoursOfRestRepo.instance.getById(id);
    if (existing == null) return;

    bool changed = false;

    // Merge: update only days NOT edited locally
    for (final entry in existing.workPeriods.entries) {
      final day = entry.key;
      if (_dirtyDays.contains(day)) continue;

      final incoming = entry.value
          .map(
            (p) => WorkPeriod(
              start: p.start,
              end: p.end,
              spansMidnight: p.spansMidnight,
            ),
          )
          .toList();

      final current = _work[day];

      bool same = true;
      if (current == null || current.length != incoming.length) {
        same = false;
      } else {
        for (int i = 0; i < current.length; i++) {
          final a = current[i];
          final b = incoming[i];
          if (a.start != b.start ||
              a.end != b.end ||
              a.spansMidnight != b.spansMidnight) {
            same = false;
            break;
          }
        }
      }

      if (!same) {
        _work[day] = incoming;
        changed = true;
      }
    }

    // Reasons: merge only for not-dirty days
    for (final entry in existing.deviationReasons.entries) {
      final day = entry.key;
      if (_dirtyDays.contains(day)) continue;

      if (_reasons[day] != entry.value) {
        _reasons[day] = entry.value;
        changed = true;
      }
    }

    // If repo removed reason and user hasn't edited that day, clear it
    final repoReasonDays = existing.deviationReasons.keys.toSet();
    final localReasonDays = _reasons.keys.toList();
    for (final day in localReasonDays) {
      if (_dirtyDays.contains(day)) continue;
      if (!repoReasonDays.contains(day)) {
        _reasons.remove(day);
        changed = true;
      }
    }

    if (changed && mounted) {
      setState(() {});
    }
  }

  int _daysInMonth() => DateUtils.getDaysInMonth(_month.year, _month.month);

  String _idFor(String userName, DateTime month) =>
      "${userName}_${month.year}_${month.month}";

  List<WorkPeriod> _periodsFor(int day) {
    final p = _work[day];
    if (p == null || p.isEmpty) return const [WorkPeriod(start: 9, end: 17)];
    if (p.length == 1) return [p[0]];
    return [p[0], p[1]];
  }

  double _workedFor(int day) {
    final periods = _work[day];
    if (periods == null || periods.isEmpty) return 0;
    double sum = 0;
    for (final p in periods) {
      sum += p.durationHours();
    }
    return sum.clamp(0.0, 24.0);
  }

  double _restFor(int day) => (24 - _workedFor(day)).clamp(0.0, 24.0);

  bool _belowMinRest(int day) => _restFor(day) < minRest;

  bool _canSubmitCrew() {
    final days = _daysInMonth();
    for (int d = 1; d <= days; d++) {
      if (_belowMinRest(d)) {
        final r = _reasons[d];
        if (r == null || r.trim().isEmpty) return false;
      }
    }
    return true;
  }

  void _saveLocalDraft() {
    final user = CurrentUser.instance;
    final id = _idFor(user.displayName, _month);

    final submission = HoursOfRestSubmission(
      id: id,
      userName: user.displayName,
      month: _month,
      workPeriods: _work.map((k, v) => MapEntry(k, List.of(v))),
      deviationReasons: Map.of(_reasons),
      status: SubmissionStatus.draft,
    );

    HoursOfRestRepo.instance.upsert(submission);

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text("Saved draft.")));
  }

  void _submitToCaptain() {
    final user = CurrentUser.instance;
    final id = _idFor(user.displayName, _month);

    final submission = HoursOfRestSubmission(
      id: id,
      userName: user.displayName,
      month: _month,
      workPeriods: _work.map((k, v) => MapEntry(k, List.of(v))),
      deviationReasons: Map.of(_reasons),
      status: SubmissionStatus.submitted,
    );

    HoursOfRestRepo.instance.upsert(submission);

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text("Submitted"),
        content: const Text("Submitted to Captain for review."),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("OK"),
          ),
        ],
      ),
    );
  }

  void _applyTemplateToRange({required int startDay, required int endDay}) {
    final from = startDay < endDay ? startDay : endDay;
    final to = startDay < endDay ? endDay : startDay;

    // Use the CURRENT selected day as the template (what gets copied)
    final template = _periodsFor(_selectedDay)
        .map(
          (p) => WorkPeriod(
            start: p.start,
            end: p.end,
            spansMidnight: p.spansMidnight,
          ),
        )
        .toList();

    setState(() {
      for (int d = from; d <= to; d++) {
        _work[d] = template
            .map(
              (p) => WorkPeriod(
                start: p.start,
                end: p.end,
                spansMidnight: p.spansMidnight,
              ),
            )
            .toList();

        _markDirty(d);

        if (!_belowMinRest(d)) {
          _reasons.remove(d);
        }
      }

      // After fill, set selection to the end day (feels natural)
      _selectedDay = to;
    });
  }

  void _showBulkFillDialog() {
    showDialog(
      context: context,
      builder: (_) {
        String mode = "weekdays"; // weekdays / weekends / all
        String presetKey = _selectedPresetKey;

        return StatefulBuilder(
          builder: (context, setLocal) {
            return AlertDialog(
              title: const Text("Bulk fill days"),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    value: presetKey,
                    decoration: const InputDecoration(
                      labelText: "Preset to apply",
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      for (final p in HoursOfRestRepo.instance.presets())
                        DropdownMenuItem(value: p.key, child: Text(p.label)),
                    ],
                    onChanged: (v) {
                      if (v == null) return;
                      setLocal(() => presetKey = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: mode,
                    decoration: const InputDecoration(
                      labelText: "Apply to",
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: "weekdays",
                        child: Text("Weekdays (Mon–Fri)"),
                      ),
                      DropdownMenuItem(
                        value: "weekends",
                        child: Text("Weekends (Sat–Sun)"),
                      ),
                      DropdownMenuItem(
                        value: "all",
                        child: Text("All days this month"),
                      ),
                    ],
                    onChanged: (v) {
                      if (v == null) return;
                      setLocal(() => mode = v);
                    },
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text("Cancel"),
                ),
                ElevatedButton(
                  onPressed: () {
                    _applyBulkFill(mode: mode, presetKey: presetKey);
                    Navigator.pop(context);
                  },
                  child: const Text("Apply"),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _applyBulkFill({required String mode, required String presetKey}) {
    final preset = HoursOfRestRepo.instance.presetByKey(presetKey);
    final days = _daysInMonth();

    setState(() {
      for (int d = 1; d <= days; d++) {
        final date = DateTime(_month.year, _month.month, d);
        final weekday = date.weekday; // Mon=1 ... Sun=7
        final isWeekend =
            (weekday == DateTime.saturday || weekday == DateTime.sunday);

        final apply = (mode == "all")
            ? true
            : (mode == "weekends")
            ? isWeekend
            : !isWeekend; // weekdays

        if (!apply) continue;

        _work[d] = preset.periods
            .map(
              (p) => WorkPeriod(
                start: p.start,
                end: p.end,
                spansMidnight: p.spansMidnight,
              ),
            )
            .toList();

        _markDirty(d);

        if (!_belowMinRest(d)) {
          _reasons.remove(d);
        }
      }
    });
  }

  // ---------------------------
  // Time range editing (2 periods, no overlap)
  // ---------------------------

  void _setPeriod1(RangeValues v) {
    var start = v.start.clamp(0.0, 24.0).toDouble();
    var end = v.end.clamp(0.0, 24.0).toDouble();
    if (end < start) end = start;

    final periods = _periodsFor(_selectedDay);

    // If period2 exists, period1.end cannot exceed period2.start
    if (periods.length == 2) {
      final p2 = periods[1];
      if (!periods[0].spansMidnight && !p2.spansMidnight) {
        if (end > p2.start) end = p2.start;
      }
    }

    setState(() {
      final updated = <WorkPeriod>[WorkPeriod(start: start, end: end)];
      if (periods.length == 2) {
        updated.add(periods[1]);
      }
      _work[_selectedDay] = updated;

      _markDirty(_selectedDay);

      if (!_belowMinRest(_selectedDay)) _reasons.remove(_selectedDay);
    });
  }

  void _setPeriod2(RangeValues v) {
    final periods = _periodsFor(_selectedDay);
    if (periods.length != 2) return;

    final p1 = periods[0];

    var start = v.start.clamp(0.0, 24.0).toDouble();
    var end = v.end.clamp(0.0, 24.0).toDouble();
    if (end < start) end = start;

    // Only enforce overlap if neither period spans midnight
    final p2Current = periods[1];
    if (!p1.spansMidnight && !p2Current.spansMidnight) {
      if (start < p1.end) start = p1.end;
      if (end < start) end = start;
    }

    setState(() {
      _work[_selectedDay] = [
        p1,
        WorkPeriod(
          start: start,
          end: end,
          spansMidnight: p2Current.spansMidnight, // preserve toggle state
        ),
      ];

      _markDirty(_selectedDay);

      if (!_belowMinRest(_selectedDay)) _reasons.remove(_selectedDay);
    });
  }

  void _addSecondPeriod() {
    final periods = _periodsFor(_selectedDay);
    if (periods.length == 2) return;

    final p1 = periods[0];
    final start = (p1.end + 1.0).clamp(0.0, 24.0).toDouble();
    final end = (start + 2.0).clamp(0.0, 24.0).toDouble();

    setState(() {
      _work[_selectedDay] = [
        p1,
        WorkPeriod(start: start, end: end, spansMidnight: false),
      ];
      _markDirty(_selectedDay);
    });
  }

  void _removeSecondPeriod() {
    final periods = _periodsFor(_selectedDay);
    if (periods.length != 2) return;

    setState(() {
      _work[_selectedDay] = [periods[0]];
      _markDirty(_selectedDay);
    });
  }

  String _fmt(double h) {
    final int hour = h.floor();
    final int min = ((h - hour) * 60).round();
    return "${hour.toString().padLeft(2, '0')}:${min.toString().padLeft(2, '0')}";
  }

  @override
  Widget build(BuildContext context) {
    final user = CurrentUser.instance;
    final isCaptain = user.role == "Captain";
    final days = _daysInMonth();
    final presets = HoursOfRestRepo.instance.presets();

    final periods = _periodsFor(_selectedDay);
    final p1 = periods[0];
    final hasP2 = periods.length == 2;
    final p2 = hasP2 ? periods[1] : null;

    final worked = _workedFor(_selectedDay);
    final rest = _restFor(_selectedDay);
    final belowMin = _belowMinRest(_selectedDay);

    return Scaffold(
      appBar: AppBar(
        title: Text("Hours Worked – ${user.displayName}"),
        actions: [
          IconButton(
            tooltip: "Save draft",
            onPressed: _saveLocalDraft,
            icon: const Icon(Icons.save),
          ),
          IconButton(
            tooltip: "Preset settings",
            icon: const Icon(Icons.settings),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const HoursOfRestPresetSettingsScreen(),
                ),
              );
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            "${_month.month}/${_month.year}",
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: _selectedPresetKey,
                  decoration: const InputDecoration(
                    labelText: "Preset",
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    for (final p in presets)
                      DropdownMenuItem(value: p.key, child: Text(p.label)),
                  ],
                  onChanged: (v) {
                    if (v == null) return;
                    setState(() {
                      _selectedPresetKey = v;

                      final preset = HoursOfRestRepo.instance.presetByKey(v);
                      _work[_selectedDay] = preset.periods
                          .map(
                            (p) => WorkPeriod(
                              start: p.start,
                              end: p.end,
                              spansMidnight: p.spansMidnight,
                            ),
                          )
                          .toList();

                      _markDirty(_selectedDay);

                      if (!_belowMinRest(_selectedDay))
                        _reasons.remove(_selectedDay);
                    });
                  },
                ),
              ),
              const SizedBox(width: 10),
              ElevatedButton.icon(
                icon: const Icon(Icons.copy),
                label: const Text("Bulk fill"),
                onPressed: _showBulkFillDialog,
              ),
            ],
          ),
          const SizedBox(height: 12),

          const SizedBox(height: 10),

          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text("Range fill"),
            subtitle: const Text(
              "Tap a start day, then an end day to auto-fill the days in between.",
            ),
            value: _rangeFillEnabled,
            onChanged: (v) {
              setState(() {
                _rangeFillEnabled = v;
                _rangeStartDay = null; // reset any in-progress range selection
              });
            },
          ),

          SizedBox(
            width: double.infinity,
            child: GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: days,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: _cols,
                mainAxisExtent: _cellH,
              ),
              itemBuilder: (context, idx) {
                final day = idx + 1;
                final isSelected = day == _selectedDay;
                final below = _belowMinRest(day);

                return InkWell(
                  onTap: () {
                    if (!_rangeFillEnabled) {
                      setState(() => _selectedDay = day);
                      return;
                    }

                    if (_rangeStartDay == null) {
                      setState(() {
                        _rangeStartDay = day;
                        _selectedDay = day;
                      });
                      return;
                    }

                    final start = _rangeStartDay!;
                    _rangeStartDay = null;
                    _applyTemplateToRange(startDay: start, endDay: day);
                  },
                  child: Container(
                    margin: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.grey.shade400),
                      color: isSelected ? Colors.blue.withOpacity(0.12) : null,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          "$day",
                          style: TextStyle(
                            fontWeight: isSelected
                                ? FontWeight.bold
                                : FontWeight.normal,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          "${_workedFor(day).toStringAsFixed(1)}h",
                          style: TextStyle(
                            fontSize: 11,
                            color: below ? Colors.red : null,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),

          const SizedBox(height: 12),
          const Divider(),
          const SizedBox(height: 8),

          Text(
            "Day $_selectedDay",
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),

          Row(
            children: [
              Text("Worked: ${worked.toStringAsFixed(1)}h"),
              const SizedBox(width: 16),
              Text(
                "Rest: ${rest.toStringAsFixed(1)}h",
                style: TextStyle(
                  color: belowMin ? Colors.red[700] : Colors.green[700],
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          Text(
            p1.spansMidnight
                ? "Period 1: ${_fmt(p1.start)} → ${_fmt(p1.end)} (next day)"
                : "Period 1: ${_fmt(p1.start)} → ${_fmt(p1.end)}",
          ),

          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text("Period 1 spans midnight"),
            value: p1.spansMidnight,
            onChanged: (val) {
              setState(() {
                final periodsNow = _periodsFor(_selectedDay);
                final newP1 = periodsNow[0].copyWith(spansMidnight: val);

                final updated = <WorkPeriod>[newP1];
                if (periodsNow.length == 2) updated.add(periodsNow[1]);
                _work[_selectedDay] = updated;

                _markDirty(_selectedDay);

                if (!_belowMinRest(_selectedDay)) _reasons.remove(_selectedDay);
              });
            },
          ),

          if (!p1.spansMidnight)
            RangeSlider(
              values: RangeValues(p1.start, p1.end),
              min: 0.0,
              max: 24.0,
              divisions: 96,
              labels: RangeLabels(_fmt(p1.start), _fmt(p1.end)),
              onChanged: (v) => _setPeriod1(v),
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text("Start: ${_fmt(p1.start)}"),
                Slider(
                  value: p1.start,
                  min: 0.0,
                  max: 24.0,
                  divisions: 96,
                  label: _fmt(p1.start),
                  onChanged: (v) {
                    setState(() {
                      final periodsNow = _periodsFor(_selectedDay);
                      final newP1 = periodsNow[0].copyWith(start: v);

                      final updated = <WorkPeriod>[newP1];
                      if (periodsNow.length == 2) updated.add(periodsNow[1]);
                      _work[_selectedDay] = updated;

                      _markDirty(_selectedDay);

                      if (!_belowMinRest(_selectedDay))
                        _reasons.remove(_selectedDay);
                    });
                  },
                ),
                Text("End next day: ${_fmt(p1.end)}"),
                Slider(
                  value: p1.end,
                  min: 0.0,
                  max: 24.0,
                  divisions: 96,
                  label: _fmt(p1.end),
                  onChanged: (v) {
                    setState(() {
                      final periodsNow = _periodsFor(_selectedDay);
                      final newP1 = periodsNow[0].copyWith(end: v);

                      final updated = <WorkPeriod>[newP1];
                      if (periodsNow.length == 2) updated.add(periodsNow[1]);
                      _work[_selectedDay] = updated;

                      _markDirty(_selectedDay);

                      if (!_belowMinRest(_selectedDay))
                        _reasons.remove(_selectedDay);
                    });
                  },
                ),
              ],
            ),

          const SizedBox(height: 8),

          if (!hasP2)
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: _addSecondPeriod,
                icon: const Icon(Icons.add),
                label: const Text("Add second period"),
              ),
            ),

          if (hasP2 && p2 != null) ...[
            const Divider(),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  p2.spansMidnight
                      ? "Period 2: ${_fmt(p2.start)} → ${_fmt(p2.end)} (next day)"
                      : "Period 2: ${_fmt(p2.start)} → ${_fmt(p2.end)}",
                ),
                TextButton.icon(
                  onPressed: _removeSecondPeriod,
                  icon: const Icon(Icons.close),
                  label: const Text("Remove"),
                ),
              ],
            ),

            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text("Period 2 spans midnight"),
              value: p2.spansMidnight,
              onChanged: (val) {
                setState(() {
                  final periodsNow = _periodsFor(_selectedDay);
                  if (periodsNow.length != 2) return;

                  final newP2 = periodsNow[1].copyWith(spansMidnight: val);
                  _work[_selectedDay] = [periodsNow[0], newP2];

                  _markDirty(_selectedDay);

                  if (!_belowMinRest(_selectedDay))
                    _reasons.remove(_selectedDay);
                });
              },
            ),

            if (!p2.spansMidnight)
              RangeSlider(
                values: RangeValues(p2.start, p2.end),
                min: 0.0,
                max: 24.0,
                divisions: 96,
                labels: RangeLabels(_fmt(p2.start), _fmt(p2.end)),
                onChanged: (v) => _setPeriod2(v),
              )
            else
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text("Start: ${_fmt(p2.start)}"),
                  Slider(
                    value: p2.start,
                    min: 0.0,
                    max: 24.0,
                    divisions: 96,
                    label: _fmt(p2.start),
                    onChanged: (v) {
                      setState(() {
                        final periodsNow = _periodsFor(_selectedDay);
                        if (periodsNow.length != 2) return;

                        final newP2 = periodsNow[1].copyWith(start: v);
                        _work[_selectedDay] = [periodsNow[0], newP2];

                        _markDirty(_selectedDay);

                        if (!_belowMinRest(_selectedDay))
                          _reasons.remove(_selectedDay);
                      });
                    },
                  ),
                  Text("End next day: ${_fmt(p2.end)}"),
                  Slider(
                    value: p2.end,
                    min: 0.0,
                    max: 24.0,
                    divisions: 96,
                    label: _fmt(p2.end),
                    onChanged: (v) {
                      setState(() {
                        final periodsNow = _periodsFor(_selectedDay);
                        if (periodsNow.length != 2) return;

                        final newP2 = periodsNow[1].copyWith(end: v);
                        _work[_selectedDay] = [periodsNow[0], newP2];

                        _markDirty(_selectedDay);

                        if (!_belowMinRest(_selectedDay))
                          _reasons.remove(_selectedDay);
                      });
                    },
                  ),
                ],
              ),
          ],

          const SizedBox(height: 10),

          if (belowMin) ...[
            Text(
              "Below minimum rest (${minRest}h). Please provide a reason.",
              style: TextStyle(
                color: Colors.red[700],
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller:
                  TextEditingController(text: _reasons[_selectedDay] ?? "")
                    ..selection = TextSelection.fromPosition(
                      TextPosition(
                        offset: (_reasons[_selectedDay] ?? "").length,
                      ),
                    ),
              decoration: const InputDecoration(
                labelText: "Reason for deviation",
                border: OutlineInputBorder(),
              ),
              onChanged: (t) {
                _reasons[_selectedDay] = t;
                _markDirty(_selectedDay);
              },
            ),
          ],

          const SizedBox(height: 16),
          const Divider(),

          if (isCaptain) ...[
            ElevatedButton(
              onPressed: _saveLocalDraft,
              child: const Text("Save (Captain personal record)"),
            ),
          ] else ...[
            ElevatedButton(
              onPressed: _canSubmitCrew() ? _submitToCaptain : null,
              child: const Text("Submit to Captain"),
            ),
          ],
        ],
      ),
    );
  }
}
