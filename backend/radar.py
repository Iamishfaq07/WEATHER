"""Fixed Web Mercator tile covering the two city markers. No on-demand fetch."""

from functools import lru_cache
from io import BytesIO
import os
import tempfile
import time
import zlib
from pathlib import Path

import httpx
from PIL import Image

from backend.products import Radar
from backend.transport import get


def png(data):
    if not 45 <= len(data) <= 524288 or not data.startswith(b"\x89PNG\r\n\x1a\n"):
        raise ValueError("Invalid radar PNG")
    pos = 8
    found = False
    while pos + 12 <= len(data):
        length = int.from_bytes(data[pos : pos + 4], "big")
        end = pos + length + 12
        block = data[pos + 4 : end - 4]
        if end > len(data) or zlib.crc32(block) != int.from_bytes(
            data[end - 4 : end], "big"
        ):
            raise ValueError("Invalid PNG chunk")
        if pos == 8 and (
            block[:4] != b"IHDR" or length != 13 or block[4:12] != b"\0\0\1\0" * 2
        ):
            raise ValueError("Invalid tile dimensions")
        if block[:4] == b"IDAT":
            found = True
        if block == b"IEND" and found and end == len(data):
            return data
        pos = end
    raise ValueError("Incomplete tile")


@lru_cache(maxsize=30)
def visible(data: bytes) -> bool:
    """Validate decoded pixels as well as PNG framing. Empty does not mean dry."""
    with Image.open(BytesIO(png(data)), formats=["PNG"]) as image:
        if image.size != (256, 256) or getattr(image, "is_animated", False):
            raise ValueError("Unexpected radar format")
        return image.convert("RGBA").getchannel("A").getbbox() is not None


def cache_tiles(client, store: Path, manifest: Radar):
    directory = store / "tiles"
    directory.mkdir(parents=True, exist_ok=True)
    keep = set()
    displayable = []
    cached = 0
    for frame in reversed(manifest.frames):
        target = directory / f"{frame.time}.png"
        keep.add(target)
        if target.exists():
            try:
                if visible(target.read_bytes()):
                    displayable.append(frame.time)
                cached += 1
                continue
            except (ValueError, OSError, SyntaxError):
                target.unlink(missing_ok=True)
        failure = target.with_suffix(".failed")
        if failure.exists() and time.time() - failure.stat().st_mtime < 300:
            continue
        url = manifest.tile_template.format(
            host=manifest.host, path=frame.path, z=7, x=90, y=51
        )
        try:
            res = get(client, url)
            res.raise_for_status()
            data = res.content
            show = visible(data)
        except (ValueError, httpx.HTTPError, OSError, SyntaxError):
            failure.touch()
            continue
        with tempfile.NamedTemporaryFile("wb", dir=directory, delete=False) as f:
            f.write(data)
        os.replace(f.name, target)
        cached += 1
        if show:
            displayable.append(frame.time)
    for old in directory.glob("*.png"):
        if old not in keep:
            old.unlink(missing_ok=True)
    for old in directory.glob("*.failed"):
        if old.with_suffix(".png") not in keep:
            old.unlink(missing_ok=True)
    manifest.tile_times = sorted(displayable)
    manifest.tiles_available = bool(manifest.tile_times)
    # Fully transparent but valid responses are cached, not a transport failure.
    return cached
