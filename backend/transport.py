"""Writer-only retries. Never hammer an origin while Retry-After is active."""

import time
from email.utils import parsedate_to_datetime

import httpx

blocked = {}


def get(client, url, params=None):
    origin = httpx.URL(url).host
    for attempt in range(3):
        if blocked.get(origin, 0) > time.time():
            raise OSError("Provider cooling down")
        delay = 0.25 * 2**attempt
        try:
            response = client.get(url, params=params)
            if response.status_code not in (429, 500, 502, 503, 504):
                response.raise_for_status()
                return response
            header = response.headers.get("Retry-After")
            if header:
                try:
                    seconds = (
                        int(header)
                        if header.isdigit()
                        else parsedate_to_datetime(header).timestamp() - time.time()
                    )
                    delay = max(delay, seconds)
                except (TypeError, ValueError, OverflowError):
                    delay = 60
            if delay > 4 or attempt == 2:
                if header or response.status_code == 429:
                    blocked[origin] = time.time() + max(delay, 60)
                response.raise_for_status()
        except httpx.TransportError:
            if attempt == 2:
                raise
        time.sleep(delay)
