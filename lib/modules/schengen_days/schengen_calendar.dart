// lib/modules/schengen_days/schengen_calendar.dart
import 'package:flutter/material.dart';
import 'schengen_repo.dart';

class SchengenCalendar extends StatefulWidget {
  final SchengenRepo repo;

  const SchengenCalendar({super.key, required this.repo});

  static const int _cols = 7;
  static const double _cellH = 56;

  @override
  State<SchengenCalendar> createState() => _SchengenCalendarState();
}

class _SchengenCalendarState extends State<SchengenCalendar> {
  late DateTime _month;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _month = DateTime(now.year, now.month, 1);
  }

  int _daysInMonth() => DateUtils.getDaysInMonth(_month.year, _month.month);

  DateTime _dateForDay(int day) => DateTime(_month.year, _month.month, day);

  void _prevMonth() {
    setState(() {
      _month = DateTime(_month.year, _month.month - 1, 1);
    });
  }

  void _nextMonth() {
    setState(() {
      _month = DateTime(_month.year, _month.month + 1, 1);
    });
  }

  String _monthLabel(DateTime m) => "${m.month}/${m.year}";

  @override
  Widget build(BuildContext context) {
    final repo = widget.repo;
    final days = _daysInMonth();

    final pending = repo.pendingStart; // date-only stored in repo
    final pendingDay = pending == null
        ? null
        : DateTime(pending.year, pending.month, pending.day);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Month header (HoR-style, simple)
        Row(
          children: [
            Text(
              _monthLabel(_month),
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            const Spacer(),
            IconButton(
              tooltip: "Previous month",
              onPressed: _prevMonth,
              icon: const Icon(Icons.chevron_left),
            ),
            IconButton(
              tooltip: "Next month",
              onPressed: _nextMonth,
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // Calendar grid
        SizedBox(
          width: double.infinity,
          child: GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: days,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: SchengenCalendar._cols,
              mainAxisExtent: SchengenCalendar._cellH,
            ),
            itemBuilder: (context, idx) {
              final dayNum = idx + 1;
              final date = _dateForDay(dayNum);

              final isIn = repo.isDateInSchengen(date);

              final isPendingStart =
                  pendingDay != null &&
                  pendingDay.year == date.year &&
                  pendingDay.month == date.month &&
                  pendingDay.day == date.day;

              return InkWell(
                onTap: () {
                  // Tap 1: set start
                  if (repo.pendingStart == null) {
                    repo.setPendingStart(date);
                    return;
                  }

                  // Tap 2: create period and clear pending
                  final start = repo.pendingStart!;
                  repo.addPeriod(start, date);
                  repo.clearPendingStart();
                },
                onLongPress: () {
                  // Optional safety: long press clears pending start selection
                  if (repo.pendingStart != null) {
                    repo.clearPendingStart();
                  }
                },
                child: Container(
                  margin: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.grey.shade400),
                    color: isPendingStart
                        ? Theme.of(
                            context,
                          ).colorScheme.primary.withOpacity(0.20)
                        : isIn
                        ? Theme.of(
                            context,
                          ).colorScheme.primary.withOpacity(0.12)
                        : null,
                  ),
                  child: Center(
                    child: Text(
                      "$dayNum",
                      style: TextStyle(
                        fontWeight: isPendingStart
                            ? FontWeight.bold
                            : FontWeight.normal,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),

        const SizedBox(height: 8),
        if (repo.pendingStart != null)
          Text(
            "Start selected: ${_fmt(repo.pendingStart!)}. Tap an end date to create the period.",
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(context).colorScheme.primary,
              fontWeight: FontWeight.w600,
            ),
          )
        else
          const Text(
            "Tap a start date, then tap an end date to mark days as IN.",
            style: TextStyle(fontSize: 12),
          ),
      ],
    );
  }

  String _fmt(DateTime d) =>
      "${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}";
}
