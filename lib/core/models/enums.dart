/// Core domain enumerations shared across features.
///
/// These are intentionally storage-agnostic. The persistence layer (Drift)
/// maps them to/from text columns so the schema stays human-readable and
/// forward-compatible across migrations.
library;

/// What a tile does when activated.
enum TileKind {
  /// Appends a word/phrase to the composer and (optionally) speaks it.
  word,

  /// Opens another board without adding anything to the composer.
  category,

  /// A deliberately empty slot. Kept so vocabulary locations stay stable
  /// instead of silently reflowing (spec: "Keep vocabulary locations stable").
  empty;

  String get asDbValue => name;

  static TileKind fromDbValue(String value) =>
      TileKind.values.firstWhere((e) => e.name == value, orElse: () => TileKind.empty);
}

/// Semantic colour category for a tile. Colour is *supplementary* — it is
/// never the only signal (labels and symbols always carry the meaning).
enum ColorRole {
  /// Pronouns — green.
  pronoun,

  /// Actions / verbs — blue.
  action,

  /// Nouns — yellow.
  noun,

  /// Descriptors / feelings — purple.
  descriptor,

  /// Urgent controls (Yes/No/Stop/Help, refusal, pain) — pink.
  urgent,

  /// Navigation / category folders — neutral surface.
  category,

  /// Neutral default.
  neutral;

  String get asDbValue => name;

  static ColorRole fromDbValue(String value) => ColorRole.values
      .firstWhere((e) => e.name == value, orElse: () => ColorRole.neutral);
}

/// Available visual themes. "system" follows the platform brightness.
enum AppThemeMode {
  system,
  dark,
  light,
  highContrast,
  monochrome;

  String get asDbValue => name;

  static AppThemeMode fromDbValue(String value) => AppThemeMode.values
      .firstWhere((e) => e.name == value, orElse: () => AppThemeMode.dark);

  String get label => switch (this) {
        AppThemeMode.system => 'Follow system',
        AppThemeMode.dark => 'Dark',
        AppThemeMode.light => 'Light',
        AppThemeMode.highContrast => 'High contrast',
        AppThemeMode.monochrome => 'Monochrome',
      };
}

/// How symbols are rendered on tiles (accessibility / sensory preference).
enum SymbolDisplayMode {
  /// Symbol + text label (default).
  symbolAndText,

  /// Symbol only, no text label.
  symbolOnly,

  /// Text label only, no symbol.
  textOnly;

  String get asDbValue => name;

  static SymbolDisplayMode fromDbValue(String value) => SymbolDisplayMode.values
      .firstWhere((e) => e.name == value, orElse: () => SymbolDisplayMode.symbolAndText);
}
