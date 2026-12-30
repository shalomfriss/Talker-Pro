# Attribution & licenses

## Symbols

SpeakEasy's default symbols are **Unicode emoji**, rendered by the operating
system's own emoji font (Apple Color Emoji on iOS, the system emoji font on
Android). No proprietary or third-party symbol set is bundled, and the app does
**not** imply PECS® certification or use any proprietary AAC symbol library.

Users may replace any tile's symbol with their own photo imported from the
device gallery or camera; those images are stored only in app-private storage.

If you later bundle a custom symbol pack, add each source and its license here
and place the files under `assets/symbols/`.

## Speech

Speech is produced by the device's built-in, on-device text-to-speech engine via
the `flutter_tts` plugin. No speech audio or text is sent over a network.

## Runtime dependencies

All third-party Dart/Flutter packages are used under their respective licenses
(predominantly BSD-3-Clause / MIT / Apache-2.0). Generate the full, exact list
with:

```bash
fvm flutter pub deps --style=compact
```

Primary dependencies:

| Package | Purpose | License (typical) |
|---|---|---|
| flutter, flutter_riverpod | UI + state management | BSD-3-Clause / MIT |
| drift, drift_dev, sqlite3_flutter_libs | local SQLite persistence | MIT / Apache-2.0 |
| flutter_tts | on-device text-to-speech | MIT |
| go_router | navigation | BSD-3-Clause |
| image_picker | import user photos | Apache-2.0 |
| path, path_provider | private file paths | BSD-3-Clause |
| archive | backup ZIP read/write | MIT |
| crypto | asset hashing + PIN hashing | BSD-3-Clause |
| uuid | stable identifiers | MIT |
| file_picker, share_plus | backup import/export | MIT / BSD-3-Clause |

Confirm each package's license text on pub.dev before distribution; license
classifications above are indicative, not authoritative.
