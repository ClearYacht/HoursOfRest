// lib/core/notifications/notification_record.dart
import 'package:flutter/foundation.dart';

@immutable
class NotificationRecord {
  final String id; // unique
  final String type; // e.g. "oncharter_dept_approved"
  final String title;
  final String message;

  final DateTime createdAt;
  final DateTime expiresAt;

  final bool isRead;

  /// Optional deep-link helpers (future use)
  final String? periodId;
  final String? dept; // store dept name if you want quick filtering later

  const NotificationRecord({
    required this.id,
    required this.type,
    required this.title,
    required this.message,
    required this.createdAt,
    required this.expiresAt,
    required this.isRead,
    this.periodId,
    this.dept,
  });

  NotificationRecord copyWith({bool? isRead}) {
    return NotificationRecord(
      id: id,
      type: type,
      title: title,
      message: message,
      createdAt: createdAt,
      expiresAt: expiresAt,
      isRead: isRead ?? this.isRead,
      periodId: periodId,
      dept: dept,
    );
  }

  Map<String, dynamic> toJson() => {
    "id": id,
    "type": type,
    "title": title,
    "message": message,
    "createdAt": createdAt.toIso8601String(),
    "expiresAt": expiresAt.toIso8601String(),
    "isRead": isRead,
    "periodId": periodId,
    "dept": dept,
  };

  static NotificationRecord fromJson(Map<String, dynamic> json) {
    return NotificationRecord(
      id: (json["id"] ?? "") as String,
      type: (json["type"] ?? "") as String,
      title: (json["title"] ?? "") as String,
      message: (json["message"] ?? "") as String,
      createdAt: DateTime.parse(json["createdAt"] as String),
      expiresAt: DateTime.parse(json["expiresAt"] as String),
      isRead: (json["isRead"] ?? false) as bool,
      periodId: json["periodId"] as String?,
      dept: json["dept"] as String?,
    );
  }
}
