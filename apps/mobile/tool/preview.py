"""Render a fictional, silent iPhone tour and six screenshot drafts locally."""
import argparse
from pathlib import Path
import struct
import subprocess
from tempfile import TemporaryDirectory
from zipfile import ZipFile

APP = Path(__file__).resolve().parents[1]
ROOT = APP / "build/store-drafts"
STILLS = ["srinagar", "dial", "atlas", "plan", "hi", "ur"]
# Source, frames/s (0 for a still), duration and title.
CLIPS = [
    ("srinagar", 0, 2, "Will it rain before I get home?"),
    ("turn-%d", 15, 2.92, "Follow the sky to 6 PM"),
    ("dial", 0, 1.8, "Rain in Srinagar"),
    ("map-%d", 6, 4, "Where could it snow?"),
    ("plan", 0, 2.4, "Find the dry hours"),
    ("hi", 0, 2, "Hindi preview"),
    ("ur", 0, 2, "Urdu preview"),
]


def run(*args):
    subprocess.run(args, check=True, cwd=APP)


def screenshots():
    with ZipFile(ROOT / "Mausam-JK-iPhone-drafts.zip", "w") as bundle:
        for index, name in enumerate(STILLS, 1):
            path = ROOT / f"{name}.png"
            with path.open("rb") as f:
                if struct.unpack(">II", f.read(24)[16:24]) != (1320, 2868):
                    raise ValueError(f"Unexpected size for {path}")
            bundle.write(path, f"{index:02}-{name}.png")
    with ZipFile(ROOT / "Mausam-JK-iPhone-drafts.zip") as bundle:
        if bundle.testzip() is not None:
            raise ValueError("Invalid screenshot archive")


def tour(work):
    ffmpeg = ["ffmpeg", "-nostdin", "-loglevel", "error", "-y"]
    listing = work / "tour.txt"
    clips = []
    for i, (name, fps, seconds, heading) in enumerate(CLIPS):
        source = ["-framerate", str(fps)] if fps else ["-loop", "1", "-framerate", "25"]
        clip = work / f"{i}.mp4"
        frame = (
            "fps=25,scale=660:1434:flags=lanczos,setsar=1,"
            "pad=1080:1920:210:243:color=0x101525,"
            f"drawtext=fontfile=fonts/Fraunces.ttf:fontsize=59:fontcolor=0xfff4df:"
            f"text='{heading}':x=(w-text_w)/2:y=131,"
            "drawtext=fontfile=fonts/Fraunces.ttf:fontsize=38:fontcolor=0xffca91:"
            "text='Mausam JK   /   Fictional demo':x=(w-text_w)/2:y=1754"
        )
        run(*ffmpeg, "-threads", "2", *source, "-i", ROOT / f"{name}.png",
            "-t", str(seconds), "-vf", frame, "-an", "-c:v", "libx264", "-threads", "2",
            "-pix_fmt", "yuv420p", "-crf", "18", "-preset", "veryfast", clip)
        clips.append(f"file '{clip.name}'\n")
    listing.write_text("".join(clips))
    run(*ffmpeg, "-f", "concat", "-i", listing, "-c", "copy",
        "-movflags", "+faststart", ROOT / "mausam-tour.mp4")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--reuse", action="store_true", help="Use previously rendered frames")
    if not parser.parse_args().reuse:
        run("flutter", "test", "--no-pub", "--dart-define=STORE_DRAFTS=true", "test/capture.dart")
    screenshots()
    with TemporaryDirectory() as directory:
        tour(Path(directory))
    print(ROOT)
