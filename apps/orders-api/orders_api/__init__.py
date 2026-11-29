"""orders-api: GET /health and GET /orders, backed by MySQL."""

import logging

from flask import Flask

from .config import Config
from .repository import MySQLOrderRepository, OrderRepository
from .routes import bp


def create_app(config: Config | None = None, repository: OrderRepository | None = None) -> Flask:
    config = config or Config.from_env()

    logging.basicConfig(
        level=config.log_level,
        format="%(asctime)s %(levelname)s %(name)s %(message)s",
    )

    app = Flask(__name__)
    app.config["ORDERS_CONFIG"] = config
    app.extensions["orders_repository"] = repository or MySQLOrderRepository(config)
    app.register_blueprint(bp)
    return app
