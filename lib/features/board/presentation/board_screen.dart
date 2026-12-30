import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../app/router.dart';
import '../../../core/models/board.dart';
import '../../../core/models/enums.dart';
import '../../../core/models/tile.dart';
import '../../../core/speech/speech_controller.dart';
import '../../composer/presentation/composer_bar.dart';
import 'widgets/board_grid.dart';
import 'widgets/quick_controls_bar.dart';

/// Width at/above which the tablet layout (navigation rail, wider grid) is used.
const double kTabletBreakpoint = 720;

/// The primary communication screen. Shows a board's grid, the persistent
/// quick controls and the composer. Navigating between boards never disturbs
/// the composer because its state lives in a global provider (FR-07).
class BoardScreen extends ConsumerWidget {
  const BoardScreen({super.key, this.boardId});

  /// Which board to display. Null → the profile's core/home board.
  final String? boardId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final boardsAsync = ref.watch(boardsProvider);

    return boardsAsync.when(
      loading: () => const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (e, _) => Scaffold(body: Center(child: Text('Failed to load boards: $e'))),
      data: (boards) {
        final board = _resolveBoard(boards);
        if (board == null) {
          return const Scaffold(body: Center(child: Text('No board available')));
        }
        return LayoutBuilder(
          builder: (context, constraints) {
            final isTablet = constraints.maxWidth >= kTabletBreakpoint;
            return _BoardScaffold(board: board, isTablet: isTablet);
          },
        );
      },
    );
  }

  Board? _resolveBoard(List<Board> boards) {
    if (boardId != null) {
      for (final b in boards) {
        if (b.id == boardId) return b;
      }
    }
    for (final b in boards) {
      if (b.isCore) return b;
    }
    return boards.isNotEmpty ? boards.first : null;
  }
}

class _BoardScaffold extends ConsumerWidget {
  const _BoardScaffold({required this.board, required this.isTablet});
  final Board board;
  final bool isTablet;

  int get _navIndex {
    if (board.id == SeedBoardIds.categories) return 1;
    return 0;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final themeMode = settings.themeMode;
    final coreBoardId = ref.watch(coreBoardIdProvider);
    final canGoBack = GoRouter.of(context).canPop();

    final content = _BoardContent(
      board: board,
      isTablet: isTablet,
      settings: settings,
      themeMode: themeMode,
    );

    return Scaffold(
      appBar: AppBar(
        leading: canGoBack
            ? IconButton(
                tooltip: 'Back',
                icon: const Icon(Icons.arrow_back),
                onPressed: () => context.pop(),
              )
            : null,
        title: Text(board.title),
        actions: [
          IconButton(
            tooltip: 'Home',
            icon: const Icon(Icons.home_rounded),
            onPressed: coreBoardId == null
                ? null
                : () => context.go('${AppRouter.board}/$coreBoardId'),
          ),
          IconButton(
            tooltip: 'Undo last word',
            icon: const Icon(Icons.undo_rounded),
            onPressed: () => ref.read(composerProvider.notifier).removeLast(),
          ),
          IconButton(
            tooltip: 'Clear sentence',
            icon: const Icon(Icons.delete_outline_rounded),
            onPressed: () => _clearWithUndo(context, ref),
          ),
          IconButton(
            tooltip: 'Stop speaking',
            icon: const Icon(Icons.volume_off_rounded),
            onPressed: () => ref.read(speechControllerProvider).stop(),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: _SpeakActionButton(),
          ),
        ],
      ),
      body: isTablet
          ? Row(
              children: [
                _NavRail(selectedIndex: _navIndex, coreBoardId: coreBoardId),
                const VerticalDivider(width: 1),
                Expanded(child: content),
              ],
            )
          : content,
      bottomNavigationBar:
          isTablet ? null : _BottomNav(selectedIndex: _navIndex, coreBoardId: coreBoardId),
    );
  }

  void _clearWithUndo(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(composerProvider.notifier);
    final snapshot = ref.read(composerProvider);
    if (snapshot.isEmpty) return;
    notifier.clear();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: const Text('Sentence cleared'),
        behavior: SnackBarBehavior.floating,
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () => notifier.loadItems(snapshot),
        ),
      ));
  }
}

class _BoardContent extends ConsumerWidget {
  const _BoardContent({
    required this.board,
    required this.isTablet,
    required this.settings,
    required this.themeMode,
  });

