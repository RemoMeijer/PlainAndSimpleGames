# Plain & Simple Games

Classic games, plain and simple: they open instantly and play by their classic rules.
Solitaire comes first; more games follow, one per release.

For Android and iOS, built with Flutter.

## What it is not

- **No ads, no tracking, no accounts, no purchases.**
- **No network.** The Android app does not even request the internet permission.
- **No cloud.** Your saves and statistics stay on your device, and are not included in
  device backups.

The full privacy policy, as the app stores link to it: [PRIVACY.md](PRIVACY.md).

## Building

The exact Flutter version is in [`flutter-version`](flutter-version).

```bash
flutter pub get        # app + core, one shared pubspec.lock
tool/check.sh          # every check: rules, formatting, analysis, all tests
flutter run
```

Release builds use the flags in [`tool/release_flags.sh`](tool/release_flags.sh)
(`--obfuscate --split-debug-info=build/symbols`), both for the checked APKs and the Play bundle;
a store or F-Droid build must use the same flags, or it won't match what the checks measured.

The repo root is the Flutter app. The game logic lives in [`core/`](core/), a pure Dart
package without Flutter. How it fits together: [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md). How to
contribute: [docs/CONTRIBUTING.md](docs/CONTRIBUTING.md).

## License

Copyright © the Plain & Simple Games authors.

This program is free software: you can redistribute it and/or modify it under the terms of the
GNU General Public License as published by the Free Software Foundation, either version 3 of the
License, or (at your option) any later version (**GPL-3.0-or-later**). See [`LICENSE`](LICENSE).

As an additional permission under section 7 of that licence, the program may also be distributed
through app stores such as Apple's App Store; all other terms of the licence still apply. See
[`LICENSE-EXCEPTION`](LICENSE-EXCEPTION).
