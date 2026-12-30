# SpeakEasy

An accessible, offline-first **AAC** (Augmentative and Alternative Communication)
app for autistic and other nonspeaking or minimally speaking people of any age.
Communicate with symbols, text and on-device speech — **no account, no internet,
no reading ability, and no caregiver approval required to communicate.**

> This is an assistive communication tool, not a diagnostic or treatment product.
> The seed vocabulary is illustrative and must be validated with AAC users and
> speech-language professionals before production use.

Built with Flutter (Material 3), Riverpod, Drift/SQLite, `flutter_tts` and
`go_router`, in a feature-first clean architecture.

---

## Features

- **Communication board** — large, colour-coded tiles with symbols; persistent
  sentence composer with speech playback.
- **Persistent quick controls** — Yes / No / Stop / Help on every board, plus a
  separate Stop-speech control. These speak immediately and never disturb the
  draft.
- **Categories** — Food & drink, Needs, Feelings, Activities, People, Places,
  Social, Body & safety. Navigating never clears the composer.
- **Favorites** — explicitly pinned phrases you can speak or reload.
- **Editor** — add/edit/delete tiles, import photos, choose spoken text
  separately from display text, reorder with accessible move controls, create
  categories. Optional caregiver PIN protects editing only — never
  communication.
- **Profiles** — multiple users with fully isolated settings and vocabulary.
- **Backup & restore** — export/import a versioned ZIP (manifest + images),
  validated before replacing data and rolled back on failure.
- **Accessibility & sensory** — themes (dark / light / high-contrast /
  monochrome), text scaling, symbol-only / text-only modes, reduced motion
  (no automatic animation), optional haptics, activation delay, large touch
  targets, Semantics labels for screen readers.
- **Offline-first** — all data in app-private SQLite; speech uses the device's
  on-device TTS. No network permissions, no analytics.

---

## Requirements

