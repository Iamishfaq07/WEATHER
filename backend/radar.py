"""Fixed Web Mercator tile covering the two city markers. No on-demand fetch."""

import os
import tempfile
import zlib
from pathlib import Path

import httpx

from backend.products import Radar


def png(data):
    if not 45 <= len(data) <= 524288 or not data.startswith(b"\x89PNG\r\n\x1a\n"):
        raise ValueError("Invalid radar PNG")
    pos = 8
    found = False
    while pos + 12 <= len(data):
        length = int.from_bytes(data[pos : pos + 4], "big")
        end = pos + length + 12
        block = data[pos + 4 : end - 4]
        if end > len(data) or zlib.crc32(block) != int.from_bytes(data[end - 4 : end], "big"):
            raise ValueError("Invalid PNG chunk")
        if pos == 8 and (block[:4] != b"IHDR" or length != 13 or block[4:12] != b"\0\0\1\0" * 2):
            raise ValueError("Invalid tile dimensions")
        if block[:4] == b"IDAT":
            found = True
        if block == b"IEND" and found and end == len(data):
            return data
        pos = end
    raise ValueError("Incomplete tile")


def cache_tiles(client, store: Path, manifest: Radar):
    directory = store / "tiles"
    directory.mkdir(parents=True, exist_ok=True)
    keep = set()
    for frame in reversed(manifest.frames):
        target = directory / f"{frame.time}.png"
        keep.add(target)
        if target.exists():
            continue
        url = manifest.tile_template.format(host=manifest.host, path=frame.path, z=7, x=90, y=51)
        try:
            res = client.get(url)
            res.raise_for_status()
            data = png(res.content)
        except (ValueError, httpx.HTTPError):
            continue
        with tempfile.NamedTemporaryFile("wb", dir=directory, delete=False) as f:
            f.write(data)
        os.replace(f.name, target)
    for old in directory.glob("*.png"):
        if old not in keep:
            old.unlink(missing_ok=True)
    return sum(f.exists() for f in keep)
