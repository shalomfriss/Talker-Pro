import 'package:flutter/foundation.dart';

import 'app_settings.dart';

/// A user profile. Each profile has isolated settings, boards and vocabulary
/// (spec: "Profile switching isolates settings and vocabulary").
@immutable
class Profile {
  const Profile({
    required this.id,
    required this.name,
    required this.settings,
    this.caregiverPinHash,
  });

  final String id;
  final String name;
  final AppSettings settings;

  /// Salted hash of the optional caregiver PIN. The PIN protects *destructive
  /// configuration only* — never communication (spec). Null = no PIN set.
  final String? caregiverPinHash;

  bool get hasCaregiverPin => caregiverPinHash != null && caregiverPinHash!.isNotEmpty;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'settingsJson': settings.encode(),
        'caregiverPinHash': caregiverPinHash,
      };

  factory Profile.fromJson(Map<String, dynamic> json) => Profile(
        id: json['id'] as String,
        name: json['name'] as String? ?? 'Profile',
        settings: AppSettings.decode(json['settingsJson'] as String? ?? '{}'),
        caregiverPinHash: json['caregiverPinHash'] as String?,
      );

  Profile copyWith({
    String? id,
    String? name,
    AppSettings? settings,
    Object? caregiverPinHash = _sentinel,
  }) {
    return Profile(
      id: id ?? this.id,
      name: name ?? this.name,
      settings: settings ?? this.settings,
      caregiverPinHash: caregiverPinHash == _sentinel
          ? this.caregiverPinHash
          : caregiverPinHash as String?,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Profile &&
          id == other.id &&
          name == other.name &&
          settings == other.settings &&
          caregiverPinHash == other.caregiverPinHash;

  @override
  int get hashCode => Object.hash(id, name, settings, caregiverPinHash);
}

const Object _sentinel = Object();
