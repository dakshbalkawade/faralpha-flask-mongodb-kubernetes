"""Concurrent, bounded HTTP load generator for the assignment HPA demonstration."""
from __future__ import annotations

import argparse
import json
import threading
import time
import urllib.error
import urllib.request
from concurrent.futures import ThreadPoolExecutor


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--url", default="http://127.0.0.1:5000", help="Flask base URL")
    parser.add_argument("--duration", type=int, default=180, help="Total test duration in seconds")
    parser.add_argument("--workers", type=int, default=12, help="Concurrent request workers")
    parser.add_argument("--request-seconds", type=float, default=2.0, help="CPU work requested per HTTP call (0.1-4)")
    args = parser.parse_args()
    if not 10 <= args.duration <= 600:
        parser.error("--duration must be between 10 and 600 seconds")
    if not 1 <= args.workers <= 32:
        parser.error("--workers must be between 1 and 32")
    if not 0.1 <= args.request_seconds <= 4.0:
        parser.error("--request-seconds must be between 0.1 and 4")

    endpoint = f"{args.url.rstrip('/')}/__test/cpu?seconds={args.request_seconds}"
    deadline = time.monotonic() + args.duration
    counts = {"success": 0, "http_error": 0, "network_error": 0}
    lock = threading.Lock()

    def worker() -> None:
        while time.monotonic() < deadline:
            request = urllib.request.Request(endpoint, headers={"User-Agent": "FarAlpha-HPA-Test/1.0"})
            try:
                with urllib.request.urlopen(request, timeout=15) as response:
                    response.read()
                    with lock:
                        if response.status == 200:
                            counts["success"] += 1
                        else:
                            counts["http_error"] += 1
            except urllib.error.HTTPError:
                with lock:
                    counts["http_error"] += 1
            except Exception:
                with lock:
                    counts["network_error"] += 1

    started = time.monotonic()
    print(f"Sending bounded CPU test traffic to {endpoint}")
    print(f"Duration={args.duration}s; workers={args.workers}; work/request={args.request_seconds}s")
    with ThreadPoolExecutor(max_workers=args.workers) as pool:
        futures = [pool.submit(worker) for _ in range(args.workers)]
        for future in futures:
            future.result()
    elapsed = time.monotonic() - started
    result = {
        "elapsed_seconds": round(elapsed, 2),
        "workers": args.workers,
        "success_requests": counts["success"],
        "http_errors": counts["http_error"],
        "network_errors": counts["network_error"],
    }
    print(json.dumps(result, indent=2))
    return 0 if counts["success"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
