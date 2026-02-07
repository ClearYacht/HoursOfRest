// lib/modules/crew_list/crew_list_screen.dart

import 'package:flutter/material.dart';
import '../../core/current_user.dart';
import 'crew_list_models.dart';
import 'crew_list_repo.dart';
import 'crew_member_detail_screen.dart';
import 'crew_list_print_sheet.dart';
import 'crew_list_pdf_exporter.dart';
import '../../core/build_flags.dart';
import '../../apps/crew_list/crew_list_settings_hub_screen.dart';

class CrewListScreen extends StatefulWidget {
  const CrewListScreen({super.key});

  @override
  State<CrewListScreen> createState() => _CrewListScreenState();
}

enum _DeptFilterChoiceType { all, dept }

class _DeptFilterChoice {
  final _DeptFilterChoiceType type;
  final Department? dept;
  const _DeptFilterChoice.all() : type = _DeptFilterChoiceType.all, dept = null;
  const _DeptFilterChoice.dept(this.dept) : type = _DeptFilterChoiceType.dept;
}

class _CrewListScreenState extends State<CrewListScreen> {
  Department? _deptFilter;
  bool _includeInactive = false;

  String get _filterLabel {
    if (_deptFilter == null) return "All departments";
    return _deptFilter!.label;
  }

  Color _deptColor(Department d) {
    switch (d) {
      case Department.deck:
        return Colors.blue;
      case Department.engineering:
        return Colors.red;
      case Department.interior:
        return Colors.purple;
      case Department.galley:
        return Colors.orange;
      case Department.other:
        return Colors.grey;
    }
  }

  @override
  void initState() {
    super.initState();
    // ❌ No demo seeding in CrewList app release build
  }

