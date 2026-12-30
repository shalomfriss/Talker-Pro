import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'enums.dart';

/// Per-profile user preferences. Persisted as JSON in `Profile.settingsJson`
/// and also mirrored into typed columns where useful.
@immutable
class AppSettings {
  const AppSettings({
    this.themeMode = AppThemeMode.dark,
    this.textScale = 1.0,
    this.voiceId,
    this.locale = 'en-US',
    this.speechRate = 0.5,
    this.pitch = 1.0,
    this.tapToSpeak = false,
    this.haptics = false,
    this.activationDelayMs = 0,
    this.historyEnabled = false,
    this.symbolDisplayMode = SymbolDisplayMode.symbolAndText,
    this.reducedMotion = true,
    this.speakOnCompose = false,
    this.clearAfterSpeak = false,
    this.gridColumns = 3,
    this.gridSpacing = 10.0,
    this.editingLocked = false,
    this.buildSentence = false,
    this.categoriesGridColumns = 3,
    this.categoriesGridSpacing = 10.0,
    this.brightBlink = false,
    this.sfxEnabled = false,
    this.sfxSound = 'chime',
  });

  final AppThemeMode themeMode;

  /// Additional user text scale multiplier (on top of the OS setting).
  final double textScale;

  /// Platform voice identifier (null = device default).
  final String? voiceId;

  final String locale;

  /// TTS speech rate, 0.0–1.0 (flutter_tts scale).
  final double speechRate;

  /// TTS pitch, 0.5–2.0.
  final double pitch;

  /// When true, tapping a word tile speaks it immediately in addition to
  /// appending it (spec FR-14, default off).
  final bool tapToSpeak;

  final bool haptics;

  /// Dwell/activation delay before a tap registers (accessibility).
  final int activationDelayMs;

  /// Optional local-only phrase history. Disabled by default (spec).
  final bool historyEnabled;

  final SymbolDisplayMode symbolDisplayMode;

  /// Suppresses non-essential animation (spec: reduced motion). On by default
  /// because the spec forbids automatic animation.
  final bool reducedMotion;

  /// Speaks each word as it is added while composing. Distinct from
  /// [tapToSpeak] which also applies to quick controls.
  final bool speakOnCompose;

  /// Whether pressing Speak clears the composer afterwards. Default off —
  /// "Speaking does not clear composer unless explicitly configured" (FR-05).
  final bool clearAfterSpeak;

  /// Number of tile columns in the board grid (2–6). Controls cell size.
  final int gridColumns;

  /// Gap between tiles in logical pixels (2–24).
  final double gridSpacing;

  /// When true, all board/tile editing controls are hidden throughout the app.
  final bool editingLocked;

  /// When true, tapping a word tile adds it to the sentence composer (default
  /// behaviour). When false, tapping speaks the word immediately without
  /// touching the composer.
  final bool buildSentence;

  /// Tile columns for the dedicated categories navigation board (2–15).
  final int categoriesGridColumns;

  /// Gap between tiles on the categories board in logical pixels (2–24).
  final double categoriesGridSpacing;

  /// When true, tapping a tile triggers a bright flash animation.
  final bool brightBlink;

  /// When true, tapping a tile plays a sound effect.
  final bool sfxEnabled;

  /// Which sound effect to play. One of: chime, pop, click, ping, soft.
  final String sfxSound;

  AppSettings copyWith({
    AppThemeMode? themeMode,
    double? textScale,
    Object? voiceId = _sentinel,
    String? locale,
    double? speechRate,
    double? pitch,
    bool? tapToSpeak,
    bool? haptics,
    int? activationDelayMs,
    bool? historyEnabled,
    SymbolDisplayMode? symbolDisplayMode,
    bool? reducedMotion,
    bool? speakOnCompose,
    bool? clearAfterSpeak,
    int? gridColumns,
    double? gridSpacing,
    bool? editingLocked,
    bool? buildSentence,
    int? categoriesGridColumns,
    double? categoriesGridSpacing,
    bool? brightBlink,
    bool? sfxEnabled,
    String? sfxSound,
  }) {
    return AppSettings(
      themeMode: themeMode ?? this.themeMode,
      textScale: textScale ?? this.textScale,
      voiceId: voiceId == _sentinel ? this.voiceId : voiceId as String?,
      locale: locale ?? this.locale,
      speechRate: speechRate ?? this.speechRate,
      pitch: pitch ?? this.pitch,
      tapToSpeak: tapToSpeak ?? this.tapToSpeak,
      haptics: haptics ?? this.haptics,
      activationDelayMs: activationDelayMs ?? this.activationDelayMs,
      historyEnabled: historyEnabled ?? this.historyEnabled,
      symbolDisplayMode: symbolDisplayMode ?? this.symbolDisplayMode,
      reducedMotion: reducedMotion ?? this.reducedMotion,
      speakOnCompose: speakOnCompose ?? this.speakOnCompose,
      clearAfterSpeak: clearAfterSpeak ?? this.clearAfterSpeak,
      gridColumns: gridColumns ?? this.gridColumns,
      gridSpacing: gridSpacing ?? this.gridSpacing,
      editingLocked: editingLocked ?? this.editingLocked,
      buildSentence: buildSentence ?? this.buildSentence,
      categoriesGridColumns: categoriesGridColumns ?? this.categoriesGridColumns,
      categoriesGridSpacing: categoriesGridSpacing ?? this.categoriesGridSpacing,
      brightBlink: brightBlink ?? this.brightBlink,
      sfxEnabled: sfxEnabled ?? this.sfxEnabled,
      sfxSound: sfxSound ?? this.sfxSound,
    );
  }

