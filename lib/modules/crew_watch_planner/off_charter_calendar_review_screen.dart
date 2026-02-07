import 'package:flutter/material.dart';

import '../../core/current_user.dart';
import '../crew_list/crew_list_models.dart';
import '../crew_list/crew_list_repo.dart';
import 'planner_repo.dart';
import 'planner_models.dart';
import '../../screens/templates/document_templates_screen.dart';

@immutable
class _DragWatchPayload {
  final String periodId;
  final String dayKey;
  final String fromCrewId;
  final bool isEngineering;

  const _DragWatchPayload({
    required this.periodId,
    required this.dayKey,
    required this.fromCrewId,
    required this.isEngineering,
  });
}

class OffCharterCalendarReviewScreen extends StatefulWidget {
  final PlannerPeriod period;

  const OffCharterCalendarReviewScreen({super.key, required this.period});

  @override
  State<OffCharterCalendarReviewScreen> createState() =>
      _OffCharterCalendarReviewScreenState();
}

class _OffCharterCalendarReviewScreenState
    extends State<OffCharterCalendarReviewScreen> {
  late List<DateTime> _days;

  @override
  void initState() {
    super.initState();
    _days = _buildDays(widget.period.start, widget.period.end);
  }

  List<DateTime> _buildDays(DateTime start, DateTime end) {
    final s = DateTime(start.year, start.month, start.day);
    final e = DateTime(end.year, end.month, end.day);
    final out = <DateTime>[];
    var d = s;
    while (!d.isAfter(e)) {
      out.add(d);
      d = d.add(const Duration(days: 1));
    }
    return out;
  }

  String _dayKey(DateTime d) => PlannerRepo.dateKey(d);

  String _fmtDay(DateTime d) =>
      "${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}";

  Future<void> _openPdfTemplates() async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const DocumentTemplatesScreen()));
  }

  Future<void> _printPdf() async {
    // TODO: will generate + share/print a PDF using the selected template
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text("PDF export: wiring next.")));
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([
        PlannerRepo.instance,
        CrewListRepo.instance,
      ]),
      builder: (_, __) {
        // Eligible crew (match the SAME rules as off-charter planning screen)
        final includeCaptain = PlannerRepo.instance.offIncludeCaptain(
          widget.period.id,
        );

        bool isCaptain(CrewMember c) {
          final p = c.position.trim().toLowerCase();
          return p == "captain" || p.contains("captain");
        }

        bool eligibleBase(CrewMember c) {
          if (!c.isActive) return false;
          if (!c.isOnBoard) return false;
          if (c.isOnLeave) return false;
          if (!c.watchEligible) return false;
          if (!includeCaptain && isCaptain(c)) return false;
          return true;
        }

        // (removed) people list now uses the same eligibility rules as planning screen
        final people =
            CrewListRepo.instance
                .getAll(includeInactive: true)
                .where(eligibleBase)
                .toList()
              ..sort((a, b) => a.fullName.compareTo(b.fullName));

        // -----------------------------
        // Normalize stored assignment values so they match CrewMember.id
        // (Some older saves store full names instead of IDs)
        // -----------------------------
        final idByName = <String, String>{};
        for (final c in people) {
          idByName[c.fullName.trim()] = c.id;
        }

        String normalizeCrewValue(String v) {
          final vv = v.trim();
          // already an ID?
          if (people.any((c) => c.id == vv)) return vv;
          // stored as full name?
          return idByName[vv] ?? vv;
        }

        // Off-charter maps already used elsewhere in your app
        final rawMain = PlannerRepo.instance.offMainAssignments(
          widget.period.id,
        );
        final rawPunish = PlannerRepo.instance.offPunishments(widget.period.id);
        final rawEng = PlannerRepo.instance.offEngineeringAssignments(
          widget.period.id,
        );

        // Normalize to crew IDs where possible
        final main = <String, String>{};
        rawMain.forEach((k, v) {
          main[k] = normalizeCrewValue(v);
        });

        final eng = <String, String>{};
        rawEng.forEach((k, v) {
          eng[k] = normalizeCrewValue(v);
        });

        final punish = <String, List<String>>{};
        rawPunish.forEach((k, list) {
          punish[k] = list.map(normalizeCrewValue).toList(growable: false);
        });

        final approved = PlannerRepo.instance.isOffCharterApproved(
          widget.period.id,
        );
        final submitted = PlannerRepo.instance.isOffCharterSubmitted(
          widget.period.id,
        );

        // Needed for logic below
        final separateEng = PlannerRepo.instance.offSeparateEngineering(
          widget.period.id,
        );

        // Split pools used below
        final peopleMain = people
            .where(
              (c) => !separateEng || c.department != Department.engineering,
            )
            .toList(growable: false);

        final peopleEng = people
            .where((c) => c.department == Department.engineering)
            .toList(growable: false);

        // Name used below
        final engAssignments = eng;

        final me = CurrentUser.instance;
        final isEngineeringUser = me.department == Department.engineering;

        // ------------------------------------------------------------------
        // EDIT PERMISSIONS (Captain + FO)
        // - Captain always allowed (unless locked)
        // - FO allowed only when Captain enables it + period is approved for FO edits
        // NOTE: repo-side toggles/approval checks are fetched dynamically so this file
        // won't break if you haven't added them yet.
        // ------------------------------------------------------------------
        final bool isCaptainUser = me.isCaptain;

        // If you already have a property like me.isFirstOfficer, this will pick it up.
        // If not, it safely defaults to false.
        final bool isFirstOfficerUser = (() {
          try {
            return (me as dynamic).isFirstOfficer == true;
          } catch (_) {
            return false;
          }
        })();

        // Captain settings toggle (dynamic so no compile break)
        final bool allowCaptainFoEdits = (() {
          try {
            return (PlannerRepo.instance as dynamic)
                    .captainAllowOffCharterEdits ==
                true;
          } catch (_) {
            return false;
          }
        })();

        // Period-level approval for FO edits (dynamic so no compile break)
        final bool foEditsApprovedForPeriod = (() {
          try {
            return (PlannerRepo.instance as dynamic).isOffCharterFoEditApproved(
                  widget.period.id,
                ) ==
                true;
          } catch (_) {
            return false;
          }
        })();

        final bool canEditOffCharter =
            !approved &&
            (isCaptainUser ||
                (isFirstOfficerUser &&
                    allowCaptainFoEdits &&
                    foEditsApprovedForPeriod));

        // Decide ordering: engineering first for engineers (when separateEng is ON)
        final showEngFirst = separateEng && isEngineeringUser;

        Future<void> onGivePunishment(DateTime day, String crewId) async {
          if (approved) return;

          final ok = await showDialog<bool>(
            context: context,
            builder: (_) => AlertDialog(
              title: const Text("Assign punishment watch"),
              content: Text(
                "This will assign punishment watch on ${_dayKey(day)} "
                "and bump all subsequent watch days down by 1.\n\nContinue?",
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: const Text("Cancel"),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  child: const Text("Assign"),
                ),
              ],
            ),
          );

          if (ok != true) return;

          final changes = PlannerRepo.instance
              .assignPunishmentAndBumpOffCharter(
                periodId: widget.period.id,
                punishmentDay: day,
                punishmentCrewId: crewId,
              );

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                "Punishment assigned. ${changes.length} assignment(s) shifted.",
              ),
            ),
          );
        }

        Future<void> onMoveMainWatch({
          required String dayKey,
          required String fromCrewId,
          required String toCrewId,
        }) async {
          if (!canEditOffCharter) return;
          if (fromCrewId == toCrewId) return;

          final date = DateTime.parse(dayKey);

          PlannerRepo.instance.setOffMainAssignment(
            periodId: widget.period.id,
            date: date,
            crewId: toCrewId,
          );

          // Notification hook (safe no-op until implemented)
          try {
            (PlannerRepo.instance as dynamic).notifyOffCharterWatchMoved(
              periodId: widget.period.id,
              dayKey: dayKey,
              fromCrewId: fromCrewId,
              toCrewId: toCrewId,
              isEngineering: false,
            );
          } catch (_) {}

          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text("Watch moved for $dayKey")));
        }

        Future<void> onMoveEngineeringWatch({
          required String dayKey,
          required String fromCrewId,
          required String toCrewId,
        }) async {
          if (!canEditOffCharter) return;
          if (fromCrewId == toCrewId) return;

          final date = DateTime.parse(dayKey);

          PlannerRepo.instance.setOffEngineeringAssignment(
            periodId: widget.period.id,
            date: date,
            crewId: toCrewId,
          );

          try {
            (PlannerRepo.instance as dynamic).notifyOffCharterWatchMoved(
              periodId: widget.period.id,
              dayKey: dayKey,
              fromCrewId: fromCrewId,
              toCrewId: toCrewId,
              isEngineering: true,
            );
          } catch (_) {}

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text("Engineering watch moved for $dayKey")),
          );
        }

        return Scaffold(
          appBar: AppBar(
            title: const Text("Off-charter • Review calendar"),
            actions: [
              if (approved) ...[
                IconButton(
                  tooltip: "PDF templates",
                  icon: const Icon(Icons.picture_as_pdf_outlined),
                  onPressed: _openPdfTemplates,
                ),
                IconButton(
                  tooltip: "Print / Export PDF",
                  icon: const Icon(Icons.print),
                  onPressed: _printPdf,
                ),
              ],
            ],
          ),
          body: Column(
            children: [
              _LegendRow(),
              const Divider(height: 1),

              Expanded(
                child:
                    (peopleMain.isEmpty && (!separateEng || peopleEng.isEmpty))
                    ? const Center(child: Text("No eligible crew found."))
                    : ListView(
                        children: [
                          if (separateEng && showEngFirst) ...[
                            const Padding(
                              padding: EdgeInsets.fromLTRB(12, 12, 12, 8),
                              child: Text(
                                "Engineering watch rota",
                                style: TextStyle(fontWeight: FontWeight.w800),
                              ),
                            ),
                            _OffCharterEngineeringGrid(
                              crew: peopleEng,
                              days: _days,
                              engineeringAssignments: engAssignments,
                              dayKey: _dayKey,
                              dayLabel: _fmtDay,
                              isLocked: approved,
                              canEdit: canEditOffCharter,
                              periodId: widget.period.id,
                              onMoveWatch: onMoveEngineeringWatch,
                            ),
                            const SizedBox(height: 12),
                          ],

                          const Padding(
                            padding: EdgeInsets.fromLTRB(12, 12, 12, 8),
                            child: Text(
                              "Main watch rota",
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
                          ),
                          _OffCharterGrid(
                            crew: peopleMain,
                            days: _days,
                            mainAssignments: main,
                            punishments: punish,
                            dayKey: _dayKey,
                            dayLabel: _fmtDay,
                            isLocked: approved,
                            canEdit: canEditOffCharter,
                            periodId: widget.period.id,
                            onGivePunishment: (day, crewId) =>
                                onGivePunishment(day, crewId),
                            onMoveWatch: onMoveMainWatch,
                          ),

                          if (separateEng && !showEngFirst) ...[
                            const SizedBox(height: 12),
                            const Padding(
                              padding: EdgeInsets.fromLTRB(12, 12, 12, 8),
                              child: Text(
                                "Engineering watch rota",
                                style: TextStyle(fontWeight: FontWeight.w800),
                              ),
                            ),
                            _OffCharterGrid(
                              crew: peopleMain,
                              days: _days,
                              mainAssignments: main,
                              punishments: punish,
                              dayKey: _dayKey,
                              dayLabel: _fmtDay,
                              isLocked: approved,
                              canEdit: canEditOffCharter,
                              periodId: widget.period.id,
                              onGivePunishment: (day, crewId) =>
                                  onGivePunishment(day, crewId),
                              onMoveWatch: onMoveMainWatch,
                            ),
                          ],
                        ],
                      ),
              ),

              if (CurrentUser.instance.isCaptain && !approved)
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                    child: SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        icon: const Icon(Icons.verified),
                        label: const Text("Approve"),
                        onPressed: submitted
                            ? () {
                                PlannerRepo.instance.approveOffCharter(
                                  widget.period.id,
                                );
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text("Off-charter plan approved."),
                                  ),
                                );
                              }
                            : null,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _LegendRow extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    Widget chip(Color c, String t) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: c,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 6),
        Text(t),
      ],
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: Wrap(
        spacing: 14,
        runSpacing: 8,
        children: [
          chip(Colors.blue.shade300, "Watch day"),
          chip(Colors.red.shade300, "Punishment"),
          chip(Colors.grey.shade200, "No watch"),
        ],
      ),
    );
  }
}

