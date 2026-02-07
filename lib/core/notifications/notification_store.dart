// lib/core/notifications/notification_store.dart
import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'notification_record.dart';

class NotificationStore extends ChangeNotifier {
  NotificationStore._();
  static final instance = NotificationStore._();

  static const Duration retention = Duration(days: 7);

  final List<NotificationRecord> _items = [];

  static const String _storageKey = "notification_inbox_v1";
  bool _loaded = false;

  // ------------------------------------------------------------
  // Public reads
  // ------------------------------------------------------------

  List<NotificationRecord> get items {
    _purgeExpired();
    // newest first
    final copy = List<NotificationRecord>.from(_items)
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return List.unmodifiable(copy);
  }

  int get unreadCount {
    _purgeExpired();
    int c = 0;
    for (final n in _items) {
      if (!n.isRead) c++;
    }
    return c;
  }

  Future<void> load() async {
    if (_loaded) return;

    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);

    if (raw != null && raw.isNotEmpty) {
      try {
        final List list = jsonDecode(raw);
        _items
          ..clear()
          ..addAll(
            list.whereType<Map<String, dynamic>>().map(
              NotificationRecord.fromJson,
            ),
          );
      } catch (_) {
        // Corrupt data? Just start fresh.
        _items.clear();
      }
    }

    _purgeExpired();
    _loaded = true;
    notifyListeners();
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();

    final data = jsonEncode(_items.map((e) => e.toJson()).toList());

    await prefs.setString(_storageKey, data);
  }

  // ------------------------------------------------------------
  // Add
  // ------------------------------------------------------------

  void add({
    required String type,
    required String title,
    required String message,
    String? periodId,
    String? dept,
  }) {
    final now = DateTime.now();

    final rec = NotificationRecord(
      id: _newId(),
      type: type,
      title: title,
      message: message,
      createdAt: now,
      expiresAt: now.add(retention),
      isRead: false,
      periodId: periodId,
      dept: dept,
    );

    _items.add(rec);

    _purgeExpired();

    unawaited(_save());
    notifyListeners();
  }

  // ------------------------------------------------------------
  // Mark read
  // ------------------------------------------------------------

  void markRead(String id) {
    final idx = _items.indexWhere((e) => e.id == id);
    if (idx == -1) return;

    final cur = _items[idx];
    if (cur.isRead) return;

    _items[idx] = cur.copyWith(isRead: true);

    unawaited(_save());
    notifyListeners();
  }

  void markAllRead() {
    bool changed = false;

    for (int i = 0; i < _items.length; i++) {
      final cur = _items[i];
      if (!cur.isRead) {
        _items[i] = cur.copyWith(isRead: true);
        changed = true;
      }
    }

    if (changed) {
      unawaited(_save());
      notifyListeners();
    }
  }

  void clearAll() {
    if (_items.isEmpty) return;
    _items.clear();
    unawaited(_save());
    notifyListeners();
  }

  // ------------------------------------------------------------
  // Internal
  // ------------------------------------------------------------

  void _purgeExpired() {
    final now = DateTime.now();
    final before = _items.length;

    _items.removeWhere((n) => n.expiresAt.isBefore(now));

    if (_items.length != before) {
      unawaited(_save());
    }
  }

  static String _newId() {
    final r = Random();
    return DateTime.now().microsecondsSinceEpoch.toRadixString(16) +
        r.nextInt(1 << 32).toRadixString(16);
  }
}
