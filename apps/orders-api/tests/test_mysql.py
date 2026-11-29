"""Runs against a real MySQL when DB_NAME is set (CI starts one; see python.yml)."""

import os

import pytest

from orders_api import create_app
from orders_api.config import Config
from orders_api.migrate import SAMPLE_ORDERS, migrate

pytestmark = pytest.mark.skipif(not os.environ.get("DB_NAME"), reason="no test database")


def test_migrate_and_list_orders():
    config = Config.from_env()
    migrate(config, seed=True)
    migrate(config, seed=True)  # idempotent: no duplicate table or rows

    client = create_app(config).test_client()
    resp = client.get("/orders")

    assert resp.status_code == 200
    assert resp.get_json()["count"] == len(SAMPLE_ORDERS)
