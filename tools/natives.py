#!/usr/bin/env python3
"""Fills native/lib/<platform>/ from the official libsdl-org release archives.

    tools/natives.py [platform...]     all platforms below when none is given
    tools/natives.py --check-github    compare the pinned hashes with the ones GitHub reports

Platforms: windows-x64, windows-arm64, windows-x86, and on a Mac only (the .dmg files need hdiutil): macos.
Linux has no official binaries, see tools/linux. SDL_shadercross has no releases, see tools/shadercross.sh.
Versions and SHA-256 hashes are pinned in tools/natives.json. Downloads are kept in build/natives."""

import hashlib, json, os, re, shutil, subprocess, sys, tempfile, urllib.request, zipfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CACHE = os.path.join(ROOT, "build", "natives")
LIB = os.path.join(ROOT, "native", "lib")
with open(os.path.join(ROOT, "tools", "natives.json"), encoding="utf-8") as f:
	MANIFEST = json.load(f)

WINDOWS = ["windows-x64", "windows-arm64", "windows-x86"]


def sha256(path):
	digest = hashlib.sha256()
	with open(path, "rb") as f:
		for block in iter(lambda: f.read(1 << 20), b""):
			digest.update(block)
	return digest.hexdigest()


def fetch(lib, suffix):
	"""Path of the pinned asset that ends with suffix. A file with another hash is never used."""
	info = MANIFEST[lib]
	name, wanted = next((n, h) for n, h in info["assets"].items() if n.endswith(suffix))
	path = os.path.join(CACHE, name)
	if not os.path.exists(path):
		os.makedirs(CACHE, exist_ok=True)
		url = "https://github.com/%s/releases/download/%s/%s" % (info["repo"], info["tag"], name)
		print("download", url)
		with urllib.request.urlopen(url) as response, open(path + ".part", "wb") as out:
			shutil.copyfileobj(response, out)
		os.replace(path + ".part", path)
	found = sha256(path)
	if found != wanted:
		sys.exit("%s: SHA-256 is %s, expected %s. Delete the file to download it again." % (path, found, wanted))
	return path


def read(*path):
	with open(os.path.join(*path), "rb") as f:
		return f.read()


def write(platform, name, data, executable=False):
	"""Names are always made here, never taken from an archive, so nothing can be written elsewhere."""
	path = os.path.join(LIB, platform, name)
	os.makedirs(os.path.dirname(path), exist_ok=True)
	with open(path + ".part", "wb") as f:
		f.write(data)
	os.chmod(path + ".part", 0o755 if executable else 0o644)
	os.replace(path + ".part", path)


def codec_license(lib, name):
	return "licenses/%s.%s.txt" % (lib, name)


def linked_licenses(platform):
	"""The texts of the libraries inside SDL3_ttf, which its archives do not contain."""
	folder = os.path.join(ROOT, "tools", "licenses")
	for name in sorted(os.listdir(folder)):
		write(platform, "licenses/" + name, read(folder, name))


def windows(platform):
	arch = platform.split("-")[1]
	for lib in MANIFEST:
		with zipfile.ZipFile(fetch(lib, "-VC.zip")) as archive:
			for name in archive.namelist():
				match = re.fullmatch(r"[^/]+/lib/%s/(optional/)?([\w.-]+)" % arch, name)
				if match and match[2] in (lib + ".dll", lib + ".lib"):
					write(platform, match[2], archive.read(name))
				elif match and match[1] and match[2].endswith(".dll"):
					write(platform, match[2], archive.read(name))
				elif match and match[1] and match[2].startswith("LICENSE."):
					write(platform, codec_license(lib, match[2].split(".")[1]), archive.read(name))
				elif re.fullmatch(r"[^/]+/LICENSE\.txt", name):
					write(platform, "licenses/%s.txt" % lib, archive.read(name))


class Image:
	"""A mounted .dmg, read-only and not shown in the Finder."""

	def __init__(self, path):
		self.path = path

	def __enter__(self):
		self.dir = tempfile.mkdtemp(prefix="hxsdl3-")
		subprocess.run(["hdiutil", "attach", "-quiet", "-nobrowse", "-readonly", "-mountpoint", self.dir, self.path], check=True)
		return self.dir

	def __exit__(self, *_):
		subprocess.run(["hdiutil", "detach", "-quiet", self.dir], check=True)
		os.rmdir(self.dir)


