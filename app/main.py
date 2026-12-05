"""demo-api: a tiny HTTP service instrumented for Prometheus.

Endpoints
  GET /          -> hello + version
  GET /work      -> simulated work with random latency
  GET /healthz   -> liveness/readiness probe
  GET /metrics   -> Prometheus metrics

Env vars
  APP_VERSION        version string returned by /
  ERROR_RATE         0.0-1.0, fraction of /work calls that return 500 (for testing alerts)
  MAX_LATENCY_MS     upper bound of the simulated latency on /work
"""

import os
import random
import time

from flask import Flask, Response, g, jsonify, request
from prometheus_client import CONTENT_TYPE_LATEST, Counter, Histogram, generate_latest

APP_VERSION = os.getenv("APP_VERSION", "dev")
ERROR_RATE = float(os.getenv("ERROR_RATE", "0"))
MAX_LATENCY_MS = int(os.getenv("MAX_LATENCY_MS", "300"))

app = Flask(__name__)

REQUESTS = Counter(
    "http_requests_total",
    "Total HTTP requests",
    ["method", "path", "status"],
)
LATENCY = Histogram(
    "http_request_duration_seconds",
    "HTTP request latency in seconds",
    ["method", "path"],
    buckets=(0.01, 0.025, 0.05, 0.1, 0.25, 0.5, 1, 2.5, 5),
)

# Only label known routes, so random URLs can't blow up metric cardinality.
KNOWN_PATHS = {"/", "/work", "/healthz"}


@app.before_request
def _start_timer():
    g.start = time.perf_counter()


@app.after_request
def _record_metrics(response):
    if request.path in KNOWN_PATHS:
        REQUESTS.labels(request.method, request.path, str(response.status_code)).inc()
        LATENCY.labels(request.method, request.path).observe(time.perf_counter() - g.start)
    return response


@app.get("/")
def index():
    return jsonify(service="demo-api", version=APP_VERSION)


@app.get("/work")
def work():
    time.sleep(random.uniform(0, MAX_LATENCY_MS) / 1000)
    if random.random() < ERROR_RATE:
        return jsonify(error="simulated failure"), 500
    return jsonify(result="ok")


@app.get("/healthz")
def healthz():
    return jsonify(status="ok")


@app.get("/metrics")
def metrics():
    return Response(generate_latest(), mimetype=CONTENT_TYPE_LATEST)


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=8080)
