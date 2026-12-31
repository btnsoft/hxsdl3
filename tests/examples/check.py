#!/usr/bin/env python3
"""Compiles every example for both targets and runs it with a hidden window, no sound and faked input.

tests/examples/check.py [--only text] [--target hl|cpp] [--compile]

Each example is built twice: as it is, and with Shot.hx to save a picture to build/shots (a .png on macOS,
to be looked at). Exits with 1 when something did not compile, failed to run or gave no picture.
"""
import argparse
import os
import platform
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from contextlib import nullcontext
from pathlib import Path
from threading import Lock

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent.parent / "examples"))
import run  # noqa: E402

SHOTS = run.ROOT / "build" / "shots"

# Faked input, see Shot.hx. A few run on SDL's dummy video driver, which has its own clipboard and mouse.
INPUT = {
    "demo/showcase": "island",
    "audio/planar-data": "click-left", "misc/clipboard": "copy-paste", "pen/drawing-lines": "pen",
    "demo/snake": "down", "demo/woodeneye-008": "players", "camera/read-and-draw": "camera", "camera/vhs-camera": "camera",
    "dialogs/file-dialog": "open", "ttf/text": "type", "input/joystick-polling": "pad", "input/joystick-events": "pad", "input/gamepad-polling": "pad",
    "input/gamepad-events": "pad", "input/gamepad-rumble": "pad",
}
TIME = {"audio/planar-data": "400",  # its sound is short
        "demo/showcase": "5000"}
DUMMY_VIDEO = {"misc/clipboard", "demo/woodeneye-008"}
ARGUMENTS = {"demo/bytepusher": lambda: [bytepusher()]}
# hxcpp shares a precompiled header between builds here, and must not write it in one while another reads it.
ONE_BUILD = Lock() if platform.system() != "Darwin" else nullcontext()
NO_PICTURE = {"camera/list", "dialogs/message-box", "net/echo"}  # these only print


def bytepusher():
    """A program for the BytePusher example: it copies a picture to the screen, one byte per instruction."""
    code, picture, screen = 0x100000, 0x020000, 0x010000
    ram = bytearray(code + 0x10000 * 9)
    ram[2:6] = code.to_bytes(3, "big") + bytes([screen >> 16])
    for i in range(0x10000):
        x, y = i % 256, i // 256
        ram[picture + i] = x * 6 // 256 * 36 + y * 6 // 256 * 6 + (x + y) % 6
        following = code + (i + 1) % 0x10000 * 9
        ram[code + i * 9:code + i * 9 + 9] = b"".join(n.to_bytes(3, "big") for n in (picture + i, screen + i, following))
    path = run.ROOT / "build" / "check" / "picture.BytePusher"
    path.write_bytes(ram)
    return str(path)


def script(command, env=None, log=None, timeout=300):
    done = subprocess.run(command, cwd=run.ROOT, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=timeout)
    log.write_bytes(done.stdout)
    return done.returncode


def check(job):
    name, target, compile_only = job
    folder = run.ROOT / "build" / "check" / name / target
    results = []
    for kind, extra in (("plain", ()), ("shot", ("-cp", str(HERE), "--macro", "Shot.install()"))):
        out = folder / kind
        out.mkdir(parents=True, exist_ok=True)
        # A process of its own, so that its output goes to a log.
        code = f"import sys; sys.path.insert(0, {str(run.EXAMPLES)!r}); import run; from pathlib import Path; " \
               f"run.build({name!r}, {target!r}, Path({str(out)!r}), {extra!r})"
        with ONE_BUILD if target == "cpp" else nullcontext():
            failed = script([sys.executable, "-c", code], log=folder / f"{kind}.log")
        if failed:
            return name, target, f"does not compile, see {folder}/{kind}.log"
        results.append(out)
    if compile_only:
        return name, target, "compiles"

    picture = SHOTS / f"{name.replace('/', '-')}-{target}.bmp"
    picture.unlink(missing_ok=True)
    command, env = run.command(target, out)
    command += ARGUMENTS.get(name, list)()
    env.update(SDL_AUDIO_DRIVER="dummy", SDL_ASSERT="abort", SDL_MAC_BACKGROUND_APP="1", HXSDL3_SHOT=str(picture),
               HXSDL3_SHOT_CAMERA=str(run.EXAMPLES / "assets" / "sample.png"))
    if name in INPUT:
        env["HXSDL3_SHOT_INPUT"] = INPUT[name]
    if name in TIME:
        env["HXSDL3_SHOT_MS"] = TIME[name]
    if name in DUMMY_VIDEO:
        env["SDL_VIDEO_DRIVER"] = "dummy"
    try:
        code = script(command, env=env, log=folder / "run.log", timeout=30)
    except subprocess.TimeoutExpired:
        return name, target, "FAILED: did not end"
    if code:
        return name, target, f"FAILED: exit code {code}, see {folder}/run.log"
    if name in NO_PICTURE:
        return name, target, "runs"
    if not picture.exists():
        return name, target, "FAILED: no picture"
    if platform.system() == "Darwin":
        subprocess.run(["sips", "-s", "format", "png", str(picture), "--out", str(picture.with_suffix(".png"))],
                       stdout=subprocess.DEVNULL, check=True)
        picture.unlink()
    return name, target, "runs"


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--only", default="", help="only examples with this text in their name")
    parser.add_argument("--target", choices=("hl", "cpp"))
    parser.add_argument("--compile", action="store_true", help="do not run them")
    args = parser.parse_args()
    os.environ.setdefault("HXCPP_COMPILE_CACHE", str(run.ROOT / "build" / "hxcache"))
    # After each build hxcpp tidies the cache, and deletes empty folders that another build is about to use.
    os.environ["HXCPP_CACHE_MB"] = "0"
    SHOTS.mkdir(parents=True, exist_ok=True)
    names = [n for n in run.names() if args.only in n]
    targets = [args.target] if args.target else ["hl", "cpp"]
    failed = 0
    with ThreadPoolExecutor(4) as pool:
        for name, target, result in pool.map(check, [(n, t, args.compile) for t in targets for n in names]):
            print(f"{name:32} {target:4} {result}", flush=True)
            failed += result not in ("runs", "compiles")
    print(f"{len(names) * len(targets) - failed} good, {failed} failed")
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
