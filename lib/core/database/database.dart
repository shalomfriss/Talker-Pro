import 'package:drift/drift.dart';

import 'connection.dart' as conn;

part 'database.g.dart';

/// Profiles. Each row owns its boards, tiles, favorites and composer draft.
@DataClassName('ProfileRow')
class Profiles extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get settingsJson => text().withDefault(const Constant('{}'))();
  TextColumn get caregiverPinHash => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('BoardRow')
class Boards extends Table {
  TextColumn get id => text()();
  TextColumn get profileId =>
      text().references(Profiles, #id, onDelete: KeyAction.cascade)();
  TextColumn get title => text()();
  IntColumn get rows => integer().withDefault(const Constant(3))();
  IntColumn get columns => integer().withDefault(const Constant(5))();
  BoolColumn get isCore => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('TileRow')
class Tiles extends Table {
  TextColumn get id => text()();
  TextColumn get boardId =>
      text().references(Boards, #id, onDelete: KeyAction.cascade)();
  IntColumn get slot => integer()();
  TextColumn get kind => text()();
  TextColumn get label => text()();
  TextColumn get spokenText => text()();
  TextColumn get colorRole => text()();
  TextColumn get emoji => text().nullable()();
  TextColumn get assetRef => text().nullable()();
  TextColumn get targetBoardId => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};

  // One tile per slot per board (spec: unique board/slot constraint).
  @override
  List<Set<Column>> get uniqueKeys => [
        {boardId, slot},
      ];
}

/// Persistent Yes/No/Stop/Help controls, per profile (not board tiles).
@DataClassName('QuickControlRow')
class QuickControls extends Table {
  TextColumn get id => text()();
  TextColumn get profileId =>
      text().references(Profiles, #id, onDelete: KeyAction.cascade)();
  IntColumn get slot => integer()();
  TextColumn get label => text()();
  TextColumn get spokenText => text()();
  TextColumn get colorRole => text()();
  TextColumn get emoji => text().nullable()();
  TextColumn get assetRef => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('FavoriteRow')
class Favorites extends Table {
  TextColumn get id => text()();
  TextColumn get profileId =>
      text().references(Profiles, #id, onDelete: KeyAction.cascade)();
  TextColumn get phraseJson => text()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  TextColumn get label => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Persisted composer draft, one per profile.
@DataClassName('ComposerDraftRow')
class ComposerDrafts extends Table {
  TextColumn get profileId =>
      text().references(Profiles, #id, onDelete: KeyAction.cascade)();
  TextColumn get itemsJson => text().withDefault(const Constant('[]'))();

  @override
  Set<Column> get primaryKey => {profileId};
}

/// Small key/value store for app-level metadata (e.g. active profile id).
@DataClassName('AppMetaRow')
class AppMeta extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

@DriftDatabase(
  tables: [
    Profiles,
    Boards,
    Tiles,
    QuickControls,
    Favorites,
    ComposerDrafts,
    AppMeta,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(conn.openConnection());

  /// Test constructor accepting an in-memory or custom executor.
  AppDatabase.forTesting(super.executor);

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async => m.createAll(),
        beforeOpen: (details) async {
          // Enforce foreign keys so cascade deletes work (spec: FKs).
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );
}
