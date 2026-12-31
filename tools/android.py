#!/usr/bin/env python3
"""Builds a Haxe program with hxcpp and packs it into an .apk, without Gradle.

    python3 tools/android.py examples/cube/cpp.hxml [--id org.example.cube] [--name Cube] [--abi arm64-v8a]
                             [--assets folder] [--install] [-- haxe arguments]

Needs the Android SDK (ANDROID_HOME, with build-tools and a platform), the NDK (ANDROID_NDK_ROOT, r27 or newer) and a
JDK (JAVA_HOME). The apk is signed with a debug key. --install also puts it on the connected device and starts it.
For a game that goes to a store, use SDL's Gradle project instead: it needs the same libmain.so.
"""
import argparse
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ABIS = {"arm64-v8a": ("HXCPP_ARM64", "aarch64-linux-android"), "armeabi-v7a": ("HXCPP_ARMV7", "arm-linux-androideabi"),
        "x86": ("HXCPP_X86", "i686-linux-android"), "x86_64": ("HXCPP_X86_64", "x86_64-linux-android")}
MIN_SDK = 24
MANIFEST = """<?xml version="1.0" encoding="utf-8"?>
<manifest xmlns:android="http://schemas.android.com/apk/res/android" package="{id}" android:versionCode="1" android:versionName="1.0">
	<uses-feature android:glEsVersion="0x00020000" />
	<uses-feature android:name="android.hardware.touchscreen" android:required="false" />
	<uses-feature android:name="android.hardware.gamepad" android:required="false" />
	<uses-permission android:name="android.permission.INTERNET" />
	<uses-permission android:name="android.permission.VIBRATE" />
	<application android:label="{name}" android:hasCode="true" android:debuggable="true" android:extractNativeLibs="false"
			android:theme="@android:style/Theme.NoTitleBar.Fullscreen">
		<activity android:name="org.libsdl.app.SDLActivity" android:exported="true" android:launchMode="singleInstance"
				android:alwaysRetainTaskState="true"
				android:configChanges="layoutDirection|locale|orientation|uiMode|screenLayout|screenSize|smallestScreenSize|keyboard|keyboardHidden|navigation">
			<intent-filter>
				<action android:name="android.intent.action.MAIN" />
				<category android:name="android.intent.category.LAUNCHER" />
			</intent-filter>
		</activity>
	</application>
</manifest>
"""


def run(*command, **options):
    if subprocess.run([str(c) for c in command], **options).returncode:
        raise SystemExit(f"{Path(str(command[0])).name} failed")


def folder(variable):
    path = os.environ.get(variable)
    if not path or not Path(path).is_dir():
        raise SystemExit(f"Set {variable}")
    return Path(path)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("hxml", type=Path)
    parser.add_argument("--id", default="org.hxsdl3.app")
    parser.add_argument("--name", default="hxsdl3")
    parser.add_argument("--abi", default="arm64-v8a", choices=ABIS)
    parser.add_argument("--assets", type=Path, help="a folder to add; its files open as folder/file, as on a desktop")
    parser.add_argument("--cwd", type=Path, help="the folder to run haxe in; default: that of the hxml")
    parser.add_argument("--install", action="store_true")
    # argparse of older Pythons does not split at -- by itself.
    split = sys.argv.index("--") if "--" in sys.argv else len(sys.argv)
    args, haxe_args = parser.parse_args(sys.argv[1:split]), sys.argv[split + 1:]
    sdk, ndk, java = folder("ANDROID_HOME"), folder("ANDROID_NDK_ROOT"), folder("JAVA_HOME")
    tools = max((sdk / "build-tools").iterdir(), key=lambda p: [int(n) for n in p.name.split("-")[0].split(".")])
    platform = max((p for p in (sdk / "platforms").glob("android-*") if p.name[8:].isdigit()), key=lambda p: int(p.name[8:]))
    libraries = ROOT / "native" / "lib" / f"android-{args.abi}"

    build = ROOT / "build" / "android" / args.id
    define, triple = ABIS[args.abi]
    cpp = build / f"cpp-{args.abi}"
    env = {**os.environ, "JAVA_HOME": str(java), "PATH": f"{java / 'bin'}{os.pathsep}{os.environ['PATH']}"}
    # Haxe allows one output folder only: this one takes the place of the one in the hxml.
    build.mkdir(parents=True, exist_ok=True)
    hxml = build / "build.hxml"
    hxml.write_text(re.sub(r"^--?cpp\s.*$", "", args.hxml.read_text(), flags=re.M))
    run("haxe", "--cwd", (args.cwd or args.hxml.parent).resolve(), hxml, "-D", "android", "-D", define,
        "-D", f"HXCPP_ANDROID_PLATFORM={MIN_SDK}", *haxe_args, "-cpp", cpp, env=env)

    apk = build / "apk"
    shutil.rmtree(apk, ignore_errors=True)
    lib = apk / "lib" / args.abi
    lib.mkdir(parents=True)
    # hxcpp names the program after its main class and architecture; everything else there belongs to SDL.
    program = max((p for p in cpp.glob("lib*.so") if not (libraries / p.name).exists()), key=lambda p: p.stat().st_mtime)
    shutil.copy(program, lib / "libmain.so")
    for path in cpp.glob("lib*.so"):
        if (libraries / path.name).exists():
            shutil.copy(path, lib)
    host = next((ndk / "toolchains" / "llvm" / "prebuilt").iterdir())
    needed = subprocess.run([host / "bin" / "llvm-readelf", "-d", lib / "libmain.so"], capture_output=True, text=True, check=True).stdout
    if "libc++_shared.so" in needed:
        shutil.copy(host / "sysroot" / "usr" / "lib" / triple / "libc++_shared.so", lib)

    assets = apk / "assets"
    if args.assets:
        shutil.copytree(args.assets, assets / args.assets.resolve().name)

    manifest, raw, packed = build / "AndroidManifest.xml", build / "raw.apk", build / f"{args.name}.apk"
    manifest.write_text(MANIFEST.format(id=args.id, name=args.name))
    run(tools / "aapt2", "link", "-o", raw, "--manifest", manifest, "-I", platform / "android.jar", "--min-sdk-version", MIN_SDK,
        "--target-sdk-version", platform.name[8:], *(["-A", assets] if args.assets else []))
    run(tools / "d8", "--release", "--min-api", MIN_SDK, "--lib", platform / "android.jar", "--output", apk, libraries / "SDL3.jar", env=env)
    run(java / "bin" / "jar", "--update", "--no-compress", "--file", raw, "-C", apk, "classes.dex", "-C", apk, "lib")
    run(tools / "zipalign", "-f", "-P", "16", "4", raw, packed)
    key = ROOT / "build" / "android" / "debug.keystore"
    if not key.exists():
        run(java / "bin" / "keytool", "-genkeypair", "-keystore", key, "-storepass", "android", "-keypass", "android", "-alias", "debug",
            "-keyalg", "RSA", "-validity", "10000", "-dname", "CN=Debug", stderr=subprocess.DEVNULL)
    run(tools / "apksigner", "sign", "--ks", key, "--ks-pass", "pass:android", packed, env=env)
    print(packed.relative_to(ROOT))
    if args.install:
        adb = shutil.which("adb") or sdk / "platform-tools" / "adb"
        run(adb, "install", "-r", packed)
        run(adb, "shell", "am", "start", "-n", f"{args.id}/org.libsdl.app.SDLActivity")


if __name__ == "__main__":
    main()
