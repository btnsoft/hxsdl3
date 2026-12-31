#!/usr/bin/env python3
"""Makes the packs that `haxelib run hxsdl3 install` downloads.

    tools/pack.py [platform...]    zips native/lib/<platform> (all of them when none is given) into build/packs and
                                   writes native/packs.json for all the packs that are there
    tools/pack.py --check          compares build/packs with native/packs.json and changes nothing

The same files always give the same zip."""

import hashlib, json, os, re, struct, sys, zipfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LIB = os.path.join(ROOT, "native", "lib")
PACKS = os.path.join(ROOT, "build", "packs")
MANIFEST = os.path.join(ROOT, "native", "packs.json")

HDLL = ["macos", "linux-x64", "linux-arm64", "windows-x64"]
MOBILE = ["android-arm64-v8a", "android-armeabi-v7a", "android-x86", "android-x86_64", "ios", "tvos"]
PLATFORMS = HDLL + ["windows-arm64", "windows-x86"] + MOBILE


def expected(platform):
	"""What a pack must contain. SDL_shadercross is a development tool and not made for mobile systems. The
	HashLink files are the ones that have glue in native/."""
	system = platform.split("-")[0]
	pattern = {"windows": "{}.dll", "macos": "lib{}.dylib", "linux": "lib{}.so.0", "android": "lib{}.so"}.get(system, "{}.xcframework")
	names = ["SDL3", "SDL3_image", "SDL3_ttf", "SDL3_mixer", "SDL3_net"] + ([] if platform in MOBILE else ["SDL3_shadercross"])
	files = [pattern.format(name) for name in names]
	if platform in HDLL:
		files += [f[:-len("_hl.c")] + ".hdll" for f in sorted(os.listdir(os.path.join(ROOT, "native"))) if f.endswith("_hl.c")]
	return files


def alignment(path):
	"""The smallest alignment of the loaded segments of a 64-bit ELF file."""
	with open(path, "rb") as f:
		data = f.read()
	offset, = struct.unpack_from("<Q", data, 32)
	size, count = struct.unpack_from("<HH", data, 54)
	headers = [struct.unpack_from("<IIQQQQQQ", data, offset + size * i) for i in range(count)]
	return min(h[7] for h in headers if h[0] == 1)


def pack(platform):
	folder = os.path.join(LIB, platform)
	missing = [name for name in expected(platform) if not os.path.exists(os.path.join(folder, name))]
	if missing:
		sys.exit("native/lib/%s has no %s" % (platform, ", ".join(missing)))
	if platform in ("android-arm64-v8a", "android-x86_64"):
		for name in expected(platform):
			if alignment(os.path.join(folder, name)) < 0x4000:
				sys.exit("%s/%s does not load on devices with 16 KB pages, see tools/android_ttf.sh" % (platform, name))
	names = []
	for path, dirs, files in os.walk(folder):
		dirs[:] = [d for d in dirs if not d.startswith(".")]
		names += [os.path.relpath(os.path.join(path, f), folder).replace(os.sep, "/") for f in files if not f.startswith(".")]
	os.makedirs(PACKS, exist_ok=True)
	with zipfile.ZipFile(os.path.join(PACKS, "hxsdl3-%s.zip" % platform), "w", zipfile.ZIP_DEFLATED, compresslevel=9) as out:
		for name in sorted(names):
			info = zipfile.ZipInfo(name, (1980, 1, 1, 0, 0, 0))
			info.compress_type = zipfile.ZIP_DEFLATED
			info.create_system = 3
			info.external_attr = 0o100755 << 16 if re.search(r"\.(dylib|hdll|so(\.\d+)?)$", name) else 0o100644 << 16
			with open(os.path.join(folder, name), "rb") as f:
				out.writestr(info, f.read())


def manifest():
	packs = {}
	for platform in PLATFORMS:
		path = os.path.join(PACKS, "hxsdl3-%s.zip" % platform)
		if os.path.exists(path):
			with open(path, "rb") as f:
				data = f.read()
			packs[platform] = {"file": os.path.basename(path), "size": len(data), "sha256": hashlib.sha256(data).hexdigest()}
	with open(os.path.join(ROOT, "haxelib.json"), encoding="utf-8") as f:
		result = {"release": "v" + json.load(f)["version"], "packs": packs}
	# the workflow run that built the packs: its files are the ones a release publishes
	if os.environ.get("GITHUB_RUN_ID"):
		result["run"] = int(os.environ["GITHUB_RUN_ID"])
	return result


def main():
	args = sys.argv[1:]
	if args == ["--check"]:
		with open(MANIFEST, encoding="utf-8") as f:
			committed = json.load(f)
		found = manifest()
		for platform in PLATFORMS:
			if committed["packs"].get(platform) != found["packs"].get(platform):
				sys.exit("the pack of %s is not the one in native/packs.json" % platform)
		if committed["release"] != found["release"]:
			sys.exit("native/packs.json is for %s, haxelib.json for %s" % (committed["release"], found["release"]))
		return
	if any(a not in PLATFORMS for a in args):
		sys.exit(__doc__ + "\n\nPlatforms: " + ", ".join(PLATFORMS))
	for platform in args or [p for p in PLATFORMS if os.path.isdir(os.path.join(LIB, p))]:
		pack(platform)
	result = manifest()
	with open(MANIFEST, "w", encoding="utf-8", newline="\n") as f:
		f.write(json.dumps(result, indent="\t") + "\n")
	for platform, info in result["packs"].items():
		print("%-20s %6.1f MB" % (platform, info["size"] / 1e6))


if __name__ == "__main__":
	main()
