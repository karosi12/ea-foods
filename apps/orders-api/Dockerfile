# syntax=docker/dockerfile:1

# ---- build: install dependencies into a virtualenv -----------------------------------
FROM python:3.12-slim AS build

ENV PIP_NO_CACHE_DIR=1 \
    PIP_DISABLE_PIP_VERSION_CHECK=1

RUN python -m venv /venv
COPY requirements.txt /tmp/requirements.txt
RUN /venv/bin/pip install -r /tmp/requirements.txt

# CA bundle used to verify the RDS server certificate (DB_SSL=true).
ADD --chmod=644 https://truststore.pki.rds.amazonaws.com/global/global-bundle.pem /certs/rds-global-bundle.pem

# ---- runtime: only the virtualenv and the app code ------------------------------------
FROM python:3.12-slim AS runtime

# Pick up Debian security fixes released since the base image was built.
RUN apt-get update \
 && apt-get upgrade -y --no-install-recommends \
 && rm -rf /var/lib/apt/lists/*

RUN groupadd --system --gid 10001 app \
 && useradd --system --uid 10001 --gid app --no-create-home --shell /usr/sbin/nologin app

ENV PATH=/venv/bin:$PATH \
    PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PORT=8000 \
    DB_SSL_CA=/certs/rds-global-bundle.pem

WORKDIR /app
COPY --from=build /venv /venv
COPY --from=build /certs /certs
COPY gunicorn.conf.py ./
COPY orders_api ./orders_api

USER 10001:10001
EXPOSE 8000

CMD ["gunicorn", "--config", "gunicorn.conf.py", "orders_api.wsgi:app"]
