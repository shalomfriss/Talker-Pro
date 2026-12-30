import 'package:flutter/material.dart';

import '../../../../app/theme.dart';
import '../../../../core/models/board.dart';
import '../../../../core/models/enums.dart';
import '../../../../core/models/tile.dart';
import 'tile_button.dart';

/// Lays out a board's tiles in a stable grid. Positions stay fixed for a given
/// [columns] layout; when content exceeds the viewport the grid scrolls rather
/// than reflowing words to new positions (spec: keep vocabulary stable).
class BoardGrid extends StatelessWidget {
  const BoardGrid({
    super.key,
    required this.board,
    required this.columns,
    required this.themeMode,
    required this.symbolMode,
    required this.onTileActivate,
    this.activationDelay = Duration.zero,
    this.haptics = false,
    this.spacing = AppTheme.gridGap,
    this.brightBlink = false,
    this.sfxCallback,
  });

  final Board board;
  final int columns;
  final AppThemeMode themeMode;
  final SymbolDisplayMode symbolMode;
  final void Function(Tile tile) onTileActivate;
  final Duration activationDelay;
  final bool haptics;
  final double spacing;
  final bool brightBlink;
  final VoidCallback? sfxCallback;

  @override
  Widget build(BuildContext context) {
    // Build a dense, slot-ordered list, padding trailing empty slots so the
    // configured grid shape is preserved.
    final maxSlot = board.tiles.isEmpty
        ? board.capacity
        : (board.tiles.map((t) => t.slot).reduce((a, b) => a > b ? a : b) + 1);
    final count = maxSlot > board.capacity ? maxSlot : board.capacity;

    return GridView.builder(
      padding: EdgeInsets.all(spacing),
      physics: const AlwaysScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: columns,
        mainAxisSpacing: spacing,
        crossAxisSpacing: spacing,
        childAspectRatio: 1.0,
      ),
      itemCount: count,
      itemBuilder: (context, index) {
        final tile = board.tileAt(index) ??
            Tile(
              id: 'empty-${board.id}-$index',
              boardId: board.id,
              slot: index,
              kind: TileKind.empty,
              label: '',
              spokenText: '',
              colorRole: ColorRole.neutral,
            );
        return TileButton(
          tile: tile,
          themeMode: themeMode,
          symbolMode: symbolMode,
          activationDelay: activationDelay,
          haptics: haptics,
          brightBlink: brightBlink,
          onTap: sfxCallback,
          onActivate: () => onTileActivate(tile),
        );
      },
    );
  }
}
