import 'package:flutter/foundation.dart';

enum SignEventMethod {
  selfButton,
  kiosk,
  remoteSignOut,
  networkReminder,
}

extension SignEventMethodLabel on SignEventMethod {
  String get label {
    switch (this) {
      case SignEventMethod.selfButton:
        return "Self";
      case SignEventMethod.kiosk:
        return "Kiosk";
      case SignEventMethod.remoteSignOut:
        return "Remote sign-out";
      case SignEventMethod.networkReminder:
        return "Network reminder";
    }
  }
}

@immutable
class CrewSignStatus {
  final String crewId;
  final bool isSignedIn;
  final DateTime updatedAt;

  const CrewSignStatus({
    required this.crewId,
    required this.isSignedIn,
    required this.updatedAt,
  });

  CrewSignStatus copyWith({
    bool? isSignedIn,
    DateTime? updatedAt,
  }) {
    return CrewSignStatus(
      crewId: crewId,
      isSignedIn: isSignedIn ?? this.isSignedIn,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

@immutable
class CrewSignEvent {
  final String crewId;
  final bool signedIn;
  final DateTime at;
  final SignEventMethod method;

  /// For analytics / audit later.
  final String performedByDisplayName;

  const CrewSignEvent({
    required this.crewId,
    required this.signedIn,
    required this.at,
    required this.method,
    required this.performedByDisplayName,
  });
}