- **Flutter** 3.35.x stable, **Dart** 3.9.2 (managed here via
  [FVM](https://fvm.app); see `.fvmrc`).
- Targets **iOS** and **Android** phones and tablets, and modern web browsers.

Dependency versions are pinned for Dart 3.9.2 compatibility (see the note at the
top of `pubspec.yaml`): `drift`/`drift_dev` are held at 2.28.1 (keeps `sqlite3`
on the 2.x line) and `flutter_riverpod` below 3.4.1. Re-verify constraints
before bumping the SDK.

---

## Getting started

```bash
# Install dependencies
fvm flutter pub get

# Generate the Drift database code (needed after changing lib/core/database/*)
fvm dart run build_runner build --delete-conflicting-outputs

# Run on a connected device / simulator
fvm flutter run

# Static analysis (expect: No issues found!)
fvm flutter analyze

# Unit + widget tests (fast, no device needed)
fvm flutter test

# Integration test (requires a booted simulator/emulator or device)
fvm flutter test integration_test/app_test.dart
```

If you don't use FVM, drop the `fvm` prefix and ensure your global Flutter is
3.35.x / Dart 3.9.2.

## Web release

Build with `fvm flutter build web --release --no-web-resources-cdn` and serve
the contents of `build/web/` from the root of a static HTTPS site. Localhost
also works for testing. The browser stores vocabulary and imported photos
locally and uses the offline voices available through its speech engine.
Open the site online once so the browser can cache the app and its assets.

The web runtime uses `drift_worker.js` from Drift 2.28.1 and `sqlite3.wasm`
from sqlite3 2.9.4. Update these files with the corresponding upstream release
assets when upgrading those dependencies.

---

## Architecture

Feature-first clean architecture. The presentation layer depends only on the
`AppRepository` and `SpeechService` interfaces, which are injected at boot
(`lib/app/bootstrap.dart`) — so the same UI runs against in-memory + fake-speech
adapters in tests and Drift + on-device TTS in release.

```
lib/
  app/            bootstrap, router, theme, Riverpod providers, root widget
  core/
    models/       immutable domain entities + enums + seed vocabulary
    data/         AppRepository interface + in-memory implementation
    database/     Drift schema, connection, Drift-backed repository
    speech/       SpeechService interface, flutter_tts + fake adapters, controller
    assets/       ImageStore (private-storage image import)
    backup/       BackupData manifest + BackupService (ZIP export/import)
    security/     caregiver PIN hashing
  features/
    board/        communication board, grid, tiles, quick controls
    composer/     sentence composer bar
    favorites/    pinned phrases
    editor/       edit mode, tile editor, PIN gate
    settings/     voice, theme, sensory, privacy
    profiles/     add/switch/rename/delete + PIN
    backup/       export/import screen
test/             unit + widget tests (acceptance coverage)
integration_test/ end-to-end flow
```

Key design rules (from the spec):

- Composer state is **separate** from board navigation (a global provider), so
  moving between boards never disturbs the draft.
- TTS requests are **serialized**: explicit Speak replaces the prior utterance;
  Stop cancels. TTS never blocks the UI; failures are non-blocking and keep the
  text visible.
- Multi-row edits (tile reorder, import) run in **database transactions**;
  imports **roll back** on failure.
- Vocabulary locations stay **stable** for a configured layout (empty slots are
  preserved, not reflowed).

---

## Data model

`Profile(id, name, settings, caregiverPinHash?)` ·
`Board(id, profileId, title, rows, columns, isCore, tiles)` ·
`Tile(id, boardId, slot, kind[word|category|empty], label, spokenText,
colorRole, emoji?, assetRef?, targetBoardId?)` ·
`QuickControl` (per profile) · `Favorite(id, profileId, items, sortOrder,
label?)` · `ComposerItem(id, tileId?, displayText, spokenText, emoji?,
assetRef?)` · `ComposerDraft` (per profile) · `AppMeta` (active profile id).

UUIDs throughout, a unique `(boardId, slot)` constraint, foreign keys with
cascade delete, and a schema-versioned migration strategy.

---

## Tests & acceptance coverage

`fvm flutter test` runs the suite. Mapping to the spec's acceptance tests:

| Acceptance test | Covered by |
|---|---|
| 1 Compose I→want→water and speak exact phrase | `board_composer_test` AT1, integration |
| 2 Navigate categories preserves phrase | `board_composer_test` AT2 |
| 3 Undo / remove / clear / stop independent | `board_composer_test` AT3 |
| 4 Quick controls available + preserve draft | `board_composer_test` AT4 |
| 5 Edit survives restart | `drift_repository_test` AT5 |
| 6 Export/import; corrupt archive fails safely | `backup_test` AT6 |
| 7 Missing voice → accessible error, keeps phrase | `board_composer_test` AT7 |
| 8 200% text scale, no overflow | `accessibility_test` AT8 |
| 9 Screen reader can read/select tiles | `accessibility_test` AT9 |
| 11 Rapid taps keep words, no duplicate speech | `board_composer_test` AT11 |
| 12 Profile switching isolates vocabulary | `profiles_test` AT12 |
| 13 Edit lock never blocks communication | `edit_lock_test` + `profiles_test` AT13 |

Items that require real hardware (10 no network traffic; on-device screen
reader / switch access; physical-device TTS) are listed in the device checklist
below.

---

## Manual device verification checklist

Run these on a physical iOS and Android device (and at least one tablet):

- [ ] Fresh install in **airplane mode**: seeded board appears, no sign-in;
      with a local voice installed, I → want → water speaks the exact phrase.
- [ ] Toggle **VoiceOver** (iOS) / **TalkBack** (Android): every tile is
      focusable, labelled, and activatable; focus is stable after category
      changes.
- [ ] **External keyboard** / **switch access**: tiles can be selected, the
      board navigated, and phrases spoken.
- [ ] **200% system text size**, phone and tablet, portrait and landscape:
      no clipped or inaccessible controls (content paginates/scrolls).
- [ ] Import a **custom photo** onto a tile; export a backup; re-import it;
      confirm a corrupted ZIP is rejected without data loss.
- [ ] Remove the system voice: Speak shows an accessible error and the phrase
      remains.
- [ ] Confirm **no network traffic** is required for any core operation.

---

## Privacy

SpeakEasy stores everything locally in app-private storage. It requests no
network or analytics permissions. Phrase history is **off by default**, local
only, and clearable. Backups are created only when you explicitly export, and
shared only via the destination you choose.

See [`assets/licenses/ATTRIBUTION.md`](assets/licenses/ATTRIBUTION.md) for
symbol and dependency attribution.
