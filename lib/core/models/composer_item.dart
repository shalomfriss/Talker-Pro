import 'dart:convert';

import 'package:flutter/foundation.dart';

/// A single chip in the sentence composer.
///
/// It captures a *snapshot* of the tile's spoken text at tap time (FR-02) so
/// subsequent edits to the source tile don't rewrite an in-progress phrase.
@immutable
class ComposerItem {
  const ComposerItem({
    required this.id,
    required this.displayText,
    required this.spokenText,
    this.tileId,
    this.emoji,
    this.assetRef,
  });

  /// Unique id for this chip instance (allows removing an individual chip even
  /// if the same word appears twice).
  final String id;

  final String displayText;
  final String spokenText;

  /// Originating tile id, if any (null for free-typed text, FR-09).
  final String? tileId;

  final String? emoji;
  final String? assetRef;

  Map<String, dynamic> toJson() => {
        'id': id,
        'displayText': displayText,
        'spokenText': spokenText,
        'tileId': tileId,
        'emoji': emoji,
        'assetRef': assetRef,
      };

  factory ComposerItem.fromJson(Map<String, dynamic> json) => ComposerItem(
        id: json['id'] as String,
        displayText: json['displayText'] as String? ?? '',
        spokenText: json['spokenText'] as String? ?? '',
        tileId: json['tileId'] as String?,
        emoji: json['emoji'] as String?,
        assetRef: json['assetRef'] as String?,
      );

  static String encodeList(List<ComposerItem> items) =>
      jsonEncode(items.map((e) => e.toJson()).toList());

  static List<ComposerItem> decodeList(String source) {
    if (source.trim().isEmpty) return const [];
    try {
      final raw = jsonDecode(source) as List<dynamic>;
      return raw
          .map((e) => ComposerItem.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ComposerItem &&
          id == other.id &&
          displayText == other.displayText &&
          spokenText == other.spokenText &&
          tileId == other.tileId &&
          emoji == other.emoji &&
          assetRef == other.assetRef;

  @override
  int get hashCode =>
      Object.hash(id, displayText, spokenText, tileId, emoji, assetRef);
}

/// A user-pinned phrase (favorites). Stores the full ordered chip list so it
/// can be spoken or re-loaded into the composer.
@immutable
class Favorite {
  const Favorite({
    required this.id,
    required this.profileId,
    required this.items,
    required this.sortOrder,
    this.label,
  });

  final String id;
  final String profileId;
  final List<ComposerItem> items;
  final int sortOrder;

  /// Optional short label; defaults to the concatenated phrase.
  final String? label;

  String get phrase =>
      label?.trim().isNotEmpty == true ? label! : items.map((e) => e.displayText).join(' ');

  String get spokenPhrase => items.map((e) => e.spokenText).join(' ');

  Favorite copyWith({
    String? id,
    String? profileId,
    List<ComposerItem>? items,
    int? sortOrder,
    Object? label = _sentinel,
  }) =>
      Favorite(
        id: id ?? this.id,
        profileId: profileId ?? this.profileId,
        items: items ?? this.items,
        sortOrder: sortOrder ?? this.sortOrder,
        label: label == _sentinel ? this.label : label as String?,
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Favorite &&
          id == other.id &&
          profileId == other.profileId &&
          listEquals(items, other.items) &&
          sortOrder == other.sortOrder &&
          label == other.label;

  @override
  int get hashCode =>
      Object.hash(id, profileId, Object.hashAll(items), sortOrder, label);
}

const Object _sentinel = Object();
