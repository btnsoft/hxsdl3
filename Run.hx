import haxe.Json;
import haxe.io.Bytes;
import haxe.io.Path;
import sys.FileSystem;
import sys.io.File;
import sys.io.Process;

using StringTools;

/** The program behind `haxelib run hxsdl3`. haxelib finds it here and starts it in the folder of the library. **/
class Run {
	static final USAGE = "haxelib run hxsdl3 install [platform...]
    Downloads the SDL libraries and HashLink files into native/lib/<platform>, for this computer when no
    platform is given. HXSDL3_PACKS can name another folder or URL that has the packs.

haxelib run hxsdl3 copy <folder> [image|ttf|mixer|net|shadercross...] [--platform <platform>]
    Copies what a program needs next to it: SDL3, the given libraries (all when none is given), their
    HashLink files and licenses.

Platforms: ";

	/** Files that belong to a library but do not have its name. **/
	static final PARTS = [
		"image" => ["avif", "aom", "dav1d", "jxl", "png", "png16", "tiff", "webp", "webpdemux", "webpmux"],
		"ttf" => [],
		"mixer" => ["gme", "ogg", "opus", "opusfile", "wavpack", "xmp"],
		"net" => [],
		"shadercross" => ["spirv-cross-c-shared", "dxcompiler", "dxil"]
	];

	static function main() {
		final args = Sys.args();
		// haxelib adds the folder where it was called
		final caller = Sys.getEnv("HAXELIB_RUN") == "1" ? args.pop() : Sys.getCwd();
		try {
			switch args.shift() {
				case "install": install(caller, args);
				case "copy" if (args.length > 0): copy(caller, args);
				case _:
					Sys.println(USAGE + list(packs().packs.keys()));
					Sys.exit(1);
			}
		} catch (e:String) {
			Sys.stderr().writeString('hxsdl3: $e\n');
			Sys.exit(1);
		}
	}

	static function packs():{release:String, packs:haxe.DynamicAccess<{file:String, size:Int, sha256:String}>}
		return Json.parse(File.getContent("native/packs.json"));

	static function list(names:Array<String>):String {
		names.sort(Reflect.compare);
		return names.join(", ");
	}

	static function host() {
		final system = Sys.systemName();
		if (system == "Mac")
			return "macos";
		final arch = if (system == "Windows")
			// Haxe is an x64 program. On arm64 Windows says AMD64 to it, and only the identifier names the processor.
			~/\barm/i.match(Sys.getEnv("PROCESSOR_IDENTIFIER") ?? "") ? "arm64" : Sys.getEnv("PROCESSOR_ARCHITEW6432") ?? Sys.getEnv("PROCESSOR_ARCHITECTURE") ?? "";
		else
			output("uname", ["-m"]);
		return (system == "Windows" ? "windows-" : "linux-") + switch arch.toLowerCase() {
			case "x86_64" | "amd64": "x64";
			case "aarch64" | "arm64": "arm64";
			case other: other;
		};
	}

	static function output(command:String, args:Array<String>):Null<String> {
		final process = try new Process(command, args) catch (_) return null;
		final text = process.stdout.readAll().toString();
		final code = process.exitCode();
		process.close();
		return code == 0 ? text.trim() : null;
	}

	// install

	static function install(caller:String, platforms:Array<String>) {
		final manifest = packs();
		final source = Sys.getEnv("HXSDL3_PACKS") ?? 'https://github.com/btnsoft/hxsdl3/releases/download/${manifest.release}';
		final folder = !isUrl(source) && !Path.isAbsolute(source) ? Path.join([caller, source]) : source;
		if (platforms.length == 0)
			platforms.push(host());
		for (platform in platforms) {
			final pack = manifest.packs[platform];
			if (pack == null)
				throw 'there is no pack for "$platform". There are: ${list(manifest.packs.keys())}';
			final file = 'native/lib/.${pack.file}';
			FileSystem.createDirectory("native/lib");
			try {
				fetch(folder, pack.file, file, manifest.release);
				final size = FileSystem.stat(file).size;
				final hash = sha256(file);
				if (size != pack.size || hash != pack.sha256)
					throw '${pack.file} is not the file that native/packs.json describes:\n  expected ${pack.sha256}, ${pack.size} bytes\n  found    $hash, $size bytes';
				final count = extract(file, 'native/lib/$platform');
				Sys.println('$platform: $count files in ${FileSystem.fullPath('native/lib/$platform')}');
			} catch (e:String) {
				if (FileSystem.exists(file))
					FileSystem.deleteFile(file);
				throw e;
			}
			FileSystem.deleteFile(file);
		}
	}

	static function isUrl(source:String):Bool
		return ~/^[a-z]+:\/\//i.match(source);