  @override
  Widget build(BuildContext context) {
    final user = CurrentUser.instance;
    debugPrint(
      "CrewListScreen user.role='${user.role}' displayName='${user.displayName}' tf=${BuildFlags.testFlightSingleUser}",
    );

    final isCaptain = user.isCaptain;
    final isFirstOfficer = user.isFirstOfficer;
    final isHod = user.isHod;
    final isManagement = user.isManagement;

    // ✅ TestFlight single-user mode: always allow full access + printing
    final tf = BuildFlags.testFlightSingleUser;

    final canPrint = tf || isCaptain || isFirstOfficer;
    final canEdit = tf || isCaptain || isFirstOfficer;
    final canView = tf || canEdit || isHod || isManagement;

    if (!canView) {
      return Scaffold(
        appBar: AppBar(
          centerTitle: true,
          title: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                "Crew list",
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              Text(
                _filterLabel,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Colors.white.withOpacity(0.75),
                ),
              ),
            ],
          ),
        ),
        body: const Center(
          child: Text("You do not have access to the crew list."),
        ),
      );
    }

    final lockedDept = null; // HoDs can view full list
    final effectiveDept = lockedDept ?? _deptFilter;

    return AnimatedBuilder(
      animation: CrewListRepo.instance,
      builder: (_, __) {
        final allCrew = (effectiveDept == null)
            ? CrewListRepo.instance.getAll(includeInactive: _includeInactive)
            : CrewListRepo.instance.getByDepartment(
                effectiveDept!,
                includeInactive: _includeInactive,
              );

        // ✅ Top section: ONLY signed on (and NOT on leave)
        final signedOnCrew = allCrew
            .where((c) => c.isOnBoard && !c.isOnLeave)
            .toList(growable: false);

        // ✅ Bottom section: On leave
        final onLeaveCrew = allCrew
            .where((c) => c.isOnLeave)
            .toList(growable: false);

        return Scaffold(
          appBar: AppBar(
            centerTitle: true,
            title: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  "Crew list",
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
                Text(
                  _filterLabel,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Colors.white.withOpacity(0.75),
                  ),
                ),
              ],
            ),
            actions: [
              IconButton(
                tooltip: "Settings",
                icon: const Icon(Icons.settings),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const CrewListSettingsHubScreen(),
                    ),
                  );
                },
              ),
              if (canPrint)
                IconButton(
                  tooltip: "Print / Export PDF",
                  icon: const Icon(Icons.picture_as_pdf),
                  onPressed: () async {
                    final selection =
                        await showModalBottomSheet<CrewListPrintSelection>(
                          context: context,
                          showDragHandle: true,
                          isScrollControlled: true,
                          builder: (_) => const CrewListPrintSheet(),
                        );

                    if (!context.mounted) return;
                    if (selection == null) return;

                    // Give iOS time to fully dismiss the bottom sheet before opening Print UI
                    await Future.delayed(const Duration(milliseconds: 350));
                    if (!context.mounted) return;

                    try {
                      await CrewListPdfExporter.exportAndPrint(
                        context: context,
                        selection: selection,
                      );
                    } catch (e) {
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text("Print failed: $e")),
                      );
                    }
                  },
                ),
              if (lockedDept == null)
                PopupMenuButton<_DeptFilterChoice>(
                  tooltip: "Filter department",
                  onSelected: (choice) {
                    setState(() {
                      if (choice.type == _DeptFilterChoiceType.all) {
                        _deptFilter = null;
                      } else {
                        _deptFilter = choice.dept;
                      }
                    });
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem<_DeptFilterChoice>(
                      value: _DeptFilterChoice.all(),
                      child: Text("All departments"),
                    ),
                    ...Department.values.map(
                      (d) => PopupMenuItem<_DeptFilterChoice>(
                        value: _DeptFilterChoice.dept(d),
                        child: Text(d.label),
                      ),
                    ),
                  ],
                  icon: Icon(
                    Icons.filter_alt,
                    color: _deptFilter == null
                        ? Colors.white.withOpacity(0.6)
                        : Colors.white,
                  ),
                ),
              IconButton(
                tooltip: _includeInactive ? "Hide inactive" : "Show inactive",
                onPressed: () =>
                    setState(() => _includeInactive = !_includeInactive),
                icon: Icon(
                  _includeInactive ? Icons.visibility : Icons.visibility_off,
                ),
              ),
            ],
          ),
          floatingActionButton: canEdit
              ? FloatingActionButton(
                  onPressed: () async {
                    final created = await Navigator.of(context)
                        .push<CrewMember>(
                          MaterialPageRoute(
                            builder: (_) => CrewMemberDetailScreen(
                              mode: CrewMemberDetailMode.create,
                              lockedDepartment: lockedDept,
                            ),
                          ),
                        );

                    if (created != null) {
                      CrewListRepo.instance.add(created);
                    }
                  },
                  child: const Icon(Icons.add),
                )
              : null,
          body: (signedOnCrew.isEmpty && onLeaveCrew.isEmpty)
              ? const Center(child: Text("No crew members found."))
              : ListView(
                  children: [
                    const SizedBox(height: 6),

                    // ✅ HEADER: SIGNED ON
                    if (signedOnCrew.isNotEmpty) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                        child: Text(
                          "Signed on",
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                            color: Colors.black.withOpacity(0.70),
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                    ],

                    // -----------------------
                    // SIGNED ON (TOP LIST)
                    // -----------------------
                    ...signedOnCrew.map(
                      (c) => _crewTile(
                        context: context,
                        c: c,
                        lockedDept: lockedDept,
                        canEdit: canEdit,
                        deptColor: _deptColor,
                      ),
                    ),

                    // -----------------------
                    // ON LEAVE (BOTTOM LIST)
                    // -----------------------
                    if (onLeaveCrew.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                        child: Text(
                          "On leave",
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                            color: Colors.black.withOpacity(0.70),
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      ...onLeaveCrew.map(
                        (c) => _crewTile(
                          context: context,
                          c: c,
                          lockedDept: lockedDept,
                          canEdit: canEdit,
                          deptColor: _deptColor,
                        ),
                      ),
                    ],

                    const SizedBox(height: 10),
                  ],
                ),
        );
      },
    );
  }

  Widget _crewTile({
    required BuildContext context,
    required CrewMember c,
    required Department? lockedDept,
    required bool canEdit,
    required Color Function(Department) deptColor,
  }) {
    final deptLabel = (c.position.trim() == "Captain")
        ? "Captain"
        : c.department.label;

    final showPinStatus = canEdit;

    return InkWell(
      borderRadius: BorderRadius.circular(22),
      onTap: () async {
        final updated = await Navigator.of(context).push<CrewMember>(
          MaterialPageRoute(
            builder: (_) => CrewMemberDetailScreen(
              mode: CrewMemberDetailMode.viewOrEdit,
              existing: c,
              lockedDepartment: lockedDept,
              canEdit: canEdit,
            ),
          ),
        );

        if (updated != null) {
          CrewListRepo.instance.update(updated);
        }
      },
      child: Container(
        height: 62,
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: const Color(0xFFECF1F6),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: Colors.black.withOpacity(0.06)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.08),
              blurRadius: 14,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 16,
              backgroundColor: deptColor(c.department).withOpacity(0.85),
              child: Text(
                c.fullName.isNotEmpty
                    ? c.fullName.trim()[0].toUpperCase()
                    : "?",
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
            ),
            const SizedBox(width: 12),

            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    c.fullName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 14,
                      height: 1.05,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    "$deptLabel • ${c.position}",
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                      height: 1.05,
                      color: Colors.black.withOpacity(0.70),
                    ),
                  ),
                ],
              ),
            ),

            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (showPinStatus)
                  Container(
                    margin: const EdgeInsets.only(right: 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: c.hasPin
                          ? Colors.green.withOpacity(0.14)
                          : Colors.orange.withOpacity(0.14),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      c.hasPin ? "PIN set" : "No PIN",
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: c.hasPin
                            ? Colors.green.shade800
                            : Colors.orange.shade800,
                      ),
                    ),
                  ),
                if (!c.isActive)
                  const Padding(
                    padding: EdgeInsets.only(right: 6),
                    child: Icon(
                      Icons.pause_circle_filled,
                      color: Colors.grey,
                      size: 20,
                    ),
                  ),
                Icon(
                  Icons.chevron_right,
                  color: Colors.black.withOpacity(0.55),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
