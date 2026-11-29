"""Create the orders table if it is missing, and optionally add sample rows.

Runs when the container starts (see gunicorn.conf.py). The DDL is idempotent, so several
tasks starting together is safe. Run by hand with: python -m orders_api.migrate
"""

import logging
import os

import pymysql

from .config import Config, _bool
from .repository import connect

log = logging.getLogger(__name__)

SCHEMA = """
CREATE TABLE IF NOT EXISTS orders (
    id          BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    customer    VARCHAR(120)    NOT NULL,
    item        VARCHAR(120)    NOT NULL,
    quantity    INT UNSIGNED    NOT NULL,
    status      VARCHAR(20)     NOT NULL DEFAULT 'pending',
    created_at  TIMESTAMP       NOT NULL DEFAULT CURRENT_TIMESTAMP
)
"""

SAMPLE_ORDERS = [
    ("Amina Wanjiru", "Maize flour 2kg", 3, "delivered"),
    ("Joseph Otieno", "Cooking oil 1L", 2, "shipped"),
    ("Grace Mwangi", "Rice 5kg", 1, "pending"),
]


def migrate(config: Config, seed: bool = False) -> None:
    conn = connect(config)
    try:
        with conn.cursor() as cur:
            cur.execute(SCHEMA)
            if seed:
                cur.execute("SELECT COUNT(*) AS n FROM orders")
                if cur.fetchone()["n"] == 0:
                    cur.executemany(
                        "INSERT INTO orders (customer, item, quantity, status) "
                        "VALUES (%s, %s, %s, %s)",
                        SAMPLE_ORDERS,
                    )
                    log.info("Inserted %d sample orders", len(SAMPLE_ORDERS))
    finally:
        conn.close()


def main() -> None:
    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(message)s")
    config = Config.from_env()
    try:
        migrate(config, seed=_bool(os.environ.get("SEED_SAMPLE_DATA")))
        log.info("Schema is up to date")
    except pymysql.MySQLError:
        # Don't stop the service from starting: /health keeps working and /orders returns
        # 503 until the database is reachable.
        log.exception("Migration failed; continuing without it")


if __name__ == "__main__":
    main()
