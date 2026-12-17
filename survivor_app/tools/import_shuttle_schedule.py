"""Validate and import official shuttle schedules into Firestore."""

import argparse
import json
import re
from pathlib import Path

SEED_PATH = Path(__file__).with_name("shuttle_live_seed.json")
DAYS = ("weekday", "saturday", "sunday")
DIRECTIONS = ("out", "back")
TIME_PATTERN = re.compile(r"(?:[01]\d|2[0-3]):[0-5]\d")


def load_routes(path):
    with path.open(encoding="utf-8-sig") as file:
        routes = json.load(file)

    if not isinstance(routes, dict) or not routes:
        raise ValueError("Expected a non-empty route dictionary")

    for route_id, route in routes.items():
        if not re.fullmatch(r"shuttle-\d+", route_id):
            raise ValueError(f"Invalid route ID: {route_id}")

        if not isinstance(route, dict):
            raise ValueError(f"Invalid document: {route_id}")

        for field in ("name", "origin", "destination"):
            if not isinstance(route.get(field), str) or not route[field].strip():
                raise ValueError(f"{route_id}: invalid {field}")

        if route.get("type") != "Shuttle":
            raise ValueError(f"{route_id}: invalid transport type")

        departures = route.get("departures")

        if not isinstance(departures, dict):
            raise ValueError(f"{route_id}: missing departures")

        if set(departures) != set(DAYS):
            raise ValueError(f"{route_id}: invalid day keys")

        for day in DAYS:
            schedule = departures[day]

            if not isinstance(schedule, dict) or set(schedule) != set(DIRECTIONS):
                raise ValueError(f"{route_id}: invalid {day} schedule")

            for direction in DIRECTIONS:
                times = schedule[direction]

                if not isinstance(times, list):
                    raise ValueError(f"{route_id}: invalid time list")

                for time in times:
                    if not isinstance(time, str) or not TIME_PATTERN.fullmatch(time):
                        raise ValueError(f"{route_id}: invalid time {time}")

                if times != sorted(set(times)):
                    raise ValueError(f"{route_id}: unsorted or duplicate times")

        if count_departures(route) == 0:
            raise ValueError(f"{route_id}: no departures")

    return routes


def count_departures(route):
    return sum(
        len(route["departures"][day][direction])
        for day in DAYS
        for direction in DIRECTIONS
    )


def print_summary(routes):
    print("\nValidated shuttle documents:\n")

    for route_id, route in routes.items():
        print(
            f"{route_id}: {route['name']} - "
            f"{count_departures(route)} departures"
        )

    print(f"\nTotal documents: {len(routes)}")
    print(f"Total departures: {sum(map(count_departures, routes.values()))}")


def import_routes(routes, project_id):
    import firebase_admin
    from firebase_admin import credentials, firestore

    firebase_admin.initialize_app(
        credentials.ApplicationDefault(),
        {"projectId": project_id},
    )

    db = firestore.client()
    batch = db.batch()

    for route_id, route in routes.items():
        reference = db.collection("routes").document(route_id)

        batch.create(
            reference,
            {
                **route,
                "updatedAt": firestore.SERVER_TIMESTAMP,
                "updatedBy": "shuttle-importer",
            },
        )

    batch.commit()
    print(f"Successfully created {len(routes)} Firestore documents.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--file", type=Path, default=SEED_PATH)
    parser.add_argument("--project")
    parser.add_argument("--apply", action="store_true")
    args = parser.parse_args()

    routes = load_routes(args.file)
    print_summary(routes)

    if not args.apply:
        print("\nDRY RUN: No Firebase data was written.")
        return

    if not args.project:
        parser.error("--project is required with --apply")

    print(f"\nTarget Firebase project: {args.project}")
    confirmation = input("Type the project ID to confirm: ").strip()

    if confirmation != args.project:
        print("Import cancelled.")
        return

    import_routes(routes, args.project)


if __name__ == "__main__":
    main()
