#!/usr/bin/env python3
"""Builds and runs one example: examples/run.py renderer/clear [hl|cpp] [arguments for the example]

Without a target it uses HashLink, which needs the .hdll files that tools/build_hdll.py makes. HashLink is found like
there: set HASHLINK, or have hl in PATH. Everything is written to build/examples.
"""
import os
import platform
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
EXAMPLES = ROOT / "examples"
sys.path.insert(0, str(ROOT / "tools"))
import build_hdll  # noqa: E402

WINDOWS = platform.system() == "Windows"


def names():
    return sorted(p.parent.relative_to(EXAMPLES).as_posix() for p in EXAMPLES.glob("*/*/Main.hx"))


def build(name, target, out, extra=()):
    """Compiles an example into the folder `out`."""
    source = EXAMPLES / name
    out.mkdir(parents=True, exist_ok=True)
    args = ["haxe", "-cp", str(source), "-lib", "hxsdl3", "-main", "Main", *extra]
    if target == "hl":
        args += ["-hl", str(out / "main.hl")]
    else:
        if platform.system() == "Darwin" and platform.machine() == "arm64":
            args += ["-D", "HXCPP_ARM64"]
        args += ["-cpp", str(out)]
    subprocess.run(args, check=True, cwd=ROOT, shell=WINDOWS)  # haxe can be a .cmd on Windows

    # The files that the example loads go next to the program.
    code = "".join(file.read_text(encoding="utf-8") for file in source.glob("*.hx"))
    for asset in (EXAMPLES / "assets").iterdir():
        if f'"{asset.name}"' in code or f"/{asset.name}'" in code:
            shutil.copy(asset, out)
    for asset in source.iterdir():
        if asset.suffix != ".hx":
            shutil.copy(asset, out)


def command(target, out):
    """What to run after `build`, and its environment."""
    if target == "cpp":
        return [str(out / ("Main.exe" if WINDOWS else "Main"))], dict(os.environ)
    hl = build_hdll.hashlink("hl.exe" if WINDOWS else "hl", ["build/bin", "bin", ".", "x64/Release"])
    # Where the system looks for the .hdll files and for the SDL libraries that they need.
    variable = {"Darwin": "DYLD_LIBRARY_PATH", "Windows": "PATH"}.get(platform.system(), "LD_LIBRARY_PATH")
    folders = [build_hdll.NATIVE / "lib" / build_hdll.host(), build_hdll.library_folder(), hl.parent, hl.parent.parent / "lib"]
    env = {**os.environ, variable: os.pathsep.join([*map(str, folders), os.environ.get(variable, "")])}
    return [str(hl), str(out / "main.hl")], env


def main():
    if len(sys.argv) < 2 or sys.argv[1] not in names():
        sys.exit(__doc__ + "\nExamples:\n  " + "\n  ".join(names()))
    name, rest = sys.argv[1], sys.argv[2:]
    target = rest.pop(0) if rest and rest[0] in ("hl", "cpp") else "hl"
    out = ROOT / "build" / "examples" / name / target
    build(name, target, out)
    program, env = command(target, out)
    sys.exit(subprocess.run([*program, *rest], env=env).returncode)


if __name__ == "__main__":
    main()