	static function fetch(source:String, name:String, target:String, release:String) {
		if (!isUrl(source)) {
			final path = Path.join([source, name]);
			if (!FileSystem.exists(path))
				throw 'there is no $path';
			return File.copy(path, target);
		}
		final url = '$source/$name';
		Sys.println(url);
		// curl comes with macOS and Windows, and follows the redirects of GitHub
		final process = try new Process("curl", ["-sSL", "--fail", "-o", target, "-w", "%{http_code}", url]) catch (_) null;
		final status = process == null ? "" : process.stdout.readAll().toString().trim();
		final error = process == null ? "curl was not found" : process.stderr.readAll().toString().trim();
		final code = process == null ? 1 : process.exitCode();
		if (code != 0)
			throw if (status == "404")
				'$url does not exist. The release $release may not be published yet.\n'
				+ "Set HXSDL3_PACKS to a folder with the packs, or fill native/lib yourself, see docs/natives.md.";
			else
				'could not download $url: $error\nDownload it yourself and set HXSDL3_PACKS to its folder.';
	}

	/** The tools of the system, because hashing tens of megabytes in a Haxe script takes minutes. **/
	static function sha256(path:String):String {
		final text = if (Sys.systemName() == "Windows")
			output("certutil", ["-hashfile", path.replace("/", "\\"), "SHA256"]);
		else
			output("sha256sum", [path]) ?? output("shasum", ["-a", "256", path]);
		final hash = ~/\b[0-9a-f]{64}\b/i;
		return text != null && hash.match(text) ? hash.matched(0).toLowerCase() : haxe.crypto.Sha256.make(File.getBytes(path)).toHex();
	}

	static function extract(file:String, folder:String):Int {
		final input = File.read(file);
		final entries = haxe.zip.Reader.readZip(input);
		input.close();
		for (entry in entries)
			if (!~/^[\w.+-]+(\/[\w.+-]+)*$/.match(entry.fileName) || entry.fileName.split("/").contains(".."))
				throw 'unexpected name in $file: ${entry.fileName}';
		for (entry in entries) {
			final path = '$folder/${entry.fileName}';
			FileSystem.createDirectory(Path.directory(path));
			replace(path, haxe.zip.Reader.unzip(entry));
		}
		return entries.length;
	}

	/** A new file and not new contents: macOS kills programs whose signed library was overwritten. **/
	static function replace(path:String, data:Bytes) {
		if (FileSystem.exists(path))
			FileSystem.deleteFile(path);
		File.saveBytes(path, data);
	}

	// copy

	static function copy(caller:String, args:Array<String>) {
		var platform = host();
		final at = args.indexOf("--platform");
		if (at >= 0) {
			platform = args[at + 1];
			args.splice(at, 2);
		}
		final target = Path.isAbsolute(args[0]) ? args[0] : Path.join([caller, args[0]]);
		final libraries = args.length > 1 ? args.slice(1) : [for (name in PARTS.keys()) name];
		for (name in libraries)
			if (!PARTS.exists(name))
				throw 'unknown library "$name". There are: ${list([for (name in PARTS.keys()) name])}';
		final folder = 'native/lib/$platform';
		if (!FileSystem.exists(folder))
			throw 'there is no $folder. Run "haxelib run hxsdl3 install $platform" first.';

		final names = ["SDL3", "hxsdl3"];
		for (name in libraries)
			for (prefix in ["SDL3_", "hxsdl3_"])
				names.push(prefix + name);
		final parts = [for (name in libraries) for (part in PARTS[name]) part];
		final files = FileSystem.readDirectory(folder);
		final found = new Map<String, String>();
		for (file in files) {
			// libname.so.0, name-0.dll, libname.dylib, name.hdll. A .so next to a .so.0 is only for the linker.
			final name = ~/^(?:lib)?(.+?)(?:-\d+)?\.(?:dll|dylib|hdll|so|so\.\d+)$/;
			if (!name.match(file) || (file.endsWith(".so") && files.filter(f -> f.startsWith('$file.')).length > 0))
				continue;
			if (names.contains(name.matched(1)) || parts.contains(name.matched(1)))
				found[file] = name.matched(1);
		}
		// Not every platform has HashLink files, and without a list the libraries that are there are enough.
		final there = [for (name in found) name];
		final asked = args.length > 1 ? names : ["SDL3"];
		final missing = [for (name in asked) if (!there.contains(name) && (name.startsWith("SDL3") || there.contains("hxsdl3"))) name];
		if (missing.length > 0)
			throw '$folder has no ${list(missing)}. Run "haxelib run hxsdl3 install $platform" first.';
		FileSystem.createDirectory(target);
		for (file in found.keys())
			replace('$target/$file', File.getBytes('$folder/$file'));
		if (FileSystem.exists('$folder/licenses')) {
			FileSystem.createDirectory('$target/licenses');
			for (file in FileSystem.readDirectory('$folder/licenses'))
				if (names.contains(file.split(".")[0]))
					replace('$target/licenses/$file', File.getBytes('$folder/licenses/$file'));
		}
		Sys.println('${there.length} files of $platform in ${FileSystem.fullPath(target)}');
	}
}
