import argparse
import firebase_admin
from firebase_admin import credentials, firestore

PROJECT_ID = "survivor-cs310-group12"

FARES = {
    "shuttle-3": (425, 510),
    "shuttle-6": (300, 370),
    "shuttle-122": (75, 140),
    "shuttle-9": (60, 105),
    "shuttle-125": (90, 160),
    "shuttle-127": (280, 350),
}

EXPECTED_LOCATIONS = {
    "shuttle-3": "4.Levent",
    "shuttle-6": "Kad\u0131k\u00f6y",
    "shuttle-122": "Kurtk\u00f6y",
    "shuttle-9": "Viaport",
    "shuttle-125": "\u0130\u00e7meler",
    "shuttle-127": "\u00c7ekmek\u00f6y",
}

parser = argparse.ArgumentParser()
parser.add_argument("--apply", action="store_true")
args = parser.parse_args()

firebase_admin.initialize_app(
    credentials.ApplicationDefault(),
    {"projectId": PROJECT_ID},
)

db = firestore.client()
batch = db.batch()
original_departures = {}

for route_id, (card, ticket) in FARES.items():
    ref = db.collection("routes").document(route_id)
    snapshot = ref.get()

    if not snapshot.exists:
        raise RuntimeError(f"Missing route: {route_id}")

    data = snapshot.to_dict()

    if data.get("type") != "Shuttle":
        raise RuntimeError(f"Invalid route type: {route_id}")

    if EXPECTED_LOCATIONS[route_id] not in data["destination"]:
        raise RuntimeError(f"Unexpected destination: {route_id}")

    original_departures[route_id] = data["departures"]

    print(
        f"{route_id}: {data['name']} | "
        f"SUCard: {card} TL | Ticket: {ticket} TL"
    )

    batch.update(ref, {
        "studentFare": card,
        "fullFare": ticket,
        "fareSource": "MySU official shuttle fare announcement",
        "fareEffectiveFrom": "2026-09-01",
        "fareValidUntilExclusive": "2027-03-01",
        "fareUpdatedAt": firestore.SERVER_TIMESTAMP,
    })

if not args.apply:
    print("\nDRY RUN: No data was written.")
else:
    confirmation = input("Type project ID to confirm: ")

    if confirmation != PROJECT_ID:
        raise SystemExit("Update cancelled.")

    batch.commit()

    for route_id, (card, ticket) in FARES.items():
        data = db.collection("routes").document(route_id).get().to_dict()

        assert data["studentFare"] == card
        assert data["fullFare"] == ticket
        assert data["departures"] == original_departures[route_id]

        print(f"PASS: {route_id}")

    print("\nAll 6 fares verified.")
    print("Original departure schedules preserved.")
