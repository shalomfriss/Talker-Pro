import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../features/backup/presentation/backup_screen.dart';
import '../features/board/presentation/board_screen.dart';
import '../features/editor/presentation/editor_screen.dart';
import '../features/favorites/presentation/favorites_screen.dart';
import '../features/profiles/presentation/profiles_screen.dart';
import '../features/settings/presentation/settings_screen.dart';

/// Central navigation. The board is the home destination; category boards are
/// addressed by id so vocabulary locations stay stable and deep-linkable.
class AppRouter {
  AppRouter._();

  static const String board = '/board';
  static const String categories = '/categories';
  static const String favorites = '/favorites';
  static const String settings = '/settings';
  static const String editor = '/editor';
  static const String profiles = '/profiles';
  static const String backup = '/backup';

  static GoRouter build() => GoRouter(
        initialLocation: board,
        routes: [
          GoRoute(
            path: board,
            builder: (_, __) => const BoardScreen(),
          ),
          // A specific board by id (core, category index, or a category).
          GoRoute(
            path: '$board/:boardId',
            builder: (_, state) =>
                BoardScreen(boardId: state.pathParameters['boardId']),
          ),
          GoRoute(
            path: favorites,
            builder: (_, __) => const FavoritesScreen(),
          ),
          GoRoute(
            path: settings,
            builder: (_, __) => const SettingsScreen(),
          ),
          GoRoute(
            path: editor,
            builder: (_, state) =>
                EditorScreen(boardId: state.uri.queryParameters['boardId']),
          ),
          GoRoute(
            path: profiles,
            builder: (_, __) => const ProfilesScreen(),
          ),
          GoRoute(
            path: backup,
            builder: (_, __) => const BackupScreen(),
          ),
        ],
        errorBuilder: (_, state) => Scaffold(
          body: Center(child: Text('Route not found: ${state.uri}')),
        ),
      );
}
