import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../app/theme.dart';
import '../../../core/models/board.dart';
import '../../../core/models/enums.dart';
import '../../../core/models/profile.dart';
import '../../../core/models/tile.dart';
import '../../board/presentation/widgets/tile_button.dart';
import 'pin_gate.dart';
import 'tile_editor_sheet.dart';

const _kCategoriesBoardId = 'board-categories';

/// Edit mode. Add/edit/delete/reorder tiles with drag-drop and category
/// management. Destructive configuration is optionally gated behind the
/// caregiver PIN — but communication itself is never blocked (FR-15).
class EditorScreen extends ConsumerStatefulWidget {
  const EditorScreen({super.key, this.boardId});
  final String? boardId;

  @override
  ConsumerState<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends ConsumerState<EditorScreen> {
  String? _selectedBoardId;
  bool _unlocked = false;

  @override
  Widget build(BuildContext context) {
    final boardsAsync = ref.watch(boardsProvider);
    final profile = ref.watch(profileProvider).value;
    final settings = ref.watch(settingsProvider);

    if (settings.editingLocked) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Edit board'),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => context.canPop() ? context.pop() : context.go('/board'),
          ),
        ),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.lock_rounded, size: 64,
                  color: Theme.of(context).colorScheme.outline),
              const SizedBox(height: 16),
              const Text('Editing is locked',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              const Text('Unlock editing in Settings to make changes.',
                  textAlign: TextAlign.center),
            ],
          ),
        ),
      );
    }

    if (profile != null && profile.hasCaregiverPin && !_unlocked) {
      return PinGate(
        expectedHash: profile.caregiverPinHash!,
        onUnlocked: () => setState(() => _unlocked = true),
        onCancel: () => context.canPop() ? context.pop() : context.go('/board'),
      );
    }

    return boardsAsync.when(
      loading: () => const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (e, _) => Scaffold(body: Center(child: Text('Error: $e'))),
      data: (boards) {
        if (boards.isEmpty) {
          return const Scaffold(body: Center(child: Text('No boards to edit')));
        }
        final selectedId = _selectedBoardId ??
            widget.boardId ??
            boards.firstWhere((b) => b.isCore, orElse: () => boards.first).id;
        final board = boards.firstWhere((b) => b.id == selectedId,
            orElse: () => boards.first);
        final canDeleteBoard = !board.isCore && board.id != _kCategoriesBoardId;

        return Scaffold(
          appBar: AppBar(
            title: const Text('Edit board'),
            leading: IconButton(
              icon: const Icon(Icons.arrow_back),
              onPressed: () =>
                  context.canPop() ? context.pop() : context.go('/board'),
            ),
            actions: [
              if (profile != null)
                IconButton(
                  tooltip: 'Add category',
                  icon: const Icon(Icons.create_new_folder_rounded),
                  onPressed: () => _addCategory(context, boards, profile),
                ),
              IconButton(
                tooltip: 'Backup & restore',
                icon: const Icon(Icons.import_export_rounded),
                onPressed: () => context.go('/backup'),
              ),
            ],
          ),
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    const Text('Board:', style: TextStyle(fontSize: 16)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButton<String>(
                        isExpanded: true,
                        value: board.id,
                        items: [
                          for (final b in boards)
                            DropdownMenuItem(
                              value: b.id,
                              child: Text(
                                  '${b.title}${b.isCore ? ' (core)' : ''}'),
                            ),
                        ],
                        onChanged: (v) =>
                            setState(() => _selectedBoardId = v),
                      ),
                    ),
                    if (canDeleteBoard) ...[
                      const SizedBox(width: 4),
                      IconButton(
                        tooltip: 'Delete this board',
                        icon: const Icon(Icons.delete_outline_rounded),
                        color: Theme.of(context).colorScheme.error,
                        onPressed: () =>
                            _deleteBoard(context, board, boards),
                      ),
                    ],
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(child: _EditableGrid(board: board, boards: boards)),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => _addTile(context, board, boards),
            icon: const Icon(Icons.add),
            label: const Text('Add tile'),
          ),
        );
      },
    );
  }

  int _nextFreeSlot(Board board) {
    final used = board.tiles.map((t) => t.slot).toSet();
    var slot = 0;
    while (used.contains(slot)) {
      slot++;
    }
    return slot;
  }

  Future<void> _addTile(
      BuildContext context, Board board, List<Board> boards) async {
    final slot = _nextFreeSlot(board);
    final blank = Tile(
      id: newId(),
      boardId: board.id,
      slot: slot,
      kind: TileKind.empty,
      label: '',
      spokenText: '',
      colorRole: ColorRole.noun,
    );
    final result =
        await TileEditorSheet.show(context, tile: blank, boards: boards);
    if (result != null && !result.delete) {
      await ref.read(boardsProvider.notifier).upsertTile(result.tile);
    }
  }

  Future<void> _addCategory(
      BuildContext context, List<Board> boards, Profile profile) async {
    final name = await _promptName(context);
    if (name == null || name.trim().isEmpty) return;

    Board? categoriesBoard;
    for (final b in boards) {
      if (b.id == _kCategoriesBoardId) {
        categoriesBoard = b;
        break;
      }
    }
    categoriesBoard ??=
        boards.firstWhere((b) => b.isCore, orElse: () => boards.first);

    final newBoardId = newId();
    final newBoard = Board(
      id: newBoardId,
      profileId: profile.id,
      title: name.trim(),
      rows: 3,
      columns: 3,
      isCore: false,
    );

    final slot = _nextFreeSlot(categoriesBoard);
    final categoryTile = Tile(
      id: newId(),
      boardId: categoriesBoard.id,
      slot: slot,
      kind: TileKind.category,
      label: name.trim(),
      spokenText: name.trim(),
      colorRole: ColorRole.noun,
      targetBoardId: newBoardId,
    );

    await ref.read(boardsProvider.notifier).upsertBoard(newBoard);
    await ref.read(boardsProvider.notifier).upsertTile(categoryTile);
    setState(() => _selectedBoardId = newBoardId);
  }

  Future<void> _deleteBoard(
      BuildContext context, Board board, List<Board> boards) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete "${board.title}"?'),
        content: const Text(
            'This will delete the board, all its tiles, and the category tile that links to it.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.error),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    for (final b in boards) {
      for (final tile in b.tiles) {
        if (tile.targetBoardId == board.id) {
          await ref.read(boardsProvider.notifier).deleteTile(tile.id);
        }
      }
    }
    await ref.read(boardsProvider.notifier).deleteBoard(board.id);

    final coreId =
        boards.firstWhere((b) => b.isCore, orElse: () => boards.first).id;
    setState(() => _selectedBoardId = coreId);
  }

  Future<String?> _promptName(BuildContext context) async {
    String value = '';
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New category'),
        content: TextField(
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Category name'),
          onChanged: (v) => value = v,
          onSubmitted: (v) => Navigator.pop(ctx, v.trim()),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, value.trim()),
            child: const Text('Create'),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------

class _EditableGrid extends ConsumerStatefulWidget {
  const _EditableGrid({required this.board, required this.boards});
  final Board board;
  final List<Board> boards;

  @override
  ConsumerState<_EditableGrid> createState() => _EditableGridState();
}

class _EditableGridState extends ConsumerState<_EditableGrid> {
  int? _draggingIndex;
  int? _hoveredIndex;

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(settingsProvider).themeMode;
    final tiles = [...widget.board.tiles]
      ..sort((a, b) => a.slot.compareTo(b.slot));

    return GridView.builder(
      padding: const EdgeInsets.all(AppTheme.gridGap),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: widget.board.columns,
        mainAxisSpacing: AppTheme.gridGap,
        crossAxisSpacing: AppTheme.gridGap,
        childAspectRatio: 0.85,
      ),
      itemCount: tiles.length,
      itemBuilder: (context, index) {
        final tile = tiles[index];
        final isDragging = _draggingIndex == index;
        final isHovered = _hoveredIndex == index && !isDragging;

        return DragTarget<int>(
          onWillAcceptWithDetails: (details) => details.data != index,
          onMove: (_) => setState(() => _hoveredIndex = index),
          onLeave: (_) => setState(() {
            if (_hoveredIndex == index) _hoveredIndex = null;
          }),
          onAcceptWithDetails: (details) {
            setState(() {
              _draggingIndex = null;
              _hoveredIndex = null;
            });
            _swap(tiles, details.data, index);
          },
          builder: (context, candidateData, _) {
            return LongPressDraggable<int>(
              data: index,
              onDragStarted: () => setState(() => _draggingIndex = index),
              onDragEnd: (_) => setState(() {
                _draggingIndex = null;
                _hoveredIndex = null;
              }),
              feedback: Material(
                elevation: 8,
                borderRadius: BorderRadius.circular(10),
                child: SizedBox(
                  width: 80,
                  height: 94,
                  child: TileButton(
                    tile: tile,
                    themeMode: themeMode,
                    symbolMode: SymbolDisplayMode.symbolAndText,
                    showEditAffordance: false,
                    onActivate: () {},
                  ),
                ),
              ),
              childWhenDragging: Opacity(
                opacity: 0.25,
                child: TileButton(
                  tile: tile,
                  themeMode: themeMode,
                  symbolMode: SymbolDisplayMode.symbolAndText,
                  showEditAffordance: false,
                  onActivate: () {},
                ),
              ),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 120),
                decoration: isHovered
                    ? BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: Theme.of(context).colorScheme.primary,
                          width: 2.5,
                        ),
                      )
                    : const BoxDecoration(),
                child: TileButton(
                  tile: tile,
                  themeMode: themeMode,
                  symbolMode: SymbolDisplayMode.symbolAndText,
                  showEditAffordance: !isDragging,
                  onActivate: () => _edit(context, tile),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _edit(BuildContext context, Tile tile) async {
    final result =
        await TileEditorSheet.show(context, tile: tile, boards: widget.boards);
    if (result == null) return;
    if (result.delete) {
      await ref.read(boardsProvider.notifier).deleteTile(tile.id);
    } else {
      await ref.read(boardsProvider.notifier).upsertTile(result.tile);
    }
  }

  Future<void> _swap(List<Tile> tiles, int a, int b) async {
    final slotA = tiles[a].slot;
    final slotB = tiles[b].slot;
    final reordered = [
      for (final t in tiles)
        if (t.id == tiles[a].id)
          t.copyWith(slot: slotB)
        else if (t.id == tiles[b].id)
          t.copyWith(slot: slotA)
        else
          t,
    ];
    await ref.read(boardsProvider.notifier).replaceTiles(widget.board.id, reordered);
  }
}
