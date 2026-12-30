import 'app_settings.dart';
import 'board.dart';
import 'composer_item.dart';
import 'enums.dart';
import 'profile.dart';
import 'tile.dart';

/// A fully-constructed seed vocabulary for a brand-new profile.
///
/// IDs are deterministic so the core board and quick controls are stable and
/// testable (FR-01 "usable seeded board without onboarding"). User-created
/// entities use runtime UUIDs instead.
class SeedBundle {
  const SeedBundle({
    required this.profile,
    required this.boards,
    required this.quickControls,
    required this.favorites,
  });

  final Profile profile;

  /// All boards: the core board first, then the categories index board, then
  /// each category's word board.
  final List<Board> boards;

  /// Persistent Yes / No / Stop / Help controls (shown on every board).
  final List<Tile> quickControls;

  final List<Favorite> favorites;

  Board get coreBoard => boards.firstWhere((b) => b.isCore);
}

/// Builds the default starter vocabulary described in the specification.
///
/// Seed is illustrative and fully customizable — not a clinical prescription.
class SeedData {
  SeedData._();

  static const String defaultProfileId = 'profile-default';
  static const String coreBoardId = 'board-core';
  static const String categoriesBoardId = 'board-categories';

  static SeedBundle build() {
    final boards = <Board>[
      _coreBoard(),
      ..._categoryBoards(),
    ];
    return SeedBundle(
      profile: const Profile(
        id: defaultProfileId,
        name: 'Me',
        settings: AppSettings(),
      ),
      boards: boards,
      quickControls: _quickControls(),
      favorites: _favorites(),
    );
  }

  /// Builds a fresh seed vocabulary for a *new* profile by remapping all ids so
  /// they don't collide with other profiles' boards/tiles.
  static SeedBundle buildForProfile(String profileId, String name) {
    final base = build();
    String rid(String id) => '$profileId:$id';

    final boards = [
      for (final b in base.boards)
        b.copyWith(
          id: rid(b.id),
          profileId: profileId,
          tiles: [
            for (final t in b.tiles)
              t.copyWith(
                id: rid(t.id),
                boardId: rid(b.id),
                targetBoardId:
                    t.targetBoardId == null ? null : rid(t.targetBoardId!),
              ),
          ],
        ),
    ];
    final quick = [
      for (final t in base.quickControls) t.copyWith(id: rid(t.id)),
    ];
    final favorites = [
      for (final f in base.favorites)
        f.copyWith(id: rid(f.id), profileId: profileId),
    ];
    return SeedBundle(
      profile: Profile(
        id: profileId,
        name: name,
        settings: const AppSettings(),
      ),
      boards: boards,
      quickControls: quick,
      favorites: favorites,
    );
  }

  // --- Core board: stable 15 slots (5 columns x 3 rows). -------------------

  static Board _coreBoard() {
    final words = <_W>[
      _W('I', '🙋', ColorRole.pronoun),
      _W('want', '🤲', ColorRole.action),
      _W('not', '🚫', ColorRole.descriptor),
      _W('more', '➕', ColorRole.action),
      _W('finished', '✅', ColorRole.action),
      _W('you', '👉', ColorRole.pronoun),
      _W('go', '➡️', ColorRole.action),
      _W('eat', '🍽️', ColorRole.action),
      _W('drink', '🥤', ColorRole.action),
      _W('play', '🎮', ColorRole.action),
      _W('feel', '💗', ColorRole.action),
      _W('like', '👍', ColorRole.action),
      _W('different', '🔀', ColorRole.descriptor),
      _W('need', '❗', ColorRole.action),
      _W('look', '👀', ColorRole.action),
    ];
    return Board(
      id: coreBoardId,
      profileId: defaultProfileId,
      title: 'My Speech Board',
      rows: 3,
      columns: 5,
      isCore: true,
      tiles: [
        for (var i = 0; i < words.length; i++)
          words[i].toTile('tile-core-$i', coreBoardId, i),
      ],
    );
  }

  // --- Category index board + per-category word boards. --------------------

