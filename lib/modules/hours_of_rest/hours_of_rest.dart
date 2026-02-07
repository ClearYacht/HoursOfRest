// NOTE: Legacy/placeholder HoR model (daily single restHours).
// The live HoR module uses:
// - hours_of_rest_models.dart (monthly workPeriods)
// - hours_of_rest_repo.dart (approve/return/archive)
// - hours_of_rest_entry_screen.dart / hours_of_rest_review_*
// This file should be deleted or renamed once confirmed unused.

import 'package:flutter/foundation.dart';

/// Legal minimum commonly used in the UI.
const double kDailyLegalMinimumRestHours = 10.0;

/// Review status for a submitted record (review workflow)
enum HoursOfRestSubmissionStatus { pending, compliant, violation, verified }

/// A lightweight “review filter / view state” used by the review screens.
@immutable
class HoursOfRestReviewState {
  final bool showOnlyOpen;
  final String? crewNameFilter;

  const HoursOfRestReviewState({this.showOnlyOpen = true, this.crewNameFilter});

  HoursOfRestReviewState copyWith({
    bool? showOnlyOpen,
    String? crewNameFilter,
  }) {
    return HoursOfRestReviewState(
      showOnlyOpen: showOnlyOpen ?? this.showOnlyOpen,
      crewNameFilter: crewNameFilter ?? this.crewNameFilter,
    );
  }
}

/// Minimal model used by the review list + detail.
/// (This matches what your deleted module *likely* had, but kept simple to compile.)
@immutable
class HoursOfRestSubmission {
  final String id;
  final String crewId;
  final String crewName;

  final DateTime date; // “day” being reported

  /// Total rest hours (daily)
  final double restHours;

  /// How the system classifies it
  final HoursOfRestSubmissionStatus status;

  /// Optional reviewer metadata
  final String? reviewedBy;
  final DateTime? reviewedAt;

  const HoursOfRestSubmission({
    required this.id,
    required this.crewId,
    required this.crewName,
    required this.date,
    required this.restHours,
    required this.status,
    this.reviewedBy,
    this.reviewedAt,
  });

  bool get isViolation => restHours < kDailyLegalMinimumRestHours;

  HoursOfRestSubmission copyWith({
    String? id,
    String? crewId,
    String? crewName,
    DateTime? date,
    double? restHours,
    HoursOfRestSubmissionStatus? status,
    String? reviewedBy,
    DateTime? reviewedAt,
  }) {
    return HoursOfRestSubmission(
      id: id ?? this.id,
      crewId: crewId ?? this.crewId,
      crewName: crewName ?? this.crewName,
      date: date ?? this.date,
      restHours: restHours ?? this.restHours,
      status: status ?? this.status,
      reviewedBy: reviewedBy ?? this.reviewedBy,
      reviewedAt: reviewedAt ?? this.reviewedAt,
    );
  }
}

/// In-memory repository so the UI works again.
class HoursOfRestSubmissionRepository extends ChangeNotifier {
  HoursOfRestSubmissionRepository._();
  static final HoursOfRestSubmissionRepository instance =
      HoursOfRestSubmissionRepository._();

  final List<HoursOfRestSubmission> _items = [];

  List<HoursOfRestSubmission> get all => List.unmodifiable(_items);

  HoursOfRestSubmission? getById(String id) {
    final idx = _items.indexWhere((e) => e.id == id);
    if (idx == -1) return null;
    return _items[idx];
  }

  void upsert(HoursOfRestSubmission item) {
    final idx = _items.indexWhere((e) => e.id == item.id);
    if (idx == -1) {
      _items.add(item);
    } else {
      _items[idx] = item;
    }
    notifyListeners();
  }

  void delete(String id) {
    _items.removeWhere((e) => e.id == id);
    notifyListeners();
  }

  void markVerified(String id, {required String reviewedBy}) {
    final current = getById(id);
    if (current == null) return;

    upsert(
      current.copyWith(
        status: HoursOfRestSubmissionStatus.verified,
        reviewedBy: reviewedBy,
        reviewedAt: DateTime.now(),
      ),
    );
  }

  /// Simple seed so list/detail can render even before real entry flow.
  void seedIfEmpty() {
    if (_items.isNotEmpty) return;

    final now = DateTime.now();
    upsert(
      HoursOfRestSubmission(
        id: "hor-1",
        crewId: "crew-1",
        crewName: "John",
        date: DateTime(now.year, now.month, now.day),
        restHours: 8.0,
        status: HoursOfRestSubmissionStatus.violation,
      ),
    );

    upsert(
      HoursOfRestSubmission(
        id: "hor-2",
        crewId: "crew-2",
        crewName: "Sam",
        date: DateTime(now.year, now.month, now.day - 1),
        restHours: 11.0,
        status: HoursOfRestSubmissionStatus.compliant,
      ),
    );
  }
}
