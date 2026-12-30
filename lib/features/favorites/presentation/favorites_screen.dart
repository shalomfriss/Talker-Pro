import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../core/models/composer_item.dart';
import '../../../core/speech/speech_controller.dart';

/// User-pinned phrases. Phrases are added explicitly and never auto-reordered
/// (spec). Each can be spoken directly or loaded into the composer (FR-13).
class FavoritesScreen extends ConsumerWidget {
  const FavoritesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final favoritesAsync = ref.watch(favoritesProvider);
    final composer = ref.watch(composerProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Favorites'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.canPop() ? context.pop() : context.go('/board'),
        ),
      ),
      floatingActionButton: composer.isEmpty
          ? null
          : FloatingActionButton.extended(
              onPressed: () async {
                await ref
                    .read(favoritesProvider.notifier)
                    .add(List<ComposerItem>.from(composer));
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Saved current sentence to favorites')),
                  );
                }
              },
              icon: const Icon(Icons.star_rounded),
              label: const Text('Pin current sentence'),
            ),
      body: favoritesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Failed to load favorites: $e')),
        data: (favorites) {
          if (favorites.isEmpty) {
            return const _EmptyFavorites();
          }
          return ListView.separated(
            padding: const EdgeInsets.all(12),
            itemCount: favorites.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final fav = favorites[index];
              return Card(
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  title: Text(
                    fav.phrase,
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
                  ),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Wrap(
                      spacing: 6,
                      children: [
                        for (final item in fav.items)
                          Chip(
                            visualDensity: VisualDensity.compact,
                            label: Text(
                              '${item.emoji ?? ''} ${item.displayText}'.trim(),
                            ),
                          ),
                      ],
                    ),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Load into sentence',
                        icon: const Icon(Icons.playlist_add_rounded),
                        onPressed: () {
                          ref.read(composerProvider.notifier).loadItems(fav.items);
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Loaded into sentence')),
                          );
                        },
                      ),
                      IconButton(
                        tooltip: 'Speak',
                        icon: const Icon(Icons.volume_up_rounded),
                        onPressed: () async {
                          final result = await ref
                              .read(speechControllerProvider)
                              .speak(fav.spokenPhrase);
                          if (context.mounted && !result.ok) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(result.errorMessage!)),
                            );
                          }
                        },
                      ),
                      IconButton(
                        tooltip: 'Remove favorite',
                        icon: const Icon(Icons.delete_outline_rounded),
                        onPressed: () =>
                            ref.read(favoritesProvider.notifier).remove(fav.id),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _EmptyFavorites extends StatelessWidget {
  const _EmptyFavorites();
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.star_border_rounded, size: 64),
            const SizedBox(height: 16),
            Text(
              'No favorites yet',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            const Text(
              'Build a sentence on the board, then come here to pin it.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16),
            ),
          ],
        ),
      ),
    );
  }
}