  static List<Board> _categoryBoards() {
    final categories = <_Category>[
      _Category('food', 'Food & drink', '🍽️', ColorRole.noun, [
        _W('water', '💧', ColorRole.noun),
        _W('apple', '🍎', ColorRole.noun),
        _W('pizza', '🍕', ColorRole.noun),
        _W('sandwich', '🥪', ColorRole.noun),
      ]),
      _Category('needs', 'Needs', '🧩', ColorRole.urgent, [
        _W('bathroom', '🚻', ColorRole.urgent),
        _W('pain', '🤕', ColorRole.urgent),
        _W('break', '⏸️', ColorRole.urgent),
        _W('quiet', '🤫', ColorRole.urgent),
        _W('hungry', '🍽️', ColorRole.urgent),
        _W('thirsty', '🥤', ColorRole.urgent),
      ]),
      _Category('feelings', 'Feelings', '😊', ColorRole.descriptor, [
        _W('happy', '😊', ColorRole.descriptor),
        _W('sad', '😢', ColorRole.descriptor),
        _W('angry', '😠', ColorRole.descriptor),
        _W('worried', '😟', ColorRole.descriptor),
        _W('overwhelmed', '🥵', ColorRole.descriptor),
      ]),
      _Category('activities', 'Activities', '🎨', ColorRole.action, [
        _W('read', '📖', ColorRole.action),
        _W('music', '🎵', ColorRole.action),
        _W('outside', '🌳', ColorRole.action),
        _W('rest', '😴', ColorRole.action),
      ]),
      _Category('people', 'People', '👥', ColorRole.pronoun, [
        _W('me', '🙋', ColorRole.pronoun),
        _W('you', '👉', ColorRole.pronoun),
        _W('friend', '🧑‍🤝‍🧑', ColorRole.pronoun),
        _W('family', '👨‍👩‍👧', ColorRole.pronoun),
      ]),
      _Category('places', 'Places', '🏠', ColorRole.noun, [
        _W('home', '🏠', ColorRole.noun),
        _W('school', '🏫', ColorRole.noun),
        _W('work', '💼', ColorRole.noun),
        _W('outside', '🌳', ColorRole.noun),
      ]),
      _Category('social', 'Social', '👋', ColorRole.action, [
        _W('hello', '👋', ColorRole.action),
        _W('goodbye', '👋', ColorRole.action),
        _W('thank you', '🙏', ColorRole.action),
        _W('please', '🙏', ColorRole.action),
      ]),
      _Category('safety', 'Body & safety', '🛡️', ColorRole.urgent, [
        _W('hurt', '🤕', ColorRole.urgent),
        _W("don't touch me", '✋', ColorRole.urgent),
        _W('I need privacy', '🚪', ColorRole.urgent),
        _W("I don't understand", '❓', ColorRole.urgent),
      ]),
    ];

    // Index board whose tiles navigate to each category's word board.
    final indexBoard = Board(
      id: categoriesBoardId,
      profileId: defaultProfileId,
      title: 'Categories',
      rows: 2,
      columns: 4,
      isCore: false,
      tiles: [
        for (var i = 0; i < categories.length; i++)
          Tile(
            id: 'tile-cat-${categories[i].key}',
            boardId: categoriesBoardId,
            slot: i,
            kind: TileKind.category,
            label: categories[i].title,
            spokenText: categories[i].title,
            colorRole: ColorRole.category,
            emoji: categories[i].emoji,
            targetBoardId: 'board-${categories[i].key}',
          ),
      ],
    );

    final wordBoards = <Board>[
      for (final c in categories)
        Board(
          id: 'board-${c.key}',
          profileId: defaultProfileId,
          title: c.title,
          rows: 3,
          columns: 4,
          isCore: false,
          tiles: [
            for (var i = 0; i < c.words.length; i++)
              c.words[i].toTile('tile-${c.key}-$i', 'board-${c.key}', i),
          ],
        ),
    ];

    return [indexBoard, ...wordBoards];
  }

  // --- Persistent quick controls (urgent, always available). ---------------

  static List<Tile> _quickControls() {
    final controls = <_W>[
      _W('Yes', '👍', ColorRole.urgent),
      _W('No', '✋', ColorRole.urgent),
      _W('Stop', '🛑', ColorRole.urgent),
      _W('Help', '🤝', ColorRole.urgent),
    ];
    return [
      for (var i = 0; i < controls.length; i++)
        controls[i].toTile('tile-quick-${controls[i].label.toLowerCase()}', '', i),
    ];
  }

  static List<Favorite> _favorites() {
    // A couple of example pinned phrases to demonstrate the feature. Users add
    // their own explicitly; these are illustrative only.
    return [
      Favorite(
        id: 'fav-seed-0',
        profileId: defaultProfileId,
        sortOrder: 0,
        items: const [
          ComposerItem(id: 'fav0-i', displayText: 'I', spokenText: 'I', emoji: '🙋'),
          ComposerItem(
              id: 'fav0-want', displayText: 'want', spokenText: 'want', emoji: '🤲'),
          ComposerItem(
              id: 'fav0-break', displayText: 'break', spokenText: 'a break', emoji: '⏸️'),
        ],
      ),
    ];
  }
}

/// Internal seed word helper.
class _W {
  const _W(this.label, this.emoji, this.role);
  final String label;
  final String emoji;
  final ColorRole role;

  Tile toTile(String id, String boardId, int slot) => Tile(
        id: id,
        boardId: boardId,
        slot: slot,
        kind: TileKind.word,
        label: label,
        spokenText: label,
        colorRole: role,
        emoji: emoji,
      );
}

class _Category {
  const _Category(this.key, this.title, this.emoji, this.role, this.words);
  final String key;
  final String title;
  final String emoji;
  final ColorRole role;
  final List<_W> words;
}
