import unittest

from app.app import create_app


class FakeInsertResult:
    inserted_id = "fake-id"


class FakeCollection:
    def __init__(self):
        self.documents = []

    def insert_one(self, document):
        self.documents.append(dict(document))
        return FakeInsertResult()

    def find(self, query, projection):
        return [dict(document) for document in self.documents]


class FakeDatabase:
    def __init__(self):
        self.data = FakeCollection()

    def __getitem__(self, name):
        if name != "data":
            raise KeyError(name)
        return self.data


class FakeAdmin:
    def command(self, command):
        if command != "ping":
            raise AssertionError(command)
        return {"ok": 1}


class FakeMongoClient:
    def __init__(self):
        self.database = FakeDatabase()
        self.admin = FakeAdmin()

    def __getitem__(self, name):
        if name != "flask_db":
            raise KeyError(name)
        return self.database


class FlaskApiTests(unittest.TestCase):
    def setUp(self):
        self.mongo = FakeMongoClient()
        self.app = create_app({"TESTING": True, "MONGO_CLIENT": self.mongo})
        self.client = self.app.test_client()

    def test_home_endpoint(self):
        response = self.client.get("/")
        self.assertEqual(response.status_code, 200)
        self.assertIn(b"Welcome to the Flask app! The current time is:", response.data)

    def test_post_and_get_data(self):
        response = self.client.post("/data", json={"sampleKey": "sampleValue"})
        self.assertEqual(response.status_code, 201)
        self.assertEqual(response.get_json(), {"status": "Data inserted"})

        response = self.client.get("/data")
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.get_json(), [{"sampleKey": "sampleValue"}])

    def test_post_requires_json(self):
        response = self.client.post("/data", data="not-json", content_type="text/plain")
        self.assertEqual(response.status_code, 415)

    def test_post_requires_non_empty_object(self):
        response = self.client.post("/data", json=[])
        self.assertEqual(response.status_code, 400)

        response = self.client.post("/data", json={})
        self.assertEqual(response.status_code, 400)

    def test_health_and_readiness(self):
        self.assertEqual(self.client.get("/healthz").status_code, 200)
        self.assertEqual(self.client.get("/readyz").status_code, 200)

    def test_cpu_test_route_is_disabled_by_default(self):
        self.assertEqual(self.client.get("/__test/cpu").status_code, 404)

    def test_cpu_test_route_when_explicitly_enabled(self):
        enabled_app = create_app({
            "TESTING": True,
            "MONGO_CLIENT": FakeMongoClient(),
            "ENABLE_TEST_ENDPOINTS": True,
        })
        response = enabled_app.test_client().get("/__test/cpu?seconds=0.1")
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.get_json()["status"], "completed")


if __name__ == "__main__":
    unittest.main(verbosity=2)
