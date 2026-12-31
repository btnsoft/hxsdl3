#!/usr/bin/env python3
"""Runs the tests on HashLink and C++ (libhxcpp or hxcpp) at the same time, on macOS, Windows and Linux.

    python3 tests/run.py [hl] [cpp] [--cube] [--packed] [haxe arguments]

HashLink is found like in tools/build_hdll.py: set HASHLINK, or have hl in PATH. --cube also draws one frame of
examples/cube to build/<target>-cube.bmp; it needs a GPU driver, but no window. --packed tests what users get: it
replaces native/lib/<platform> with the content of build/packs/hxsdl3-<platform>.zip and builds no .hdll files.
The full output is in build/<target>.log.
"""
import os
import platform
import shutil
import subprocess
import sys
import time
import zipfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools"))
import build_hdll
import pack

BUILD = ROOT / "build"
WINDOWS = platform.system() == "Windows"


class Failed(Exception):
    pass


class Target:
    def __init__(self, name, haxe_args, packed):
        self.name = name
        self.packed = packed
        self.haxe_args = haxe_args
        self.log = open(BUILD / f"{name}.log", "w+", encoding="utf-8", errors="replace")

    def run(self, command, what, cwd=ROOT, env=None, timeout=None):
        """Output goes to the log; returns the part this command wrote."""
        self.log.seek(0, 2)
        start = self.log.tell()
        try:
            code = subprocess.run([str(c) for c in command], cwd=cwd, env={**os.environ, **(env or {})}, timeout=timeout,
                                  stdin=subprocess.DEVNULL, stdout=self.log, stderr=subprocess.STDOUT).returncode
        except subprocess.TimeoutExpired:
            code = "no answer"
        self.log.seek(start)
        out = self.log.read()
        if code != 0:
            raise Failed(f"{what} failed ({code}), see build/{self.name}.log\n" + "\n".join(out.splitlines()[-15:]))
        return out

    def start(self, folder, hxml, program, env=None):
        """Compiles with folder/hxml and runs what it makes. Both programs are named after their main class."""
        self.run(["haxe", "--cwd", folder, hxml, *self.haxe_args], "haxe")
        return self.run([*self.command(program), folder / self.output(program)], program, folder, {**self.env(), **(env or {})}, 300)


class HashLink(Target):
    def prepare(self):
        if not self.packed:
            self.run([sys.executable, ROOT / "tools" / "build_hdll.py"], "tools/build_hdll.py")
        self.hl = build_hdll.hashlink("hl.exe" if WINDOWS else "hl", ["build/bin", "bin", ".", "x64/Release"])

    def command(self, program):
        return [self.hl]

    def output(self, program):
        return f"build/{program.lower()}.hl"

    def env(self):
        """Where the system looks for the .hdll files and for what they need."""
        name = {"Darwin": "DYLD_LIBRARY_PATH", "Windows": "PATH"}.get(platform.system(), "LD_LIBRARY_PATH")
        folders = [ROOT / "native" / "lib" / build_hdll.host(), build_hdll.library_folder(), self.hl.parent, self.hl.parent.parent / "lib"]
        return {name: os.pathsep.join([*map(str, folders), os.environ.get(name, "")])}


class Hxcpp(Target):
    def prepare(self):
        if platform.machine() == "arm64" and platform.system() == "Darwin" and not any("HXCPP_" in a for a in self.haxe_args):
            self.haxe_args = ["-D", "HXCPP_ARM64", *self.haxe_args]

    def command(self, program):
        return []

    def output(self, program):
        debug = "-debug" if "-debug" in self.haxe_args or "--debug" in self.haxe_args else ""
        return f"build/cpp/{program}{debug}{'.exe' if WINDOWS else ''}"

    def env(self):
        """Nothing: the build puts what the program needs next to it."""
        return {}


def colors(path):
    """The number of different pixels in an uncompressed .bmp, and its pixels."""
    data = path.read_bytes()
    start, size = int.from_bytes(data[10:14], "little"), int.from_bytes(data[28:30], "little") // 8
    pixels = [data[i:i + 3] for i in range(start, len(data) - size + 1, size)]
    return len(set(pixels)), pixels


def test(target, cube):
    start = time.time()
    try:
        target.prepare()
        print(target.start(ROOT, f"tests/{target.name}.hxml", "Test").strip().splitlines()[-1], flush=True)
        if cube:
            shot = BUILD / f"{target.name}-cube.bmp"
            shot.unlink(missing_ok=True)
            driver = target.start(ROOT / "examples" / "cube", f"{target.name}.hxml", "Cube", {"CUBE_SHOT": str(shot)}).strip().splitlines()[-1]
            count = colors(shot)[0]
            print(f"cube ({target.name}): {driver}, {count} colors in build/{shot.name}", flush=True)
            if count < 4:
                raise Failed("the cube is not in the picture")
        print(f"{target.name}: ok, {time.time() - start:.0f} s", flush=True)
        return True
    except Failed as reason:
        print(f"{target.name}: {reason}", flush=True)
        return False


def unpack():
    """Puts the pack of this platform in the place where `haxelib run hxsdl3 install` puts it."""
    file = BUILD / "packs" / f"hxsdl3-{build_hdll.host()}.zip"
    folder = ROOT / "native" / "lib" / build_hdll.host()
    if not file.exists():
        raise SystemExit(f"there is no {file}: run tools/pack.py {build_hdll.host()}")
    shutil.rmtree(folder, ignore_errors=True)
    with zipfile.ZipFile(file) as archive:
        archive.extractall(folder)
    missing = [name for name in pack.expected(build_hdll.host()) if not (folder / name).exists()]
    if missing:
        raise SystemExit(f"{file} has no {', '.join(missing)}")
    os.environ.pop("SDL3_LIB", None)  # it would hide what the pack does not have


def main():
    args = sys.argv[1:]
    if "--help" in args or "-h" in args:
        raise SystemExit(__doc__)
    cube, packed = "--cube" in args, "--packed" in args
    kinds = {"hl": HashLink, "cpp": Hxcpp}
    names = [a for a in args if a in kinds] or list(kinds)
    haxe_args = [a for a in args if a not in kinds and a not in ("--cube", "--packed")]
    BUILD.mkdir(exist_ok=True)
    sys.stdout.reconfigure(errors="replace")
    if packed:
        unpack()
    targets = [kinds[name](name, haxe_args, packed) for name in names]
    with ThreadPoolExecutor() as pool:
        ok = all(list(pool.map(lambda t: test(t, cube), targets)))
    raise SystemExit(0 if ok else 1)


if __name__ == "__main__":
    main()
