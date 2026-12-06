import os
import sys
from unittest import mock

import pytest

sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))
os.environ.setdefault("AWS_DYNAMODB_TABLE", "SolidaryTechVolunteers")
os.environ.setdefault("AWS_REGION", "us-east-1")

with mock.patch("boto3.resource"):
    import app as volunteer_app


@pytest.fixture
def client():
    volunteer_app.app.config["TESTING"] = True
    return volunteer_app.app.test_client()


def test_health(client):
    resp = client.get("/health")
    assert resp.status_code == 200
    assert resp.get_json() == {"status": "ok", "service": "volunteer-service"}


def test_register_missing_fields(client):
    resp = client.post("/volunteers", json={"name": "Ana"})
    assert resp.status_code == 400


def test_register_success(client):
    with mock.patch.object(volunteer_app, "table") as table:
        resp = client.post(
            "/volunteers", json={"name": "Ana", "email": "ana@x.com", "ngo_id": 3}
        )
    assert resp.status_code == 201
    body = resp.get_json()
    assert body["ngo_id"] == 3 and body["volunteer_id"]
    table.put_item.assert_called_once()


def test_register_dynamodb_failure(client):
    with mock.patch.object(volunteer_app, "table") as table:
        table.put_item.side_effect = RuntimeError("boom")
        resp = client.post(
            "/volunteers", json={"name": "Ana", "email": "ana@x.com", "ngo_id": 3}
        )
    assert resp.status_code == 500
