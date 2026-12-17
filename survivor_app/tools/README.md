# tools

Developer scripts that are not part of the app build.

| Script | Purpose |
| --- | --- |
| `seed_meals.dart` | Writes the mock dining menu (`lib/data/mock_meals.dart`) to the Firestore `menus` collection. |

## seed_meals.dart

`firestore.rules` only allows admins to write `menus`, so the script signs in
first. Pass the credentials of an account whose `users/{uid}` document has
`role: 'admin'`. Because `cloud_firestore` and `firebase_auth` are Flutter
plugins, run it on a device or emulator from the `survivor_app/` folder:

```sh
flutter run -t tools/seed_meals.dart \
  --dart-define=SEED_EMAIL=<admin email> \
  --dart-define=SEED_PASSWORD=<admin password>
```

The script stops with a clear error if either define is missing, sign-in
fails, or the account is not an admin. On success it logs
`Seeded <n> meals into "menus".`, signs out, and leaves the app running; stop
it with `q`.

Documents use the meal id as document id and are overwritten on each run.
Do not commit real credentials; pass them only on the command line.
