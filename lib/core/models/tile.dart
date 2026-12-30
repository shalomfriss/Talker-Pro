import 'package:flutter/foundation.dart';

import 'enums.dart';

/// An immutable domain representation of a single tile on a board.
///
/// A tile either speaks a word/phrase (`kind == word`), navigates to another
/// board (`kind == category`), or is a stable empty placeholder.
@immutable
class Tile {
  const Tile({
    required this.id,
    required this.boardId,
    required this.slot,
    required this.kind,
    required this.label,
    required this.spokenText,
    required this.colorRole,
    this.emoji,
    this.assetRef,
    this.targetBoardId,
  });

  /// Stable UUID. The composer stores this ID so a word keeps its identity
  /// even if its display text later changes (spec FR-02).
  final String id;

  final String boardId;

  /// Position within the board grid (row-major, 0-based).
  final int slot;

  final TileKind kind;

  /// Text shown on the tile.
  final String label;

  /// Text spoken by TTS. May differ from [label] (spec: "choose spoken text
  /// separately from display text").
  final String spokenText;

  final ColorRole colorRole;

  /// Unicode emoji glyph used as the default, offline, license-free symbol.
  final String? emoji;

  /// Optional path to a bundled asset or user-imported image in app-private
  /// storage. Takes precedence over [emoji] when present.
  final String? assetRef;

  /// For `kind == category`, the board this tile opens.
  final String? targetBoardId;

  Map<String, dynamic> toJson() => {
        'id': id,
        'boardId': boardId,
        'slot': slot,
        'kind': kind.asDbValue,
        'label': label,
        'spokenText': spokenText,
        'colorRole': colorRole.asDbValue,
        'emoji': emoji,
        'assetRef': assetRef,
        'targetBoardId': targetBoardId,
      };

  factory Tile.fromJson(Map<String, dynamic> json) => Tile(
        id: json['id'] as String,
        boardId: json['boardId'] as String? ?? '',
        slot: (json['slot'] as num?)?.toInt() ?? 0,
        kind: TileKind.fromDbValue(json['kind'] as String? ?? 'word'),
        label: json['label'] as String? ?? '',
        spokenText: json['spokenText'] as String? ?? '',
        colorRole: ColorRole.fromDbValue(json['colorRole'] as String? ?? 'neutral'),
        emoji: json['emoji'] as String?,
        assetRef: json['assetRef'] as String?,
        targetBoardId: json['targetBoardId'] as String?,
      );

  bool get isWord => kind == TileKind.word;
  bool get isCategory => kind == TileKind.category;
  bool get isEmpty => kind == TileKind.empty;

  /// A spoken snapshot is captured into the composer at tap time so edits to
  /// the tile afterwards don't retroactively change an already-built phrase.
  String get effectiveSpokenText =>
      spokenText.trim().isEmpty ? label : spokenText;

  Tile copyWith({
    String? id,
    String? boardId,
    int? slot,
    TileKind? kind,
    String? label,
    String? spokenText,
    ColorRole? colorRole,
    Object? emoji = _sentinel,
    Object? assetRef = _sentinel,
    Object? targetBoardId = _sentinel,
  }) {
    return Tile(
      id: id ?? this.id,
      boardId: boardId ?? this.boardId,
      slot: slot ?? this.slot,
      kind: kind ?? this.kind,
      label: label ?? this.label,
      spokenText: spokenText ?? this.spokenText,
      colorRole: colorRole ?? this.colorRole,
      emoji: emoji == _sentinel ? this.emoji : emoji as String?,
      assetRef: assetRef == _sentinel ? this.assetRef : assetRef as String?,
      targetBoardId:
          targetBoardId == _sentinel ? this.targetBoardId : targetBoardId as String?,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Tile &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          boardId == other.boardId &&
          slot == other.slot &&
          kind == other.kind &&
          label == other.label &&
          spokenText == other.spokenText &&
          colorRole == other.colorRole &&
          emoji == other.emoji &&
          assetRef == other.assetRef &&
          targetBoardId == other.targetBoardId;

  @override
  int get hashCode => Object.hash(id, boardId, slot, kind, label, spokenText,
      colorRole, emoji, assetRef, targetBoardId);
}

const Object _sentinel = Object();
