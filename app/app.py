"""Flask API backed by MongoDB for the FarAlpha Kubernetes assignment."""
from __future__ import annotations

import hashlib
import os
import socket
import time
from datetime import datetime, timezone
from urllib.parse import quote

from flask import Flask, abort, jsonify, request
from pymongo import MongoClient
from pymongo.errors import PyMongoError


def _as_bool(value: str | None) -> bool:
    return str(value or "").strip().lower() in {"1", "true", "yes", "on"}


def build_mongodb_uri() -> str:
    """Build a URI from environment variables, or use the local Part 1 default."""
    explicit_uri = os.getenv("MONGODB_URI")
    if explicit_uri:
        return explicit_uri

    host = os.getenv("MONGODB_HOST", "localhost")
    port = os.getenv("MONGODB_PORT", "27017")
    database = os.getenv("MONGODB_DATABASE", "flask_db")
    username = os.getenv("MONGO_APP_USERNAME")
    password = os.getenv("MONGO_APP_PASSWORD")

    if username and password:
        auth_source = os.getenv("MONGO_AUTH_SOURCE", database)
        return (
            f"mongodb://{quote(username, safe='')}:{quote(password, safe='')}@"
            f"{host}:{port}/{quote(database, safe='')}?authSource={quote(auth_source, safe='')}"
        )
    return f"mongodb://{host}:{port}/{database}"


def create_app(test_config: dict | None = None) -> Flask:
    app = Flask(__name__)
    app.config.from_mapping(
        MONGODB_DATABASE=os.getenv("MONGODB_DATABASE", "flask_db"),
        MONGO_SERVER_SELECTION_TIMEOUT_MS=int(os.getenv("MONGO_SERVER_SELECTION_TIMEOUT_MS", "4000")),
        ENABLE_TEST_ENDPOINTS=_as_bool(os.getenv("ENABLE_TEST_ENDPOINTS", "false")),
    )
    if test_config:
        app.config.update(test_config)

    mongo_client = app.config.get("MONGO_CLIENT")
    if mongo_client is None:
        mongo_client = MongoClient(
            build_mongodb_uri(),
            serverSelectionTimeoutMS=app.config["MONGO_SERVER_SELECTION_TIMEOUT_MS"],
            connectTimeoutMS=app.config["MONGO_SERVER_SELECTION_TIMEOUT_MS"],
            appname="faralpha-flask-mongodb-assignment",
        )
    app.extensions["mongo_client"] = mongo_client
    app.extensions["mongo_collection"] = mongo_client[app.config["MONGODB_DATABASE"]]["data"]

    @app.get("/")
    def index():
        current_time = datetime.now(timezone.utc).isoformat()
        return f"Welcome to the Flask app! The current time is: {current_time}", 200

    @app.get("/healthz")
    def healthz():
        # Liveness should not depend on MongoDB availability.
        return jsonify({"status": "ok"}), 200

    @app.get("/readyz")
    def readyz():
        try:
            mongo_client.admin.command("ping")
            return jsonify({"status": "ready", "database": app.config["MONGODB_DATABASE"]}), 200
        except PyMongoError:
            return jsonify({"status": "not_ready", "reason": "database_unavailable"}), 503

    @app.route("/data", methods=["GET", "POST"])
    def data():
        collection = app.extensions["mongo_collection"]
        if request.method == "POST":
            if not request.is_json:
                return jsonify({"error": "Content-Type must be application/json"}), 415
            document = request.get_json(silent=True)
            if not isinstance(document, dict) or not document:
                return jsonify({"error": "Request body must be a non-empty JSON object"}), 400
            try:
                collection.insert_one(document)
                return jsonify({"status": "Data inserted"}), 201
            except PyMongoError:
                app.logger.exception("MongoDB insert failed")
                return jsonify({"error": "Database unavailable"}), 503

        try:
            documents = list(collection.find({}, {"_id": 0}))
            return jsonify(documents), 200
        except PyMongoError:
            app.logger.exception("MongoDB read failed")
            return jsonify({"error": "Database unavailable"}), 503

    @app.get("/__test/cpu")
    def cpu_test():
        """Bounded CPU workload used only for the assignment's HPA demonstration."""
        if not app.config["ENABLE_TEST_ENDPOINTS"]:
            abort(404)
        try:
            seconds = float(request.args.get("seconds", "1"))
        except ValueError:
            return jsonify({"error": "seconds must be a number"}), 400
        if not 0.1 <= seconds <= 4.0:
            return jsonify({"error": "seconds must be between 0.1 and 4"}), 400

        deadline = time.perf_counter() + seconds
        value = b"faralpha-kubernetes-hpa-test"
        iterations = 0
        while time.perf_counter() < deadline:
            value = hashlib.sha256(value).digest()
            iterations += 1
        return jsonify({
            "status": "completed",
            "worker": socket.gethostname(),
            "elapsed_seconds": round(seconds, 2),
            "iterations": iterations,
        }), 200

    return app


app = create_app()


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=int(os.getenv("PORT", "5000")))
