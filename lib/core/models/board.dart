import 'package:flutter/foundation.dart';

import 'tile.dart';

/// Marks the board as the profile's core/home board (the first board shown on
/// launch). Core board tiles are never auto-reordered (spec FR, favorites).
@immutable
class Board {
  const Board({
    required this.id,
    required this.profileId,
    required this.title,
    required this.rows,
    required this.columns,
    required this.isCore,
    this.tiles = const [],
  });

  final String id;
  final String profileId;
  final String title;
  final int rows;
  final int columns;

  /// True for the single home/core board of a profile.
  final bool isCore;

  /// Tiles belonging to this board, ordered by slot. May be empty if loaded
  /// lazily.
  final List<Tile> tiles;

  int get capacity => rows * columns;

  Map<String, dynamic> toJson() => {
        'id': id,
        'profileId': profileId,
        'title': title,
        'rows': rows,
        'columns': columns,
        'isCore': isCore,
        'tiles': tiles.map((t) => t.toJson()).toList(),
      };

  factory Board.fromJson(Map<String, dynamic> json) => Board(
        id: json['id'] as String,
        profileId: json['profileId'] as String,
        title: json['title'] as String? ?? 'Board',
        rows: (json['rows'] as num?)?.toInt() ?? 3,
        columns: (json['columns'] as num?)?.toInt() ?? 5,
        isCore: json['isCore'] as bool? ?? false,
        tiles: ((json['tiles'] as List<dynamic>?) ?? const [])
            .map((e) => Tile.fromJson(e as Map<String, dynamic>))
            .toList(),
      );

  /// Returns the tile occupying [slot], or null if the slot has no tile row.
  Tile? tileAt(int slot) {
    for (final t in tiles) {
      if (t.slot == slot) return t;
    }
    return null;
  }

  Board copyWith({
    String? id,
    String? profileId,
    String? title,
    int? rows,
    int? columns,
    bool? isCore,
    List<Tile>? tiles,
  }) {
    return Board(
      id: id ?? this.id,
      profileId: profileId ?? this.profileId,
      title: title ?? this.title,
      rows: rows ?? this.rows,
      columns: columns ?? this.columns,
      isCore: isCore ?? this.isCore,
      tiles: tiles ?? this.tiles,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Board &&
          id == other.id &&
          profileId == other.profileId &&
          title == other.title &&
          rows == other.rows &&
          columns == other.columns &&
          isCore == other.isCore &&
          listEquals(tiles, other.tiles);

  @override
  int get hashCode =>
      Object.hash(id, profileId, title, rows, columns, isCore, Object.hashAll(tiles));
}