def frameworks(lib, root):
	"""The library and the optional codec frameworks it links to weakly (the others are not used by it)."""
	yield lib, os.path.join(root, lib + ".xcframework")
	binary = os.path.join(root, lib + ".xcframework", "macos-arm64_x86_64", lib + ".framework", "Versions", "A", lib)
	linked = subprocess.run(["otool", "-L", binary], check=True, capture_output=True, text=True).stdout
	for name in sorted(set(re.findall(r"@rpath/(\w+)\.framework.*, weak\)", linked))):
		yield name, os.path.join(root, "optional", name + ".xcframework")


def macos(platform):
	for lib in MANIFEST:
		with Image(fetch(lib, ".dmg")) as root:
			write(platform, "licenses/%s.txt" % lib, read(root, "LICENSE.txt"))
			for name, source in frameworks(lib, root):
				if name != lib:
					resources = os.path.join(source, "macos-arm64_x86_64", name + ".framework", "Versions", "A", "Resources")
					file = next(n for n in ("LICENSE", "COPYING") if os.path.exists(os.path.join(resources, n)))
					write(platform, codec_license(lib, name), read(resources, file))
				dylib(name, os.path.join(source, "macos-arm64_x86_64", name + ".framework", "Versions", "A", name))


def dylib(name, binary):
	"""A framework binary as a plain lib<name>.dylib that finds its neighbours next to itself.

	One file per library and no links, so that it survives zip files and can be copied next to a program."""
	target = "lib%s.dylib" % name
	write("macos", target, read(binary), executable=True)
	path = os.path.join(LIB, "macos", target)
	linked = subprocess.run(["otool", "-L", path], check=True, capture_output=True, text=True).stdout
	command = ["install_name_tool", "-id", "@rpath/" + target]
	for old, other in sorted(set(re.findall(r"\t(@rpath/(\w+)\.framework\S*)", linked))):
		if other != name:
			command += ["-change", old, "@rpath/lib%s.dylib" % other]
	commands = subprocess.run(["otool", "-l", path], check=True, capture_output=True, text=True).stdout
	for rpath in sorted(set(re.findall(r"cmd LC_RPATH\n.*\n\s+path (\S+)", commands))):
		command += ["-delete_rpath", rpath]
	subprocess.run(command + ["-add_rpath", "@loader_path", path], check=True, stderr=subprocess.DEVNULL)
	subprocess.run(["codesign", "--force", "--sign", "-", path], check=True, stderr=subprocess.DEVNULL)


def check_github():
	ok = True
	for lib, info in MANIFEST.items():
		url = "https://api.github.com/repos/%s/releases/tags/%s" % (info["repo"], info["tag"])
		request = urllib.request.Request(url)
		if os.environ.get("GITHUB_TOKEN"):
			request.add_header("Authorization", "Bearer " + os.environ["GITHUB_TOKEN"])
		with urllib.request.urlopen(request) as response:
			digests = {a["name"]: a.get("digest") for a in json.load(response)["assets"]}
		for name, pinned in info["assets"].items():
			digest = digests.get(name)
			state = "GitHub has no hash" if digest is None else "same" if digest == "sha256:" + pinned else "DIFFERENT"
			ok = ok and state != "DIFFERENT"
			print("%-40s %s" % (name, state))
	return ok


def main():
	args = sys.argv[1:]
	if args == ["--check-github"]:
		sys.exit(0 if check_github() else 1)
	known = WINDOWS + ["macos"]
	for platform in args:
		if platform not in known:
			sys.exit(__doc__)
	mac = sys.platform == "darwin"
	if not mac and "macos" in args:
		sys.exit("macos comes from .dmg files, which can only be read on a Mac.")
	for platform in args or [p for p in known if mac or p != "macos"]:
		(windows if platform in WINDOWS else macos)(platform)
		linked_licenses(platform)
		print("native/lib/" + platform)


if __name__ == "__main__":
	main()