  Map<String, dynamic> toJson() => {
        'themeMode': themeMode.asDbValue,
        'textScale': textScale,
        'voiceId': voiceId,
        'locale': locale,
        'speechRate': speechRate,
        'pitch': pitch,
        'tapToSpeak': tapToSpeak,
        'haptics': haptics,
        'activationDelayMs': activationDelayMs,
        'historyEnabled': historyEnabled,
        'symbolDisplayMode': symbolDisplayMode.asDbValue,
        'reducedMotion': reducedMotion,
        'speakOnCompose': speakOnCompose,
        'clearAfterSpeak': clearAfterSpeak,
        'gridColumns': gridColumns,
        'gridSpacing': gridSpacing,
        'editingLocked': editingLocked,
        'buildSentence': buildSentence,
        'categoriesGridColumns': categoriesGridColumns,
        'categoriesGridSpacing': categoriesGridSpacing,
        'brightBlink': brightBlink,
        'sfxEnabled': sfxEnabled,
        'sfxSound': sfxSound,
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    double asDouble(Object? v, double fallback) =>
        v is num ? v.toDouble() : fallback;
    int asInt(Object? v, int fallback) => v is num ? v.toInt() : fallback;
    bool asBool(Object? v, bool fallback) => v is bool ? v : fallback;

    return AppSettings(
      themeMode: AppThemeMode.fromDbValue(json['themeMode'] as String? ?? 'dark'),
      textScale: asDouble(json['textScale'], 1.0),
      voiceId: json['voiceId'] as String?,
      locale: json['locale'] as String? ?? 'en-US',
      speechRate: asDouble(json['speechRate'], 0.5),
      pitch: asDouble(json['pitch'], 1.0),
      tapToSpeak: asBool(json['tapToSpeak'], false),
      haptics: asBool(json['haptics'], false),
      activationDelayMs: asInt(json['activationDelayMs'], 0),
      historyEnabled: asBool(json['historyEnabled'], false),
      symbolDisplayMode:
          SymbolDisplayMode.fromDbValue(json['symbolDisplayMode'] as String? ?? 'symbolAndText'),
      reducedMotion: asBool(json['reducedMotion'], true),
      speakOnCompose: asBool(json['speakOnCompose'], false),
      clearAfterSpeak: asBool(json['clearAfterSpeak'], false),
      gridColumns: asInt(json['gridColumns'], 3).clamp(2, 15),
      gridSpacing: asDouble(json['gridSpacing'], 10.0).clamp(2.0, 24.0),
      editingLocked: asBool(json['editingLocked'], false),
      buildSentence: asBool(json['buildSentence'], false),
      categoriesGridColumns: asInt(json['categoriesGridColumns'], 3).clamp(2, 15),
      categoriesGridSpacing: asDouble(json['categoriesGridSpacing'], 10.0).clamp(2.0, 24.0),
      brightBlink: asBool(json['brightBlink'], false),
      sfxEnabled: asBool(json['sfxEnabled'], false),
      sfxSound: json['sfxSound'] as String? ?? 'chime',
    );
  }

  String encode() => jsonEncode(toJson());

  factory AppSettings.decode(String source) {
    if (source.trim().isEmpty) return const AppSettings();
    try {
      return AppSettings.fromJson(jsonDecode(source) as Map<String, dynamic>);
    } catch (_) {
      return const AppSettings();
    }
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppSettings &&
          themeMode == other.themeMode &&
          textScale == other.textScale &&
          voiceId == other.voiceId &&
          locale == other.locale &&
          speechRate == other.speechRate &&
          pitch == other.pitch &&
          tapToSpeak == other.tapToSpeak &&
          haptics == other.haptics &&
          activationDelayMs == other.activationDelayMs &&
          historyEnabled == other.historyEnabled &&
          symbolDisplayMode == other.symbolDisplayMode &&
          reducedMotion == other.reducedMotion &&
          speakOnCompose == other.speakOnCompose &&
          clearAfterSpeak == other.clearAfterSpeak &&
          gridColumns == other.gridColumns &&
          gridSpacing == other.gridSpacing &&
          editingLocked == other.editingLocked &&
          buildSentence == other.buildSentence &&
          categoriesGridColumns == other.categoriesGridColumns &&
          categoriesGridSpacing == other.categoriesGridSpacing &&
          brightBlink == other.brightBlink &&
          sfxEnabled == other.sfxEnabled &&
          sfxSound == other.sfxSound;

  @override
  int get hashCode => Object.hash(
        themeMode,
        textScale,
        voiceId,
        locale,
        speechRate,
        pitch,
        tapToSpeak,
        haptics,
        activationDelayMs,
        historyEnabled,
        symbolDisplayMode,
        reducedMotion,
        speakOnCompose,
        clearAfterSpeak,
        gridColumns,
        gridSpacing,
        editingLocked,
        buildSentence,
        categoriesGridColumns,
        categoriesGridSpacing,
        brightBlink,
        sfxEnabled,
        sfxSound,
      );
}

const Object _sentinel = Object();
