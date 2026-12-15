# tools

Developer scripts that are not part of the app build.

| Script | Purpose |
| --- | --- |
| `seed_meals.dart` | Writes the mock dining menu (`lib/data/mock_meals.dart`) to the Firestore `meals` collection. |

## seed_meals.dart

Requires the project's Firebase configuration to be in place. Because
`cloud_firestore` is a Flutter plugin, run it on a device or emulator:

```sh
flutter run -t tools/seed_meals.dart
```

Documents use the meal id as document id and are overwritten on each run.
