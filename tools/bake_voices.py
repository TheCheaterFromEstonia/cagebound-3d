#!/usr/bin/env python3
"""Bake original CAGEBOUND announcer lines to optional local MP3 clips.

No request is sent unless --generate is passed and the user confirms the batch.
Uses Python's standard library only. Secrets are read from the process environment
or a hidden terminal prompt and are never saved to disk or printed.
"""

from __future__ import annotations

import argparse
import getpass
import json
import os
import sys
import tempfile
from pathlib import Path
from urllib.error import HTTPError, URLError
from urllib.parse import quote, urlencode
from urllib.request import Request, urlopen


ROOT = Path(__file__).resolve().parent.parent
OUTPUT_DIR = ROOT / "audio" / "voices"
MODEL_ID = "eleven_multilingual_v2"
OUTPUT_FORMAT = "mp3_44100_128"

# Original announcer and referee copy written for CAGEBOUND.
LINES = {
    "intro": (
        "Welcome to the Harbor Fight League. Live from the cage, this is CAGEBOUND. "
        "The fighters are ready. Let's get to it."
    ),
    "round_1": (
        "The referee calls them to the center. Round one. Touch gloves and come out fighting."
    ),
    "round_2": "Round two is about to begin. Fighters, ready up.",
    "round_3": "This is the third and final round. Leave nothing in reserve.",
    "ko": "The referee steps in. That's the stoppage. The bout is over.",
    "decision": (
        "After three rounds, the judges have reached a decision. "
        "Give both fighters a hand."
    ),
}


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument(
        "--generate",
        action="store_true",
        help="send requests for missing clips after an explicit confirmation",
    )
    mode.add_argument(
        "--dry-run",
        action="store_true",
        help="preview cache state and request count without reading a key or making requests",
    )
    parser.add_argument(
        "--voice-id",
        default=os.environ.get("ELEVENLABS_VOICE_ID", ""),
        help="ElevenLabs voice ID (or set ELEVENLABS_VOICE_ID)",
    )
    parser.add_argument(
        "--force", action="store_true", help="regenerate clips that already exist"
    )
    parser.add_argument(
        "--output-dir",
        type=Path,
        default=OUTPUT_DIR,
        help="clip folder (default: audio/voices)",
    )
    return parser


def preview(output_dir: Path, force: bool) -> tuple[list[tuple[str, Path, bool]], int]:
    plan: list[tuple[str, Path, bool]] = []
    total_chars = 0
    print("ElevenLabs voice bake preview (no API key read; no network requests).")
    for event, text in LINES.items():
        path = output_dir / f"{event}.mp3"
        cached = path.is_file() and not force
        plan.append((event, path, cached))
        total_chars += 0 if cached else len(text)
        print(f"  {event:10} {'cached' if cached else 'would bake'}  {path}")
    requests = sum(1 for _, _, cached in plan if not cached)
    print(f"{requests} request(s) planned; {total_chars} text characters to synthesize.")
    return plan, total_chars


def request_clip(voice_id: str, api_key: str, text: str) -> bytes:
    endpoint = (
        "https://api.elevenlabs.io/v1/text-to-speech/"
        + quote(voice_id, safe="")
        + "?"
        + urlencode({"output_format": OUTPUT_FORMAT})
    )
    body = json.dumps({"text": text, "model_id": MODEL_ID}).encode("utf-8")
    request = Request(
        endpoint,
        data=body,
        headers={
            "xi-api-key": api_key,
            "Content-Type": "application/json",
            "Accept": "audio/mpeg",
        },
        method="POST",
    )
    try:
        with urlopen(request, timeout=90) as response:
            if response.status != 200:
                raise RuntimeError(f"ElevenLabs returned HTTP {response.status}.")
            audio = response.read()
    except HTTPError as error:
        raise RuntimeError(f"ElevenLabs returned HTTP {error.code}.") from None
    except URLError as error:
        reason = getattr(error, "reason", "network error")
        raise RuntimeError(f"Request failed: {reason}") from None
    if not audio or not (audio.startswith(b"ID3") or (len(audio) > 1 and audio[0] == 0xFF and audio[1] & 0xE0 == 0xE0)):
        raise RuntimeError("The API response did not contain a recognizable MP3 stream.")
    return audio


def write_atomic(path: Path, data: bytes) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    temp_name: str | None = None
    try:
        with tempfile.NamedTemporaryFile(
            mode="wb", dir=path.parent, prefix=f".{path.stem}.", suffix=".part", delete=False
        ) as temp:
            temp_name = temp.name
            temp.write(data)
            temp.flush()
            os.fsync(temp.fileno())
        Path(temp_name).replace(path)
    finally:
        if temp_name and Path(temp_name).exists():
            Path(temp_name).unlink()


def get_api_key() -> str:
    key = os.environ.get("ELEVENLABS_API_KEY", "").strip()
    if key:
        return key
    if not sys.stdin.isatty():
        raise RuntimeError(
            "ELEVENLABS_API_KEY is unset and no interactive terminal is available for a hidden prompt."
        )
    key = getpass.getpass("ElevenLabs API key (hidden; used only for this process): ").strip()
    if not key:
        raise RuntimeError("No API key was entered.")
    return key


def main() -> int:
    args = build_parser().parse_args()
    plan, _ = preview(args.output_dir, args.force)
    if not args.generate:
        return 0

    pending = [(event, path) for event, path, cached in plan if not cached]
    if not pending:
        print("All clips are cached; nothing to generate.")
        return 0
    voice_id = args.voice_id.strip()
    if not voice_id:
        if not sys.stdin.isatty():
            print("Set ELEVENLABS_VOICE_ID or pass --voice-id before generating.", file=sys.stderr)
            return 2
        voice_id = input("ElevenLabs voice ID: ").strip()
    if not voice_id:
        print("No voice ID was provided.", file=sys.stderr)
        return 2

    print(
        f"This will send {len(pending)} text-to-speech request(s) and may use account credits. "
        "No requests have been sent yet."
    )
    if not sys.stdin.isatty():
        print("Interactive confirmation is required; run from a terminal.", file=sys.stderr)
        return 2
    if input("Generate these missing clips now? [y/N]: ").strip().lower() not in {"y", "yes"}:
        print("Cancelled; no requests were sent.")
        return 0

    api_key = get_api_key()
    succeeded = 0
    for event, path in pending:
        print(f"Baking {event}...")
        try:
            data = request_clip(voice_id, api_key, LINES[event])
            write_atomic(path, data)
        except (OSError, RuntimeError) as error:
            print(f"  failed: {error}", file=sys.stderr)
            continue
        succeeded += 1
        print(f"  wrote {path} ({len(data)} bytes)")
    print(f"Finished: {succeeded}/{len(pending)} clip(s) baked.")
    return 0 if succeeded == len(pending) else 1


if __name__ == "__main__":
    raise SystemExit(main())
