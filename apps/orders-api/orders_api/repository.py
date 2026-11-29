from typing import Any, Protocol

import pymysql
import pymysql.cursors

from .config import Config


class OrderRepository(Protocol):
    def list_orders(self, limit: int) -> list[dict[str, Any]]: ...


def connect(config: Config) -> pymysql.connections.Connection:
    ssl: dict[str, Any] | None = None
    if config.db_ssl:
        # Verify the server certificate against the RDS CA bundle baked into the image.
        ssl = {"ca": config.db_ssl_ca} if config.db_ssl_ca else {}
    return pymysql.connect(
        host=config.db_host,
        port=config.db_port,
        user=config.db_user,
        password=config.db_password,
        database=config.db_name,
        ssl=ssl,
        connect_timeout=5,
        read_timeout=10,
        write_timeout=10,
        cursorclass=pymysql.cursors.DictCursor,
        autocommit=True,
    )


class MySQLOrderRepository:
    """Opens a connection per call. Fine at this size; a pool would come with more traffic."""

    def __init__(self, config: Config) -> None:
        self._config = config

    def list_orders(self, limit: int) -> list[dict[str, Any]]:
        conn = connect(self._config)
        try:
            with conn.cursor() as cur:
                cur.execute(
                    "SELECT id, customer, item, quantity, status, created_at "
                    "FROM orders ORDER BY id DESC LIMIT %s",
                    (limit,),
                )
                return list(cur.fetchall())
        finally:
            conn.close()
