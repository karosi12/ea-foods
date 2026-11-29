import logging

import pymysql
from flask import Blueprint, current_app, jsonify, request

log = logging.getLogger(__name__)
bp = Blueprint("orders", __name__)

MAX_LIMIT = 100


@bp.get("/health")
def health():
    # Liveness only: it doesn't touch the database, so a database outage returns 503s from
    # /orders without the load balancer also replacing every healthy task.
    return jsonify(status="ok")


@bp.get("/orders")
def list_orders():
    try:
        limit = int(request.args.get("limit", MAX_LIMIT))
    except ValueError:
        return jsonify(error="limit must be an integer"), 400
    limit = max(1, min(limit, MAX_LIMIT))

    try:
        orders = current_app.extensions["orders_repository"].list_orders(limit)
    except pymysql.MySQLError:
        log.exception("Failed to read orders")
        return jsonify(error="database unavailable"), 503

    for order in orders:
        created_at = order.get("created_at")
        if created_at is not None and hasattr(created_at, "isoformat"):
            order["created_at"] = created_at.isoformat()

    return jsonify(orders=orders, count=len(orders))


# Error handlers
@bp.app_errorhandler(404)
def not_found(_error):
    return jsonify(error="not found"), 404
