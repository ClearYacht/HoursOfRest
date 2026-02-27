import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import 'models/visitor_models.dart';

class VisitorsRepo extends ChangeNotifier {
  VisitorsRepo._();
  static final instance = VisitorsRepo._();

  final _uuid = const Uuid();

  final List<ExpectedVisitor> _visitors = [];

  List<ExpectedVisitor> all() => List.unmodifiable(_visitors);

  List<ExpectedVisitor> expectedOnly() => List.unmodifiable(
    _visitors.where((v) => v.status == VisitorStatus.expected),
  );

  List<ExpectedVisitor> onboardOnly() => List.unmodifiable(
    _visitors.where((v) => v.status == VisitorStatus.onboard),
  );

  ExpectedVisitor? byId(String id) {
    try {
      return _visitors.firstWhere((v) => v.id == id);
    } catch (_) {
      return null;
    }
  }

  /// Shows on kiosk when onboard (and not completed).
  List<ExpectedVisitor> eligibleForKiosk() => onboardOnly();

  String newId() => _uuid.v4();

  void addExpected(ExpectedVisitor v) {
    _visitors.add(v);
    notifyListeners();
  }

  void markArrived({
    required String id,
    String? documentNumber,
    String? nationality,
    String? idImagePath, // ✅ new
  }) {
    final idx = _visitors.indexWhere((v) => v.id == id);
    if (idx == -1) return;

    _visitors[idx] = _visitors[idx].copyWith(
      status: VisitorStatus.onboard,
      documentNumber: documentNumber,
      nationality: nationality,
      idImagePath: idImagePath, // ✅ new
    );

    notifyListeners();
  }

  void concludeVisit(String id) {
    final idx = _visitors.indexWhere((v) => v.id == id);
    if (idx == -1) return;

    _visitors[idx] = _visitors[idx].copyWith(status: VisitorStatus.completed);
    notifyListeners();
  }
}
