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

## Transport data tools

| Script | Purpose |
| --- | --- |
| check_shuttle_schedule.dart | Fetches official shuttle schedules. |
| export_shuttle_schedule.dart | Exports schedules to Firestore-compatible JSON. |
| import_shuttle_schedule.py | Validates and imports shuttle documents. |
| test_import_shuttle_schedule.py | Tests importer validation. |

### Export official shuttle schedules

    dart run tools/export_shuttle_schedule.dart

Source: https://www.sabanciuniv.edu/tr/kampus-shuttle-seferleri

The current snapshot contains 6 routes and 152 departure times.
Weekday, Saturday and Sunday schedules are stored separately.
Special service conditions and fares must be verified on the official website.

### Validate without writing to Firebase

    python tools/import_shuttle_schedule.py

Dry-run mode requires no Firebase credentials.

### Run importer tests

    python -m unittest discover -s tools -p "test_import_shuttle_schedule.py" -v

### Import into Firestore

Requires authorized Google Cloud credentials and project permissions.

    python -m pip install firebase-admin
    python tools/import_shuttle_schedule.py --project PROJECT_ID --apply

Replace PROJECT_ID with the approved Firebase project ID.

The importer requires explicit confirmation and uses an atomic create-only batch.
Existing documents are not overwritten.
Firebase Admin SDK uses IAM permissions rather than client security rules.
Never commit credentials or private keys.
Do not commit real credentials; pass them only on the command line.