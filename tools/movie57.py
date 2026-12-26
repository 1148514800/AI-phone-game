"""Validate the Godot 4.5.1 Movie Maker stream and retain frame integrity evidence.

Reads chunks sequentially beyond the AVI index limit. No frames synthesized.
Requires the 48 kHz 32-bit stereo PCM / 30 fps MJPEG format used in this run.
"""
import argparse
import hashlib
import json
from pathlib import Path
import struct
import subprocess
import tempfile


def convert(path, frames, ffmpeg, output):
    longest = start = unique = 0
    latest = None
    with path.open("rb") as movie, tempfile.TemporaryDirectory() as directory:
        header = movie.read(332)
        if not header.endswith(b"movi") or struct.unpack_from("<HHIIHH", header, 304) != (1, 2, 48000, 384000, 8, 32):
            raise ValueError("Expected Godot 4.5.1 stereo, PCM32, 48000Hz")
        raw = Path(directory)/"track.raw"
        video = Path(directory)/"visual.mp4"
        with raw.open("wb") as sound:
            writer = None
            common = [ffmpeg, "-nostdin", "-v", "error", "-y"]
            if output:
                writer = subprocess.Popen(common+[
                    "-f", "mjpeg", "-framerate", "30", "-threads", "2", "-i", "pipe:0",
                    "-an", "-threads", "2", "-c:v", "libx264", "-preset", "veryfast",
                    "-crf", "21", "-pix_fmt", "yuv420p", video], stdin=subprocess.PIPE)
            try:
                for frame in range(frames):
                    kind, length = struct.unpack("<4sI", movie.read(8))
                    if kind != b"00db" or not 2000 < length < 300000:
                        raise ValueError(f"Bad frame {frame}")
                    picture = movie.read(length)
                    digest = hashlib.sha256(picture).digest()
                    if latest != digest:
                        start = frame
                        latest = digest
                        unique += 1
                    longest = max(longest, 1+frame-start)
                    movie.seek(length % 2, 1)
                    if struct.unpack("<4sI", movie.read(8)) != (b"01wb", 12800):
                        raise ValueError(f"Bad audio block {frame}")
                    samples = movie.read(12800)
                    if len(samples) != 12800:
                        raise ValueError("Truncated audio")
                    if writer:
                        writer.stdin.write(picture)
                        sound.write(samples)
            finally:
                if writer:
                    writer.stdin.close()
                    if writer.wait():
                        raise ValueError("Video encode failed")
        print(json.dumps(dict(source=path.parent.name, frames=frames, seconds=frames/30,
                              bytes_read=movie.tell(), distinct_runs=unique,
                              longest_static_frames=longest)))
        if output:
            subprocess.run(common+["-i", video, "-f", "s32le", "-ar", "48000", "-ac", "2",
                                   "-i", raw, "-c:v", "copy", "-c:a", "aac", "-b:a", "128k",
                                   "-movflags", "+faststart", output], check=True)
            subprocess.run([ffmpeg, "-nostdin", "-v", "error", "-xerror", "-i", output,
                            "-f", "null", "-"], check=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("source", type=Path)
    parser.add_argument("frames", type=int)
    parser.add_argument("--ffmpeg", default="ffmpeg")
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()
    convert(args.source, args.frames, args.ffmpeg, args.output)
