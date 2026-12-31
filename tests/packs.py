#!/usr/bin/env python3
"""Tries `haxelib run hxsdl3 install` and `copy`, and `tests/run.py --packed`, with small made-up packs. Needs no network."""
import hashlib
import json
import os
import shutil
import subprocess
import sys
import tempfile
import zipfile
from pathlib import Path

import run

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools"))
import build_hdll
import pack

PLATFORMS = ["macos", "windows-x64", "windows-arm64", "linux-x64", "linux-arm64"]
failed = 0


def check(what, ok, output=""):
    global failed
    if not ok:
        failed += 1
        print("FAIL", what, output)


def make(file, names):
    file.parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(file, "w") as out:
        for name in names:
            out.writestr(name, "content of " + name)


def main():
    with tempfile.TemporaryDirectory() as folder:
        library, app = Path(folder).resolve() / "library", Path(folder).resolve() / "app"
        packs = {}
        for platform in PLATFORMS:
            file = app / "packs" / f"hxsdl3-{platform}.zip"
            make(file, pack.expected(platform))
            data = file.read_bytes()
            packs[platform] = {"file": file.name, "size": len(data), "sha256": hashlib.sha256(data).hexdigest()}
        (library / "native").mkdir(parents=True)
        shutil.copy(ROOT / "Run.hx", library)
        (library / "native" / "packs.json").write_text(json.dumps({"release": "test", "packs": packs}))

        def tool(*args, source="packs", **more):
            # as haxelib does it: in the library's folder, with the caller's folder at the end
            env = {**os.environ, "HAXELIB_RUN": "1", "HXSDL3_PACKS": source, **more}
            result = subprocess.run(["haxe", "--run", "Run", *args, str(app) + os.sep], cwd=library, env=env,
                                    stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
            return result.returncode == 0, result.stdout

        def installs(platform, **more):
            shutil.rmtree(library / "native" / "lib", ignore_errors=True)
            ok, output = tool("install", **more)
            check(f"install for this computer: {platform}", ok and (library / "native" / "lib" / platform).exists(), output)

        installs(build_hdll.host())
        if os.name == "nt":
            # Haxe for Windows is an x64 program. On arm64 Windows says AMD64 to it, and only this names the processor.
            installs("windows-arm64", PROCESSOR_ARCHITECTURE="AMD64", PROCESSOR_IDENTIFIER="ARMv8 (64-bit) Family 8 Model D49 Revision 0, Microsoft Corporation")
        check("install from a relative folder", *tool("install", *PLATFORMS))
        check("install from an absolute folder", *tool("install", "macos", source=str(app / "packs")))
        check("install from a folder that is not there", not tool("install", "macos", source="nothing")[0])

        def copied(name):
            return {f.name for f in (app / name).iterdir()} if (app / name).exists() else set()

        for platform in PLATFORMS:
            check(f"copy all of {platform}", *tool("copy", platform, "--platform", platform))
            check(f"all of {platform}", copied(platform) == set(pack.expected(platform)), copied(platform))
        check("copy one library", *tool("copy", "one", "net", "--platform", "macos"))
        check("one library", copied("one") == {"libSDL3.dylib", "hxsdl3.hdll", "libSDL3_net.dylib", "hxsdl3_net.hdll"}, copied("one"))
        check("copy a library without HashLink files", *tool("copy", "arm", "net", "--platform", "windows-arm64"))

        installed = library / "native" / "lib" / "macos"
        (installed / "hxsdl3_net.hdll").unlink()
        check("copy without a HashLink file", not tool("copy", "half", "net", "--platform", "macos")[0] and not copied("half"))
        (installed / "libSDL3_net.dylib").unlink()
        ok, output = tool("copy", "none", "net", "--platform", "macos")
        check("copy a library that is not there", not ok and "SDL3_net" in output and not copied("none"), output)
        check("copy the libraries that are there", *tool("copy", "rest", "--platform", "macos"))

        host = build_hdll.host()
        run.ROOT, run.BUILD = library, library / "build"
        file = run.BUILD / "packs" / f"hxsdl3-{host}.zip"
        os.environ["SDL3_LIB"] = str(app)
        make(file, pack.expected(host))
        run.unpack()
        check("--packed uses the pack and not SDL3_LIB", "SDL3_LIB" not in os.environ)
        make(file, pack.expected(host)[:-1])
        try:
            run.unpack()
            check("--packed with a pack that misses a file", False)
        except SystemExit:
            pass
    print("packs:", "ok" if failed == 0 else f"{failed} failed")
    sys.exit(failed != 0)


if __name__ == "__main__":
    main()
