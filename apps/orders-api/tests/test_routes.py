from datetime import datetime

import pymysql
import pytest

from orders_api import create_app

from .conftest import TEST_CONFIG, FakeRepository


def test_health(client):
    resp = client.get("/health")
    assert resp.status_code == 200
    assert resp.get_json() == {"status": "ok"}


def test_orders_returns_rows():
    repo = FakeRepository(
        orders=[
            {
                "id": 1,
                "customer": "A",
                "item": "Rice",
                "quantity": 2,
                "status": "pending",
                "created_at": datetime(2026, 1, 2, 3, 4, 5),
            }
        ]
    )
    client = create_app(TEST_CONFIG, repo).test_client()

    resp = client.get("/orders")

    assert resp.status_code == 200
    body = resp.get_json()
    assert body["count"] == 1
    assert body["orders"][0]["created_at"] == "2026-01-02T03:04:05"


@pytest.mark.parametrize(("query", "expected"), [("", 100), ("?limit=5", 5), ("?limit=999", 100)])
def test_orders_limit_is_clamped(query, expected):
    repo = FakeRepository()
    client = create_app(TEST_CONFIG, repo).test_client()

    assert client.get(f"/orders{query}").status_code == 200
    assert repo.last_limit == expected


def test_orders_rejects_bad_limit(client):
    assert client.get("/orders?limit=abc").status_code == 400


def test_orders_database_error_returns_503():
    repo = FakeRepository(error=pymysql.OperationalError(2003, "can't connect"))
    client = create_app(TEST_CONFIG, repo).test_client()

    resp = client.get("/orders")

    assert resp.status_code == 503
    assert resp.get_json() == {"error": "database unavailable"}


def test_unknown_path_returns_json_404(client):
    resp = client.get("/nope")
    assert resp.status_code == 404
    assert resp.get_json() == {"error": "not found"}
