import os
import sys
from unittest import mock

import pytest

sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))
os.environ.setdefault("DATABASE_URL", "postgres://u:p@localhost:5432/ngo_db")

with mock.patch("psycopg2.pool.SimpleConnectionPool"):
    import app as ngo_app


@pytest.fixture
def client():
    ngo_app.app.config["TESTING"] = True
    return ngo_app.app.test_client()


def test_health(client):
    resp = client.get("/health")
    assert resp.status_code == 200
    assert resp.get_json() == {"status": "ok", "service": "ngo-service"}


def test_create_ngo_missing_fields(client):
    resp = client.post("/ngos", json={"name": "ONG Esperança"})
    assert resp.status_code == 400


def test_create_ngo_success(client):
    cur = mock.MagicMock()
    cur.fetchone.return_value = {"id": 1, "name": "ONG", "email": "a@b.c", "cause": "x", "city": "SP"}
    conn = mock.MagicMock()
    conn.cursor.return_value.__enter__.return_value = cur
    with mock.patch.object(ngo_app, "pool") as pool:
        pool.getconn.return_value = conn
        resp = client.post(
            "/ngos", json={"name": "ONG", "email": "a@b.c", "cause": "x", "city": "SP"}
        )
    assert resp.status_code == 201
    assert resp.get_json()["id"] == 1
    conn.commit.assert_called_once()
    pool.putconn.assert_called_once_with(conn)
