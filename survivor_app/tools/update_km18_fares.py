import argparse
import firebase_admin
from firebase_admin import credentials, firestore

PROJECT_ID = "survivor-cs310-group12"

parser = argparse.ArgumentParser()
parser.add_argument("--apply", action="store_true")
args = parser.parse_args()

firebase_admin.initialize_app(
    credentials.ApplicationDefault(),
    {"projectId": PROJECT_ID},
)

db = firestore.client()
ref = db.collection("routes").document("km18")

data = {
    "name": "KM18",
    "type": "Bus",
    "origin": "Sabanci University",
    "destination": "Kurtkoy Mahallesi Metro",
    "studentFare": 22.55,
    "fullFare": 46.20,
    "fareSource": "IETT official Istanbulkart fare tariff",
    "fareSourceUrl": "https://www.iett.istanbul/icerik/IETT-Toplu-Ulasim-ucret-Tarifesi",
    "fareEffectiveFrom": "2026-07-20",
    "fareDecisionNumber": 813,
    "fareDecisionDate": "2026-07-17",
    "scheduleSource": "iett_api",
    "fareUpdatedAt": firestore.SERVER_TIMESTAMP,
}

print("Project:", PROJECT_ID)
print("Document: routes/km18")
print("Student fare: 22.55 TL")
print("Full fare: 46.20 TL")
print("Existing document:", ref.get().exists)

if not args.apply:
    print("\nDRY RUN: No data was written.")
else:
    confirmation = input("Type project ID to confirm: ")

    if confirmation != PROJECT_ID:
        raise SystemExit("Update cancelled.")

    ref.set(data, merge=True)

    saved = ref.get().to_dict()

    assert saved["studentFare"] == 22.55
    assert saved["fullFare"] == 46.20

    print("PASS: KM18 fares verified.")
