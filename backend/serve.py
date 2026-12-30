"""Run the API and its single forecast writer together, for a one-container host.

Hosts such as Railway attach a volume to one service only. If either process
stops, stop the other and exit so that the host restarts both.
"""

import os
import signal
import subprocess
import sys
import time


def main():
    port = os.environ.get("PORT", "8090")
    children = [
        subprocess.Popen([sys.executable, "-m", "backend.pilot", "--watch"]),
        subprocess.Popen(
            [sys.executable, "-m", "uvicorn", "backend.main:app", "--host", "0.0.0.0", "--port", port]
        ),
    ]
    stopping = []
    for name in (signal.SIGTERM, signal.SIGINT):
        signal.signal(name, lambda *_: stopping.append(True))
    while not stopping and all(child.poll() is None for child in children):
        time.sleep(0.5)
    for child in children:
        if child.poll() is None:
            child.terminate()
    for child in children:
        try:
            child.wait(timeout=8)
        except subprocess.TimeoutExpired:
            child.kill()
    raise SystemExit(0 if stopping else 1)


if __name__ == "__main__":
    main()
