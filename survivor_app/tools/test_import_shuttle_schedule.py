import copy
import json
import tempfile
import unittest
from pathlib import Path

from import_shuttle_schedule import (
    SEED_PATH,
    load_routes,
    count_departures,
)


class ShuttleImporterTests(unittest.TestCase):

    def setUp(self):
        self.routes = load_routes(SEED_PATH)
        self.route_id = next(iter(self.routes))

    def validate(self, data):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "seed.json"
            path.write_text(
                json.dumps(data, ensure_ascii=False),
                encoding="utf-8",
            )
            return load_routes(path)

    def test_valid_seed(self):
        self.assertEqual(self.validate(self.routes), self.routes)

    def test_current_seed_document_count(self):
        self.assertEqual(len(self.routes), 6)

    def test_current_seed_departure_count(self):
        total = sum(map(count_departures, self.routes.values()))
        self.assertEqual(total, 152)

    def test_empty_seed_rejected(self):
        with self.assertRaises(ValueError):
            self.validate({})

    def test_invalid_route_id_rejected(self):
        data = {"invalid-id": self.routes[self.route_id]}
        with self.assertRaises(ValueError):
            self.validate(data)

    def test_missing_name_rejected(self):
        data = copy.deepcopy(self.routes)
        del data[self.route_id]["name"]
        with self.assertRaises(ValueError):
            self.validate(data)

    def test_invalid_transport_type_rejected(self):
        data = copy.deepcopy(self.routes)
        data[self.route_id]["type"] = "Bus"
        with self.assertRaises(ValueError):
            self.validate(data)

    def test_invalid_time_rejected(self):
        data = copy.deepcopy(self.routes)
        data[self.route_id]["departures"]["weekday"]["out"] = [
            "25:99"
        ]
        with self.assertRaises(ValueError):
            self.validate(data)

    def test_duplicate_times_rejected(self):
        data = copy.deepcopy(self.routes)
        data[self.route_id]["departures"]["weekday"]["out"] = [
            "08:00", "08:00"
        ]
        with self.assertRaises(ValueError):
            self.validate(data)

    def test_missing_day_rejected(self):
        data = copy.deepcopy(self.routes)
        del data[self.route_id]["departures"]["sunday"]
        with self.assertRaises(ValueError):
            self.validate(data)


if __name__ == "__main__":
    unittest.main()
