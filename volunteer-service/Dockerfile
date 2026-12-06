# syntax=docker/dockerfile:1
FROM python:3.11-slim AS builder

ENV PIP_NO_CACHE_DIR=1 PIP_DISABLE_PIP_VERSION_CHECK=1
RUN python -m venv /opt/venv
ENV PATH="/opt/venv/bin:$PATH"

COPY requirements.txt .
RUN pip install -r requirements.txt && pip uninstall -y setuptools wheel

FROM python:3.11-slim AS runner

ENV PATH="/opt/venv/bin:$PATH" \
    PYTHONUNBUFFERED=1 \
    PYTHONDONTWRITEBYTECODE=1

# OpenTelemetry: endpoint (OTEL_EXPORTER_OTLP_ENDPOINT) e atributos vêm do Kubernetes. Os logs saem
# por stdout em JSON (coletados pelo Alloy), por isso o exporter de logs do SDK fica desligado.
ENV OTEL_SERVICE_NAME=volunteer-service \
    OTEL_EXPORTER_OTLP_PROTOCOL=http/protobuf \
    OTEL_TRACES_EXPORTER=otlp \
    OTEL_METRICS_EXPORTER=otlp \
    OTEL_LOGS_EXPORTER=none \
    OTEL_PYTHON_LOG_CORRELATION=true \
    OTEL_PYTHON_FLASK_EXCLUDED_URLS=health \
    OTEL_SEMCONV_STABILITY_OPT_IN=http

# Corrige CVEs do SO que a imagem base ainda não incorporou e remove ferramentas de build
# (setuptools/wheel) que não são necessárias em runtime, reduzindo a superfície de ataque.
RUN apt-get update \
    && apt-get upgrade -y --no-install-recommends \
    && rm -rf /var/lib/apt/lists/* \
    && pip uninstall -y setuptools wheel

RUN groupadd --system --gid 10001 app && useradd --system --uid 10001 --gid app --no-create-home --shell /usr/sbin/nologin app

WORKDIR /app
COPY --from=builder /opt/venv /opt/venv
COPY --chown=app:app app.py .

USER 10001:10001
EXPOSE 8083

CMD ["opentelemetry-instrument", "gunicorn", "--bind", "0.0.0.0:8083", "--workers", "2", "--access-logfile", "-", "app:app"]
