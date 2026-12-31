#!/usr/bin/env python3
"""Builds and runs one example: examples/run.py renderer/clear [hl|cpp] [arguments for the example]

Without a target it uses HashLink. For HashLink set HASHLINK to its source tree or install folder, or
have `hl` in the PATH. Everything is written to build/examples.
"""
import os
import platform
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
EXAMPLES = ROOT / "examples"


def names():
    return sorted(str(p.parent.relative_to(EXAMPLES).as_posix()) for p in EXAMPLES.glob("*/*/Main.hx"))


def libraries():
    """The folder with the native libraries of this machine."""
    system = {"Darwin": "macos", "Windows": "windows", "Linux": "linux"}[platform.system()]
    arch = "arm64" if platform.machine().lower() in ("arm64", "aarch64") else "x64"
    folder = ROOT / "native" / "lib" / (system if system == "macos" else f"{system}-{arch}")
    return folder if folder.is_dir() else folder.parent


def hashlink(program):
    """The command that runs a .hl file, and the environment in which it finds its libraries."""
    folders = [str(program.parent)]
    home = os.environ.get("HASHLINK")
    hl = None
    for folder in [Path(home, "build", "bin"), Path(home, "bin"), Path(home)] if home else []:
        hl = hl or shutil.which("hl", path=str(folder))
        folders += [str(folder), str(folder.parent / "lib")]
    hl = hl or shutil.which("hl")
    if not hl:
        sys.exit("HashLink not found: set HASHLINK or add hl to the PATH")
    env = dict(os.environ)
    for name in ("DYLD_LIBRARY_PATH", "LD_LIBRARY_PATH", "PATH"):
        env[name] = os.pathsep.join(folders + [env.get(name, "")])
    return [hl, str(program)], env


def build(name, target, out, extra=()):
    """Compiles an example into `out` and returns the program's path."""
    source = EXAMPLES / name
    out.mkdir(parents=True, exist_ok=True)
    args = ["haxe", "-cp", str(source), "-lib", "hxsdl3", "-main", "Main", *extra]
    if target == "hl":
        program = out / "main.hl"
        args += ["-hl", str(program)]
    else:
        program = out / ("Main.exe" if platform.system() == "Windows" else "Main")
        if platform.system() == "Darwin" and platform.machine() == "arm64":
            args += ["-D", "HXCPP_ARM64"]
        args += ["-cpp", str(out)]
    subprocess.run(args, check=True, cwd=ROOT)

    # Libraries and assets go next to the program.
    for file in libraries().iterdir():
        if file.is_file() and (target == "hl" or file.suffix != ".hdll"):
            shutil.copy(file, out)
    code = (source / "Main.hx").read_text(encoding="utf-8")
    for asset in (EXAMPLES / "assets").iterdir():
        if f'"{asset.name}"' in code:
            shutil.copy(asset, out)
    return program


def main():
    if len(sys.argv) < 2 or sys.argv[1] not in names():
        sys.exit(__doc__ + "\nExamples:\n  " + "\n  ".join(names()))
    name, rest = sys.argv[1], sys.argv[2:]
    target = rest.pop(0) if rest and rest[0] in ("hl", "cpp") else "hl"
    program = build(name, target, ROOT / "build" / "examples" / name / target)
    command, env = hashlink(program) if target == "hl" else ([str(program)], None)
    sys.exit(subprocess.run([*command, *rest], env=env).returncode)


if __name__ == "__main__":
    main()
