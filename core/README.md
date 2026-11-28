# plainsimplegames_core

The game logic of Plain & Simple Games, as a pure Dart package.

Rules for this package:

- Imports only `dart:` libraries. No Flutter, no `dart:io`.
- No `DateTime.now()` and no `Random()`: time is passed in, randomness comes from the engine's
  own seeded `Rng`.
- No user-facing text: return enums and codes; the app turns them into words.

Run the tests from this folder:

```bash
dart test
```
