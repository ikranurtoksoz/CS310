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
