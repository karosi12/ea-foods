import pytest

from orders_api import create_app
from orders_api.config import Config

TEST_CONFIG = Config(
    db_host="unused",
    db_port=3306,
    db_name="unused",
    db_user="unused",
    db_password="",
    db_ssl=False,
    db_ssl_ca=None,
)


class FakeRepository:
    def __init__(self, orders=None, error=None):
        self.orders = orders or []
        self.error = error
        self.last_limit = None

    def list_orders(self, limit):
        self.last_limit = limit
        if self.error:
            raise self.error
        return [dict(o) for o in self.orders[:limit]]


@pytest.fixture
def repository():
    return FakeRepository()


@pytest.fixture
def client(repository):
    app = create_app(TEST_CONFIG, repository)
    return app.test_client()