  final Board board;
  final bool isTablet;
  final dynamic settings; // AppSettings — kept loose to avoid an extra import.
  final AppThemeMode themeMode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      children: [
        // Persistent quick controls — present on every board (FR-06).
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
          color: Theme.of(context).colorScheme.surface,
          child: const QuickControlsBar(),
        ),
        Expanded(
          child: BoardGrid(
            board: board,
            columns: board.id == SeedBoardIds.categories
                ? settings.categoriesGridColumns as int
                : settings.gridColumns as int,
            themeMode: themeMode,
            symbolMode: settings.symbolDisplayMode as SymbolDisplayMode,
            activationDelay:
                Duration(milliseconds: settings.activationDelayMs as int),
            haptics: settings.haptics as bool,
            spacing: board.id == SeedBoardIds.categories
                ? settings.categoriesGridSpacing as double
                : settings.gridSpacing as double,
            brightBlink: settings.brightBlink as bool,
            sfxCallback: (settings.sfxEnabled as bool)
                ? () => ref
                    .read(sfxServiceProvider)
                    .play(settings.sfxSound as String)
                : null,
            onTileActivate: (tile) => _onTile(context, ref, tile),
          ),
        ),
        ComposerBar(
          onAfterSpeak: () {
            if (settings.clearAfterSpeak as bool) {
              ref.read(composerProvider.notifier).clear();
            }
          },
        ),
      ],
    );
  }

  Future<void> _onTile(BuildContext context, WidgetRef ref, Tile tile) async {
    switch (tile.kind) {
      case TileKind.empty:
        return;
      case TileKind.category:
        final target = tile.targetBoardId;
        if (target != null) context.go('${AppRouter.board}/$target');
        return;
      case TileKind.word:
        final s = ref.read(settingsProvider);
        if (s.buildSentence) {
          ref.read(composerProvider.notifier).addFromTile(tile);
          if (s.tapToSpeak || s.speakOnCompose) {
            final result = await ref
                .read(speechControllerProvider)
                .speak(tile.effectiveSpokenText);
            if (context.mounted && !result.ok) {
              ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(SnackBar(
                  content: Text(result.errorMessage!),
                  behavior: SnackBarBehavior.floating,
                ));
            }
          }
        } else {
          final result = await ref
              .read(speechControllerProvider)
              .speak(tile.effectiveSpokenText);
          if (context.mounted && !result.ok) {
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(SnackBar(
                content: Text(result.errorMessage!),
                behavior: SnackBarBehavior.floating,
              ));
          }
        }
    }
  }
}

class _SpeakActionButton extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasText = ref.watch(composerProvider).isNotEmpty;
    return FilledButton.icon(
      onPressed: hasText
          ? () async {
              final phrase = ref.read(composerProvider.notifier).spokenPhrase;
              final result = await ref.read(speechControllerProvider).speak(phrase);
              if (!context.mounted) return;
              if (!result.ok) {
                ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(SnackBar(
                    content: Text(result.errorMessage!),
                    behavior: SnackBarBehavior.floating,
                  ));
              } else if (ref.read(settingsProvider).clearAfterSpeak) {
                ref.read(composerProvider.notifier).clear();
              }
            }
          : null,
      icon: const Icon(Icons.volume_up_rounded),
      label: const Text('Speak'),
    );
  }
}

class _NavRail extends ConsumerWidget {
  const _NavRail({required this.selectedIndex, required this.coreBoardId});
  final int selectedIndex;
  final String? coreBoardId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final editingLocked = ref.watch(settingsProvider).editingLocked;

    // When locked, Edit (logical index 3) is removed; Settings shifts to 3.
    // indexMap maps visual position → logical route index for _navigate().
    final indexMap =
        editingLocked ? const [0, 1, 2, 4] : const [0, 1, 2, 3, 4];

    return NavigationRail(
      selectedIndex: selectedIndex.clamp(0, indexMap.length - 1),
      labelType: NavigationRailLabelType.all,
      groupAlignment: -0.9,
      onDestinationSelected: (i) => _navigate(context, indexMap[i], coreBoardId),
      destinations: [
        const NavigationRailDestination(
          icon: Icon(Icons.grid_view_rounded),
          label: Text('Board'),
        ),
        const NavigationRailDestination(
          icon: Icon(Icons.category_rounded),
          label: Text('Categories'),
        ),
        const NavigationRailDestination(
          icon: Icon(Icons.star_rounded),
          label: Text('Favorites'),
        ),
        if (!editingLocked)
          const NavigationRailDestination(
            icon: Icon(Icons.edit_rounded),
            label: Text('Edit'),
          ),
        const NavigationRailDestination(
          icon: Icon(Icons.settings_rounded),
          label: Text('Settings'),
        ),
      ],
    );
  }
}

class _BottomNav extends StatelessWidget {
  const _BottomNav({required this.selectedIndex, required this.coreBoardId});
  final int selectedIndex;
  final String? coreBoardId;

  @override
  Widget build(BuildContext context) {
    return NavigationBar(
      selectedIndex: selectedIndex.clamp(0, 2),
      onDestinationSelected: (i) => _navigate(context, i, coreBoardId),
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.grid_view_rounded),
          label: 'Board',
        ),
        NavigationDestination(
          icon: Icon(Icons.category_rounded),
          label: 'Categories',
        ),
        NavigationDestination(
          icon: Icon(Icons.star_rounded),
          label: 'Favorites',
        ),
      ],
    );
  }
}

void _navigate(BuildContext context, int index, String? coreBoardId) {
  switch (index) {
    case 0:
      if (coreBoardId != null) {
        context.go('${AppRouter.board}/$coreBoardId');
      } else {
        context.go(AppRouter.board);
      }
    case 1:
      context.go('${AppRouter.board}/${SeedBoardIds.categories}');
    case 2:
      context.go(AppRouter.favorites);
    case 3:
      context.go(AppRouter.editor);
    case 4:
      context.go(AppRouter.settings);
  }
}

/// Well-known seed board ids used for navigation defaults.
class SeedBoardIds {
  SeedBoardIds._();
  static const String categories = 'board-categories';
}
