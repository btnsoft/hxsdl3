#!/usr/bin/env python3
"""Builds the HashLink glue: every native/<name>_hl.c becomes native/lib/<platform>/<name>.hdll.

Needs a C compiler (Visual Studio or its Build Tools on Windows) and HashLink: a release, an install prefix or a
source tree. It is taken from HASHLINK, or found through hl in PATH. The SDL libraries are taken from
native/lib/<platform>, or from SDL3_LIB. CC and CFLAGS are used as usual.

Usage: python3 tools/build_hdll.py [name ...]
"""
import os
import platform
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
NATIVE = ROOT / "native"


def host():
    """The name of this machine in native/lib."""
    system = platform.system()
    if system == "Darwin":
        return "macos"
    arch = "arm64" if platform.machine().lower() in ("arm64", "aarch64") else "x64"
    return {"Windows": "windows", "Linux": "linux"}[system] + "-" + arch


def library_folder():
    return Path(os.environ.get("SDL3_LIB") or NATIVE / "lib" / host()).resolve()


def find_library(name):
    """The file to link for an SDL library: the name the system looks for at run time comes first."""
    names = {
        "macos": [f"lib{name}.0.dylib", f"lib{name}.dylib"],
        "linux": [f"lib{name}.so.0", f"lib{name}.so"],
        "windows": [f"{name}.lib"],
    }[host().split("-")[0]]
    for file in names:
        if (library_folder() / file).exists():
            return library_folder() / file
    return None


def library(name):
    found = find_library(name)
    if not found:
        raise SystemExit(f"There is no {name} library in {library_folder()}")
    return found


def hashlink(file, folders):
    """Finds a file of HashLink in the usual folders of a release, an install prefix or a source tree."""
    if os.environ.get("HASHLINK"):
        roots = [Path(os.environ["HASHLINK"]).resolve()]
    else:
        program = shutil.which("hl")
        here = [Path(program).resolve().parent] if program else []
        roots = here + [p.parent for p in here] + [Path("/usr/local"), Path("/opt/homebrew"), Path("/usr")]
    for root in roots:
        for folder in folders:
            if (root / folder / file).is_file():
                return root / folder / file
    raise SystemExit(f"There is no {file} in {', '.join(map(str, roots))}. Set HASHLINK to a HashLink release or source tree.")


def msvc():
    """The environment of the Visual Studio command prompt."""
    if shutil.which("cl"):
        return dict(os.environ)
    vswhere = Path(os.environ["ProgramFiles(x86)"]) / "Microsoft Visual Studio" / "Installer" / "vswhere.exe"
    found = vswhere.exists() and subprocess.run(
        [str(vswhere), "-latest", "-products", "*", "-requires", "Microsoft.VisualStudio.Component.VC.Tools.x86.x64",
         "-property", "installationPath", "-utf8"], capture_output=True, encoding="utf-8").stdout.strip()
    if not found:
        raise SystemExit("Visual Studio was not found. Install its Build Tools with the C++ workload.")
    arch = "arm64" if host().endswith("arm64") else "x64"
    script = f'"{found}\\VC\\Auxiliary\\Build\\vcvarsall.bat"'
    # With /u the output of `set` is UTF-16, whatever the code page is.
    out = subprocess.run(f'cmd /u /s /c "{script} {arch} >nul && set"', capture_output=True, check=True).stdout
    env = dict(line.split("=", 1) for line in out.decode("utf-16-le").splitlines() if "=" in line)
    return {**os.environ, **{key.upper(): value for key, value in env.items()}}


def build(source, env):
    name = source.stem[:-len("_hl")]
    out = NATIVE / "lib" / host() / f"{name}.hdll"
    out.parent.mkdir(parents=True, exist_ok=True)
    libraries = ["SDL3"] if name == "hxsdl3" else [name.replace("hxsdl3", "SDL3"), "SDL3"]
    files = [str(library(lib)) for lib in libraries]
    header = str(hashlink("hl.h", ["include", "src", "."]).parent)
    flags = os.environ.get("CFLAGS", "").split()
    with tempfile.TemporaryDirectory() as temp:
        if host().startswith("windows"):
            libhl = str(hashlink("libhl.lib", [".", "lib", "x64/Release", "Release"]))
            command = [shutil.which("cl", path=env["PATH"]), "/nologo", "/std:c11", "/utf-8", "/O2", "/MT", "/LD", *flags,
                       f"/I{NATIVE}", f"/I{NATIVE / 'include'}", f"/I{header}", str(source), str(NATIVE / "delayload.c"),
                       f"/Fo{temp}\\", f"/Fe{temp}\\{name}.hdll", "/link", f"/IMPLIB:{temp}\\{name}.lib",
                       *files, libhl, "delayimp.lib", "/IGNORE:4199", *[f"/DELAYLOAD:{lib}.dll" for lib in libraries]]
        else:
            command = [*os.environ.get("CC", "cc").split(), "-O2", "-fPIC", "-shared", *flags,
                       f"-I{NATIVE}", f"-I{NATIVE / 'include'}", f"-I{header}", str(source), "-o", f"{temp}/{name}.hdll", *files]
            if host() == "macos":
                archs = subprocess.run(["lipo", "-archs", files[0]], capture_output=True, text=True, check=True).stdout.split()
                for arch in archs:
                    command += ["-arch", arch]
                # libhl is not linked: its symbols come from the running program, whatever version it is.
                command += ["-mmacosx-version-min=11.0", "-undefined", "dynamic_lookup",
                            f"-Wl,-install_name,@rpath/{name}.hdll", "-Wl,-rpath,@loader_path"]
            else:
                command += ["-Wl,-rpath,$ORIGIN"]
        if subprocess.run(command, env=env).returncode:
            raise SystemExit(f"Could not build {name}.hdll")
        # A new file and not new contents: macOS kills programs whose signed library was overwritten.
        out.unlink(missing_ok=True)
        shutil.copyfile(f"{temp}/{name}.hdll", out)
        out.chmod(0o755)
    print(out.relative_to(ROOT))


def main(names=()):
    if not names:
        names = [p.stem[:-len("_hl")] for p in sorted(NATIVE.glob("*_hl.c"))]
        for name in [n for n in names if n != "hxsdl3" and not find_library(n.replace("hxsdl3", "SDL3"))]:
            print(f"skipped {name}.hdll: its SDL library is not in {library_folder()}")
            names.remove(name)
    env = msvc() if host().startswith("windows") else dict(os.environ)
    for name in names:
        build(NATIVE / f"{name}_hl.c", env)


if __name__ == "__main__":
    if any(a.startswith("-") for a in sys.argv[1:]):
        raise SystemExit(__doc__)
    main(sys.argv[1:])