class _OffCharterGrid extends StatelessWidget {
  final List<CrewMember> crew;
  final List<DateTime> days;

  final Map<String, String> mainAssignments; // dateKey -> crewId
  final Map<String, List<String>> punishments; // dateKey -> [crewId...]

  final String Function(DateTime) dayKey;
  final String Function(DateTime) dayLabel;

  final bool isLocked;
  final bool canEdit;

  final String periodId;

  final Future<void> Function({
    required String dayKey,
    required String fromCrewId,
    required String toCrewId,
  })
  onMoveWatch;

  final Future<void> Function(DateTime day, String crewId) onGivePunishment;

  const _OffCharterGrid({
    required this.crew,
    required this.days,
    required this.mainAssignments,
    required this.punishments,
    required this.dayKey,
    required this.dayLabel,
    required this.isLocked,
    required this.canEdit,
    required this.periodId,
    required this.onMoveWatch,
    required this.onGivePunishment,
  });

  bool _matchesCrew(CrewMember c, String? stored) {
    if (stored == null) return false;
    final v = stored.trim();
    return v == c.id || v == c.fullName.trim();
  }

  @override
  Widget build(BuildContext context) {
    const nameColWidth = 160.0;
    const cellW = 44.0;
    const cellH = 34.0;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: SizedBox(
        width: nameColWidth + (days.length * cellW),
        child: Column(
          children: [
            // Header row (days)
            Container(
              height: 34,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                border: const Border(bottom: BorderSide(width: 1)),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: nameColWidth,
                    child: const Padding(
                      padding: EdgeInsets.only(left: 12),
                      child: Text(
                        "Crew",
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  ...days.map((d) {
                    return SizedBox(
                      width: cellW,
                      child: Center(
                        child: Text(
                          dayLabel(d),
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ],
              ),
            ),

            SizedBox(
              height: 520,
              child: ListView.builder(
                itemCount: crew.length,
                itemBuilder: (_, row) {
                  final c = crew[row];

                  return SizedBox(
                    height: cellH,
                    child: Row(
                      children: [
                        SizedBox(
                          width: nameColWidth,
                          child: Padding(
                            padding: const EdgeInsets.only(left: 12),
                            child: Text(
                              c.fullName,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),

                        ...days.map((d) {
                          final dk = dayKey(d);
                          final assignedCrewId = mainAssignments[dk];
                          final isWatch = _matchesCrew(c, assignedCrewId);
                          final isPun = (punishments[dk] ?? const []).any(
                            (v) => _matchesCrew(c, v),
                          );

                          return _DraggableDayCell(
                            width: cellW,
                            height: cellH,
                            isLocked: isLocked,
                            canEdit: canEdit,
                            isSelectedForWatch: isWatch,
                            isPunishment: isPun,
                            payload: (isWatch && assignedCrewId != null)
                                ? _DragWatchPayload(
                                    periodId: periodId,
                                    dayKey: dk,
                                    fromCrewId: assignedCrewId.trim(),
                                    isEngineering: false,
                                  )
                                : null,
                            onAcceptDrop: (payload) async {
                              await onMoveWatch(
                                dayKey: payload.dayKey,
                                fromCrewId: payload.fromCrewId,
                                toCrewId: c.id,
                              );
                            },
                            onLongPress: () => onGivePunishment(d, c.id),
                          );
                        }).toList(),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DraggableDayCell extends StatelessWidget {
  final double width;
  final double height;

  final bool isSelectedForWatch;
  final bool isPunishment;

  final bool isLocked;
  final bool canEdit;

  // If null -> not draggable (only watch cells should be draggable)
  final _DragWatchPayload? payload;

  final Future<void> Function(_DragWatchPayload payload) onAcceptDrop;

  final VoidCallback onLongPress;

  const _DraggableDayCell({
    required this.width,
    required this.height,
    required this.isSelectedForWatch,
    required this.isPunishment,
    required this.isLocked,
    required this.canEdit,
    required this.payload,
    required this.onAcceptDrop,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    Color bg = Colors.grey.shade200;
    if (isSelectedForWatch) bg = Colors.blue.shade300;
    if (isPunishment) bg = Colors.red.shade300;

    final canDrag = !isLocked && canEdit && payload != null;

    final baseCell = GestureDetector(
      onLongPress: isLocked ? null : onLongPress,
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: bg,
          border: Border.all(color: Colors.black12, width: 0.5),
        ),
      ),
    );

    // Always allow drop targets if editable; dropping a watch onto another crew row reassigns that day.
    Widget target = DragTarget<_DragWatchPayload>(
      onWillAccept: (p) {
        if (isLocked) return false;
        if (!canEdit) return false;
        if (p == null) return false;
        // only allow same type (main->main)
        if (p.isEngineering) return false;
        // don’t accept drop onto punishment cell to reduce accidents
        if (isPunishment) return false;
        return true;
      },
      onAccept: (p) => onAcceptDrop(p),
      builder: (context, candidate, rejected) {
        return baseCell;
      },
    );

    if (!canDrag) return target;

    return Draggable<_DragWatchPayload>(
      data: payload!,
      feedback: Material(
        color: Colors.transparent,
        child: Opacity(opacity: 0.85, child: baseCell),
      ),
      childWhenDragging: Opacity(opacity: 0.35, child: target),
      child: target,
    );
  }
}

class _OffCharterEngineeringGrid extends StatelessWidget {
  final List<CrewMember> crew;
  final List<DateTime> days;

  final Map<String, String> engineeringAssignments; // dateKey -> crewId
  final String Function(DateTime) dayKey;
  final String Function(DateTime) dayLabel;
  final bool canEdit;
  final String periodId;
  final Future<void> Function({
    required String dayKey,
    required String fromCrewId,
    required String toCrewId,
  })
  onMoveWatch;

  // ✅ Passed by caller in your file; kept to fix current error (not used)
  final bool isLocked;

  const _OffCharterEngineeringGrid({
    required this.crew,
    required this.days,
    required this.engineeringAssignments,
    required this.dayKey,
    required this.dayLabel,
    required this.isLocked,
    required this.canEdit,
    required this.periodId,
    required this.onMoveWatch,
  });

  bool _matchesCrew(CrewMember c, String? stored) {
    if (stored == null) return false;
    final v = stored.trim();
    return v == c.id || v == c.fullName.trim();
  }

  @override
  Widget build(BuildContext context) {
    const nameColWidth = 160.0;
    const cellW = 44.0;
    const cellH = 34.0;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: SizedBox(
        width: nameColWidth + (days.length * cellW),
        child: Column(
          children: [
            // Header row
            Container(
              height: 34,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                border: const Border(bottom: BorderSide(width: 1)),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: nameColWidth,
                    child: const Padding(
                      padding: EdgeInsets.only(left: 12),
                      child: Text(
                        "Engineering",
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  for (final d in days)
                    SizedBox(
                      width: cellW,
                      child: Center(
                        child: Text(
                          dayLabel(d),
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),

            SizedBox(
              height: 520,
              child: ListView.builder(
                itemCount: crew.length,
                itemBuilder: (_, row) {
                  final c = crew[row];
                  return SizedBox(
                    height: cellH,
                    child: Row(
                      children: [
                        SizedBox(
                          width: nameColWidth,
                          child: Padding(
                            padding: const EdgeInsets.only(left: 12),
                            child: Text(
                              c.fullName,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                        ...days.map((d) {
                          final dk = dayKey(d);
                          final assignedCrewId = engineeringAssignments[dk];
                          final isWatch = _matchesCrew(c, assignedCrewId);

                          return _EngineeringDraggableDayCell(
                            width: cellW,
                            height: cellH,
                            isSelectedForWatch: isWatch,
                            isWeekend:
                                d.weekday == DateTime.saturday ||
                                d.weekday == DateTime.sunday,
                            isLocked: isLocked,
                            canEdit: canEdit,
                            payload: (isWatch && assignedCrewId != null)
                                ? _DragWatchPayload(
                                    periodId: periodId,
                                    dayKey: dk,
                                    fromCrewId: assignedCrewId.trim(),
                                    isEngineering: true,
                                  )
                                : null,
                            onAcceptDrop: (payload) async {
                              await onMoveWatch(
                                dayKey: payload.dayKey,
                                fromCrewId: payload.fromCrewId,
                                toCrewId: c.id,
                              );
                            },
                          );
                        }).toList(),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EngineeringDraggableDayCell extends StatelessWidget {
  final double width;
  final double height;

  final bool isSelectedForWatch;
  final bool isWeekend;

  final bool isLocked;
  final bool canEdit;

  final _DragWatchPayload? payload;

  final Future<void> Function(_DragWatchPayload payload) onAcceptDrop;

  const _EngineeringDraggableDayCell({
    required this.width,
    required this.height,
    required this.isSelectedForWatch,
    required this.isWeekend,
    required this.isLocked,
    required this.canEdit,
    required this.payload,
    required this.onAcceptDrop,
  });

  @override
  Widget build(BuildContext context) {
    Color bg = Colors.grey.shade200;

    if (isSelectedForWatch) {
      bg = isWeekend ? Colors.orange.shade400 : Colors.blue.shade300;
    }

    final baseCell = Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: bg,
        border: Border.all(color: Colors.black12, width: 0.5),
      ),
    );

    final canDrag = !isLocked && canEdit && payload != null;

    Widget target = DragTarget<_DragWatchPayload>(
      onWillAccept: (p) {
        if (isLocked) return false;
        if (!canEdit) return false;
        if (p == null) return false;
        // only allow same type (eng->eng)
        if (!p.isEngineering) return false;
        return true;
      },
      onAccept: (p) => onAcceptDrop(p),
      builder: (_, __, ___) => baseCell,
    );

    if (!canDrag) return target;

    return Draggable<_DragWatchPayload>(
      data: payload!,
      feedback: Material(
        color: Colors.transparent,
        child: Opacity(opacity: 0.85, child: baseCell),
      ),
      childWhenDragging: Opacity(opacity: 0.35, child: target),
      child: target,
    );
  }
}
