// lib/modules/crew_watch_planner/charter_day_template_editor_screen.dart

import 'package:flutter/material.dart';
import '../crew_list/crew_list_models.dart';
import 'planner_models.dart';
import 'planner_repo.dart';

class CharterDayTemplateEditorScreen extends StatefulWidget {
  final DepartmentPlan deptPlan;
  final bool readOnly;

  const CharterDayTemplateEditorScreen({
    super.key,
    required this.deptPlan,
    required this.readOnly,
  });

  @override
  State<CharterDayTemplateEditorScreen> createState() =>
      _CharterDayTemplateEditorScreenState();
}

class _CharterDayTemplateEditorScreenState
    extends State<CharterDayTemplateEditorScreen> {
  late CharterDayTemplate _template;
  late final Map<CharterSlotType, TextEditingController> _reqControllers;

  // Crew required per slot type (set via UI below calendar)
  final Map<CharterSlotType, int> _requiredCrewByType = {
    CharterSlotType.busy: 0,
    CharterSlotType.quiet: 0,
    CharterSlotType.night: 0,
    CharterSlotType.normal: 0,
  };

  static const int _stepMinutes = 30;
  static const double _cellW = 44; // 30-min cell width
  static const double _rowH = 44; // row height
  static const double _typeLabelW = 110;
  static const double _hourHeaderH = 34;

  // paint mode (drag)
  CharterSlotType? _paintType;
  int? _paintMinute;
  bool? _paintValue; // true = fill, false = erase

  @override
  void initState() {
    super.initState();
    _template = PlannerRepo.instance.getOrCreateCharterTemplate(
      deptPlan: widget.deptPlan,
    );

    _seedRequiredCrewFromExistingTemplate(_template);

    _reqControllers = {
      for (final t in CharterSlotType.values)
        t: TextEditingController(
          text: (_requiredCrewByType[t] ?? 0).toString(),
        ),
    };
  }

  @override
  void dispose() {
    for (final c in _reqControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  String _slotId() => DateTime.now().microsecondsSinceEpoch.toRadixString(16);

  String _fmtHm(int minutes) {
    final h = (minutes ~/ 60).clamp(0, 23);
    final m = (minutes % 60).clamp(0, 59);
    return "${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}";
  }

  int _snapMinute(int minutes) {
    final m = minutes.clamp(0, 1440);
    return (m ~/ _stepMinutes) * _stepMinutes;
  }

  int _minuteFromDx(double dx) {
    final col = (dx / _cellW).floor();
    return (col * _stepMinutes).clamp(0, 1440 - _stepMinutes);
  }

  // ---- template slot helpers (type-row based) ----

  List<CharterTimeSlot> _slotsForType(CharterSlotType t) =>
      _template.slots.where((s) => s.type == t).toList();

  CharterTimeSlot? _slotCoveringCell(CharterSlotType t, int cellStart) {
    final cellEnd = cellStart + _stepMinutes;
    for (final s in _slotsForType(t)) {
      final a = s.startMinutes.clamp(0, 1440);
      final b = s.endMinutes.clamp(0, 1440);

      final end = (s.spansMidnight && b <= a) ? 1440 : b;

      if (cellStart >= a && cellEnd <= end) return s;
    }
    return null;
  }

  // Merge touching/overlapping slots of same type into one, keeping max crew
  List<CharterTimeSlot> _mergeSameType(List<CharterTimeSlot> inSlots) {
    if (inSlots.isEmpty) return inSlots;
    final slots = List<CharterTimeSlot>.from(inSlots)
      ..sort((a, b) => a.startMinutes.compareTo(b.startMinutes));

    final out = <CharterTimeSlot>[];
    for (final s in slots) {
      if (out.isEmpty) {
        out.add(s);
        continue;
      }
      final last = out.last;

      // only auto-merge non-midnight for safety
      if (last.spansMidnight || s.spansMidnight) {
        out.add(s);
        continue;
      }

      final lastStart = last.startMinutes;
      final lastEnd = last.endMinutes;
      final sStart = s.startMinutes;
      final sEnd = s.endMinutes;

      final touchesOrOverlaps = sStart <= lastEnd && lastStart <= sEnd;
      if (touchesOrOverlaps) {
        out[out.length - 1] = CharterTimeSlot(
          id: last.id,
          type: last.type,
          startMinutes: (lastStart < sStart) ? lastStart : sStart,
          endMinutes: (lastEnd > sEnd) ? lastEnd : sEnd,
          spansMidnight: false,
          requiredCrew: (last.requiredCrew > s.requiredCrew)
              ? last.requiredCrew
              : s.requiredCrew,
        );
      } else {
        out.add(s);
      }
    }
    return out;
  }

  void _saveSlotsReplacingType(
    CharterSlotType t,
    List<CharterTimeSlot> nextTypeSlots,
  ) {
    final others = _template.slots.where((s) => s.type != t).toList();
    final merged = _mergeSameType(nextTypeSlots);

    setState(() {
      _template = CharterDayTemplate(
        id: _template.id,
        departmentPlanId: _template.departmentPlanId,
        slots: [...others, ...merged],
      );
    });
  }

  void _seedRequiredCrewFromExistingTemplate(CharterDayTemplate t) {
    int pick(CharterSlotType type) {
      final slots = t.slots.where((s) => s.type == type).toList();
      if (slots.isEmpty) return 0;

      // choose the most common requiredCrew, fallback to first
      final counts = <int, int>{};
      for (final s in slots) {
        counts[s.requiredCrew] = (counts[s.requiredCrew] ?? 0) + 1;
      }
      final sorted = counts.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      return sorted.first.key;
    }

    _requiredCrewByType[CharterSlotType.busy] = pick(CharterSlotType.busy);
    _requiredCrewByType[CharterSlotType.quiet] = pick(CharterSlotType.quiet);
    _requiredCrewByType[CharterSlotType.night] = pick(CharterSlotType.night);
    _requiredCrewByType[CharterSlotType.normal] = pick(CharterSlotType.normal);
  }

  Widget _crewReqRow(BuildContext context, CharterSlotType type) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              type.label,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 100,
            child: TextFormField(
              controller: _reqControllers[type],
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                isDense: true,
                border: OutlineInputBorder(),
              ),
              onChanged: (v) {
                final n = int.tryParse(v.trim());
                if (n == null) return;

                setState(() {
                  _requiredCrewByType[type] = n.clamp(0, 99);
                });
              },
            ),
          ),
        ],
      ),
    );
  }

  List<CharterTimeSlot> _fillNormalGaps({
    required List<CharterTimeSlot> marked,
    required int normalRequiredCrew,
  }) {
    final slots = List<CharterTimeSlot>.from(marked)
      ..sort((a, b) => a.startMinutes.compareTo(b.startMinutes));

    const totalCells = 48; // 24h in 30-min blocks
    final covered = List<bool>.filled(totalCells, false);

    void markRangeMinutes(int startMin, int endMin) {
      if (endMin == startMin) return;

      void mark(int a, int b) {
        final startCell = (a ~/ 30).clamp(0, totalCells);
        final endCell = ((b + 29) ~/ 30).clamp(0, totalCells); // ceil
        for (int i = startCell; i < endCell; i++) {
          if (i >= 0 && i < totalCells) covered[i] = true;
        }
      }

      if (endMin > startMin) {
        mark(startMin, endMin);
      } else {
        // spans midnight
        mark(startMin, 24 * 60);
        mark(0, endMin);
      }
    }

    for (final s in slots) {
      markRangeMinutes(s.startMinutes, s.endMinutes);
    }

    final normals = <CharterTimeSlot>[];
    int i = 0;
    while (i < totalCells) {
      if (covered[i]) {
        i++;
        continue;
      }
      final startCell = i;
      while (i < totalCells && !covered[i]) {
        i++;
      }
      final endCell = i;

      final startMinutes = startCell * 30;
      final endMinutes = endCell * 30;

      if (endMinutes > startMinutes) {
        normals.add(
          CharterTimeSlot(
            id: _slotId(),
            type: CharterSlotType.normal,
            startMinutes: startMinutes,
            endMinutes: endMinutes,
            spansMidnight: false,
            requiredCrew: normalRequiredCrew,
          ),
        );
      }
    }

    final out = <CharterTimeSlot>[...slots, ...normals]
      ..sort((a, b) => a.startMinutes.compareTo(b.startMinutes));

    return out;
  }

  void _persistTemplateSilently() {
    if (widget.readOnly) return;
    for (final t in CharterSlotType.values) {
      final txt = _reqControllers[t]?.text ?? "";
      final n = int.tryParse(txt.trim());
      if (n != null) _requiredCrewByType[t] = n.clamp(0, 99);
    }

    final normalReq = (_requiredCrewByType[CharterSlotType.normal] ?? 0).clamp(
      0,
      99,
    );

    // Apply requiredCrew defaults into slots
    final updatedSlots = _template.slots.map((s) {
      final def = (_requiredCrewByType[s.type] ?? s.requiredCrew).clamp(0, 99);
      return CharterTimeSlot(
        id: s.id,
        type: s.type,
        startMinutes: s.startMinutes,
        endMinutes: s.endMinutes,
        spansMidnight: s.spansMidnight,
        requiredCrew: def,
      );
    }).toList();

    // Auto-fill normal gaps (only if normalReq > 0)
    final withNormals = normalReq > 0
        ? _fillNormalGaps(marked: updatedSlots, normalRequiredCrew: normalReq)
        : updatedSlots;

    final next = CharterDayTemplate(
      id: _template.id,
      departmentPlanId: _template.departmentPlanId,
      slots: withNormals,
    );

    _template = next;

    PlannerRepo.instance.upsertCharterTemplate(
      deptPlanId: widget.deptPlan.id,
      template: next,
    );
  }

  void _saveTemplate() {
    if (widget.readOnly) return;

    setState(() {
      _persistTemplateSilently();
    });

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text("Day structure saved.")));
  }

  // Toggle one cell: if empty -> fill; if filled -> erase that cell from the block.
  void _toggleCell(CharterSlotType t, int cellStart, {bool? forceValue}) {
    if (widget.readOnly) return;

    final cellEnd = cellStart + _stepMinutes;
    final slots = _slotsForType(t);

    final covering = _slotCoveringCell(t, cellStart);
    final wantFill = forceValue ?? (covering == null);

    if (wantFill) {
      slots.add(
        CharterTimeSlot(
          id: _slotId(),
          type: t,
          startMinutes: cellStart,
          endMinutes: cellEnd,
          spansMidnight: false,
          requiredCrew: (_requiredCrewByType[t] ?? 1).clamp(0, 99),
        ),
      );
      _saveSlotsReplacingType(t, slots);
      return;
    }

    if (covering == null) return;

    final next = <CharterTimeSlot>[];
    for (final s in slots) {
      if (s.id != covering.id) {
        next.add(s);
        continue;
      }

      if (s.spansMidnight) {
        next.add(s);
        continue;
      }

      final a = s.startMinutes;
      final b = s.endMinutes;

      if (cellStart <= a && cellEnd >= b) {
        continue; // remove whole slot
      } else if (cellStart <= a) {
        final ns = a + _stepMinutes;
        if (b > ns) {
          next.add(
            CharterTimeSlot(
              id: s.id,
              type: s.type,
              startMinutes: ns,
              endMinutes: b,
              spansMidnight: false,
              requiredCrew: s.requiredCrew,
            ),
          );
        }
      } else if (cellEnd >= b) {
        final ne = b - _stepMinutes;
        if (ne > a) {
          next.add(
            CharterTimeSlot(
              id: s.id,
              type: s.type,
              startMinutes: a,
              endMinutes: ne,
              spansMidnight: false,
              requiredCrew: s.requiredCrew,
            ),
          );
        }
      } else {
        next.add(
          CharterTimeSlot(
            id: _slotId(),
            type: s.type,
            startMinutes: a,
            endMinutes: cellStart,
            spansMidnight: false,
            requiredCrew: s.requiredCrew,
          ),
        );
        next.add(
          CharterTimeSlot(
            id: _slotId(),
            type: s.type,
            startMinutes: cellEnd,
            endMinutes: b,
            spansMidnight: false,
            requiredCrew: s.requiredCrew,
          ),
        );
      }
    }

    _saveSlotsReplacingType(t, next);
  }

  CharterTimeSlot? _contiguousBlockAtCell(CharterSlotType t, int cellStart) {
    return _slotCoveringCell(t, cellStart);
  }

  Future<void> _editSlotDialog(CharterTimeSlot slot) async {
    if (widget.readOnly) return;

    bool spansMidnight = slot.spansMidnight;
    int requiredCrew = slot.requiredCrew;

    final result = await showDialog<CharterTimeSlot>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text("Edit ${slot.type.label}"),
        content: StatefulBuilder(
          builder: (context, setLocal) {
            final preview =
                "${slot.type.label} • ${_fmtHm(slot.startMinutes)}–${_fmtHm(slot.endMinutes)}${spansMidnight ? " (next day)" : ""}";
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Align(alignment: Alignment.centerLeft, child: Text(preview)),
                const SizedBox(height: 12),
                TextFormField(
                  initialValue: requiredCrew.toString(),
                  decoration: const InputDecoration(
                    labelText: "Required crew",
                    border: OutlineInputBorder(),
                  ),
                  keyboardType: TextInputType.number,
                  onChanged: (t) {
                    final n = int.tryParse(t.trim());
                    if (n != null)
                      setLocal(() => requiredCrew = n.clamp(0, 99));
                  },
                ),
                const SizedBox(height: 10),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text("Spans midnight"),
                  value: spansMidnight,
                  onChanged: (v) => setLocal(() => spansMidnight = v),
                ),
              ],
            );
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Cancel"),
          ),
          TextButton(
            onPressed: () => Navigator.pop(
              context,
              CharterTimeSlot(
                id: slot.id,
                type: slot.type,
                startMinutes: slot.startMinutes,
                endMinutes: slot.endMinutes,
                spansMidnight: slot.spansMidnight,
                requiredCrew: -1, // delete marker
              ),
            ),
            child: Text("Delete", style: TextStyle(color: Colors.red[700])),
          ),
          ElevatedButton(
            onPressed: () {
              final out = CharterTimeSlot(
                id: slot.id,
                type: slot.type,
                startMinutes: slot.startMinutes,
                endMinutes: slot.endMinutes,
                spansMidnight: spansMidnight,
                requiredCrew: requiredCrew,
              );
              Navigator.pop(context, out);
            },
            child: const Text("Save"),
          ),
        ],
      ),
    );

    if (result == null) return;

    final slots = _slotsForType(slot.type);

    if (result.requiredCrew == -1) {
      slots.removeWhere((s) => s.id == slot.id);
      _saveSlotsReplacingType(slot.type, slots);
      return;
    }

    final idx = slots.indexWhere((s) => s.id == slot.id);
    if (idx != -1) slots[idx] = result;
    _saveSlotsReplacingType(slot.type, slots);
  }

  // ---- paint (drag) support, still cell-by-cell ----

  void _paintStart(CharterSlotType t, int minute, bool value) {
    if (widget.readOnly) return;
    _paintType = t;
    _paintMinute = minute;
    _paintValue = value;
    _toggleCell(t, minute, forceValue: value);
  }

  void _paintMove(CharterSlotType t, int minute) {
    if (widget.readOnly) return;
    if (_paintType != t) return;
    if (_paintValue == null) return;
    if (_paintMinute == minute) return;
    _paintMinute = minute;
    _toggleCell(t, minute, forceValue: _paintValue);
  }

  void _paintEnd() {
    _paintType = null;
    _paintMinute = null;
    _paintValue = null;
  }

  @override
  Widget build(BuildContext context) {
    final types = <CharterSlotType>[
      CharterSlotType.night,
      ...CharterSlotType.values.where((t) => t != CharterSlotType.night),
    ];

    final totalCols = (1440 / _stepMinutes).round(); // 48 for 30-min
    final gridW = totalCols * _cellW + _typeLabelW;
    final gridH = types.length * _rowH + _hourHeaderH;

    return WillPopScope(
      onWillPop: () async {
        if (!widget.readOnly) {
          _persistTemplateSilently();
        }
        return true;
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text("Day structure • ${widget.deptPlan.department.label}"),
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.readOnly
                        ? "Read-only view."
                        : "Tap cells to fill/clear. Drag to paint.\nLong-press a filled area to edit crew count / spans-midnight, or delete the block.",
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),

                  // ✅ Calendar section with clear horizontal scrolling
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.swap_horiz, size: 18),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  "Scroll sideways to view the full 24h grid",
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),

                          // Horizontal scroll area (easy “grab” space)
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              decoration: BoxDecoration(
                                border: Border.all(color: Colors.grey.shade300),
                              ),
                              child: SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Padding(
                                  // padding gives a “handle” area for horizontal scrolling
                                  padding: const EdgeInsets.only(bottom: 2),
                                  child: SizedBox(
                                    width: gridW,
                                    height: gridH,
                                    child: Stack(
                                      children: [
                                        Positioned.fill(
                                          child: CustomPaint(
                                            painter: _ExcelGridPainter(
                                              stepMinutes: _stepMinutes,
                                              cellW: _cellW,
                                              rowH: _rowH,
                                              typeLabelW: _typeLabelW,
                                              hourHeaderH: _hourHeaderH,
                                              rowCount: types.length,
                                            ),
                                          ),
                                        ),

                                        // hour header text (top)
                                        Positioned(
                                          left: _typeLabelW,
                                          top: 0,
                                          right: 0,
                                          height: _hourHeaderH,
                                          child: Row(
                                            children: List.generate(totalCols, (
                                              i,
                                            ) {
                                              final minute = i * _stepMinutes;
                                              final show = minute % 60 == 0;
                                              return SizedBox(
                                                width: _cellW,
                                                height: _hourHeaderH,
                                                child: Align(
                                                  alignment:
                                                      Alignment.centerLeft,
                                                  child: show
                                                      ? Text(
                                                          _fmtHm(minute),
                                                          style:
                                                              const TextStyle(
                                                                fontSize: 11,
                                                                color: Colors
                                                                    .black54,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w600,
                                                              ),
                                                        )
                                                      : const SizedBox.shrink(),
                                                ),
                                              );
                                            }),
                                          ),
                                        ),

                                        // type labels (left)
                                        Positioned(
                                          left: 0,
                                          top: _hourHeaderH,
                                          width: _typeLabelW,
                                          bottom: 0,
                                          child: Column(
                                            children: [
                                              for (final t in types)
                                                SizedBox(
                                                  height: _rowH,
                                                  width: _typeLabelW,
                                                  child: Align(
                                                    alignment:
                                                        Alignment.centerLeft,
                                                    child: Padding(
                                                      padding:
                                                          const EdgeInsets.symmetric(
                                                            horizontal: 10,
                                                          ),
                                                      child: Text(
                                                        t.label,
                                                        style: TextStyle(
                                                          fontWeight:
                                                              FontWeight.w700,
                                                          color:
                                                              t ==
                                                                  CharterSlotType
                                                                      .night
                                                              ? Colors
                                                                    .indigo[800]
                                                              : Colors.black87,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),

                                        // tappable cells + filled overlays
                                        Positioned(
                                          left: _typeLabelW,
                                          top: _hourHeaderH,
                                          right: 0,
                                          bottom: 0,
                                          child: Column(
                                            children: List.generate(types.length, (
                                              row,
                                            ) {
                                              final t = types[row];
                                              return SizedBox(
                                                height: _rowH,
                                                child: Row(
                                                  children: List.generate(totalCols, (
                                                    col,
                                                  ) {
                                                    final minute =
                                                        col * _stepMinutes;
                                                    final snapped = _snapMinute(
                                                      minute,
                                                    );
                                                    final covering =
                                                        _slotCoveringCell(
                                                          t,
                                                          snapped,
                                                        );
                                                    final isFilled =
                                                        covering != null;

                                                    return GestureDetector(
                                                      behavior: HitTestBehavior
                                                          .opaque,
                                                      onTapDown: widget.readOnly
                                                          ? null
                                                          : (_) => _toggleCell(
                                                              t,
                                                              snapped,
                                                            ),
                                                      onLongPress:
                                                          widget.readOnly
                                                          ? null
                                                          : () {
                                                              final block =
                                                                  _contiguousBlockAtCell(
                                                                    t,
                                                                    snapped,
                                                                  );
                                                              if (block != null)
                                                                _editSlotDialog(
                                                                  block,
                                                                );
                                                            },
                                                      onPanStart:
                                                          widget.readOnly
                                                          ? null
                                                          : (_) {
                                                              final value =
                                                                  !isFilled;
                                                              _paintStart(
                                                                t,
                                                                snapped,
                                                                value,
                                                              );
                                                            },
                                                      onPanUpdate:
                                                          widget.readOnly
                                                          ? null
                                                          : (d) {
                                                              final local = d
                                                                  .localPosition
                                                                  .dx;
                                                              final m =
                                                                  _snapMinute(
                                                                    _minuteFromDx(
                                                                      local,
                                                                    ),
                                                                  );
                                                              _paintMove(t, m);
                                                            },
                                                      onPanEnd: widget.readOnly
                                                          ? null
                                                          : (_) => _paintEnd(),
                                                      onPanCancel:
                                                          widget.readOnly
                                                          ? null
                                                          : _paintEnd,
                                                      child: Container(
                                                        width: _cellW,
                                                        height: _rowH,
                                                        decoration: BoxDecoration(
                                                          color: isFilled
                                                              ? _tint(t)
                                                              : Colors
                                                                    .transparent,
                                                        ),
                                                      ),
                                                    );
                                                  }),
                                                ),
                                              );
                                            }),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 14),

                  // ✅ Crew required section (scrolls with page)
                  if (!widget.readOnly)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "Crew required per period",
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 10),
                            _crewReqRow(context, CharterSlotType.night),
                            _crewReqRow(context, CharterSlotType.busy),
                            _crewReqRow(context, CharterSlotType.quiet),
                            _crewReqRow(context, CharterSlotType.normal),
                            Text(
                              "Normal will auto-fill any unmarked time blocks when you save.",
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ),

                  const SizedBox(height: 14),

                  // ✅ Save button (scrolls with page)
                  if (!widget.readOnly)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            icon: const Icon(Icons.save),
                            label: const Text("Save day structure"),
                            onPressed: _saveTemplate,
                          ),
                        ),
                      ),
                    ),

                  const SizedBox(height: 18),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Color _tint(CharterSlotType t) {
    switch (t) {
      case CharterSlotType.night:
        return Colors.indigo.withOpacity(0.22);
      case CharterSlotType.busy:
        return Colors.orange.withOpacity(0.22);
      case CharterSlotType.normal:
        return Colors.blue.withOpacity(0.18);
      case CharterSlotType.quiet:
        return Colors.green.withOpacity(0.18);
    }
  }
}

class _ExcelGridPainter extends CustomPainter {
  final int stepMinutes;
  final double cellW;
  final double rowH;
  final double typeLabelW;
  final double hourHeaderH;
  final int rowCount;

  _ExcelGridPainter({
    required this.stepMinutes,
    required this.cellW,
    required this.rowH,
    required this.typeLabelW,
    required this.hourHeaderH,
    required this.rowCount,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final thin = Paint()
      ..color = Colors.black.withOpacity(0.08)
      ..strokeWidth = 1;

    final thick = Paint()
      ..color = Colors.black.withOpacity(0.14)
      ..strokeWidth = 1.2;

    final cols = (1440 / stepMinutes).round();

    // Vertical grid lines (time)
    for (int c = 0; c <= cols; c++) {
      final x = typeLabelW + (c * cellW);
      final minutes = c * stepMinutes;
      final p = (minutes % 60 == 0) ? thick : thin;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), p);
    }

    // Horizontal lines (rows + header)
    canvas.drawLine(
      Offset(0, hourHeaderH),
      Offset(size.width, hourHeaderH),
      thick,
    );

    for (int r = 0; r <= rowCount; r++) {
      final y = hourHeaderH + (r * rowH);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), thin);
    }

    // left divider
    canvas.drawLine(
      Offset(typeLabelW, 0),
      Offset(typeLabelW, size.height),
      thick,
    );
  }

  @override
  bool shouldRepaint(covariant _ExcelGridPainter oldDelegate) {
    return oldDelegate.stepMinutes != stepMinutes ||
        oldDelegate.cellW != cellW ||
        oldDelegate.rowH != rowH ||
        oldDelegate.typeLabelW != typeLabelW ||
        oldDelegate.hourHeaderH != hourHeaderH ||
        oldDelegate.rowCount != rowCount;
  }
}
