#!/usr/bin/env python3
"""Application Health Checker.

Checks one or more HTTP/HTTPS endpoints, classifies each as UP or DOWN
based on HTTP status code (2xx/3xx considered UP by default), records
latency, and writes a clear summary report.
"""

from __future__ import annotations

import argparse
import sys
import time
import urllib.error
import urllib.request
from datetime import datetime, timezone


def check_url(url: str, timeout: float = 5.0) -> tuple[str, int | None, float, str]:
    start = time.monotonic()
    req = urllib.request.Request(
        url,
        method="GET",
        headers={"User-Agent": "AccuKnox-HealthChecker/1.0"},
    )
    try:
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            latency_ms = (time.monotonic() - start) * 1000.0
            code = resp.getcode()
            status = "UP" if 200 <= code < 400 else "DOWN"
            return status, code, latency_ms, resp.reason or "OK"
    except urllib.error.HTTPError as exc:
        latency_ms = (time.monotonic() - start) * 1000.0
        return "DOWN", exc.code, latency_ms, str(exc.reason)
    except urllib.error.URLError as exc:
        latency_ms = (time.monotonic() - start) * 1000.0
        return "DOWN", None, latency_ms, str(exc.reason)
    except Exception as exc:  # noqa: BLE001
        latency_ms = (time.monotonic() - start) * 1000.0
        return "DOWN", None, latency_ms, str(exc)


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Check HTTP/HTTPS application health and uptime."
    )
    parser.add_argument(
        "urls",
        nargs="+",
        help="One or more URLs to check (e.g. https://wisecow.local http://127.0.0.1:4499)",
    )
    parser.add_argument(
        "-t", "--timeout", type=float, default=5.0, help="Request timeout in seconds (default: 5)"
    )
    args = parser.parse_args()

    ts = datetime.now(timezone.utc).strftime("%Y-%m-%d %H:%M:%S UTC")
    print(f"Application Health Check Report — {ts}")
    print("-" * 72)

    down_count = 0
    for url in args.urls:
        status, code, latency_ms, detail = check_url(url, timeout=args.timeout)
        code_str = str(code) if code is not None else "N/A"
        print(f"[{status:4s}] {url} | HTTP {code_str} | {latency_ms:.1f} ms | {detail}")
        if status == "DOWN":
            down_count += 1

    print("-" * 72)
    print(f"Total: {len(args.urls)} | UP: {len(args.urls) - down_count} | DOWN: {down_count}")
    return 1 if down_count > 0 else 0


if __name__ == "__main__":
    sys.exit(main())
