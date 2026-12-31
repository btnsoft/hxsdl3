# Sourced by the build scripts: fetch <name> <folder> gets the pinned source of a library with its submodules.
sources() {
	case $1 in
		SDL3) echo libsdl-org/SDL 4efb4a0d95e8187a77f2574d197e6843e483c5bf ;;
		SDL3_image) echo libsdl-org/SDL_image 9c8724d8d375b5576571ab1da7dd4ae384406308 ;;
		SDL3_ttf) echo libsdl-org/SDL_ttf a1ce3670aec736ecbf0936c43f2f0cc53aa61e5b ;;
		SDL3_mixer) echo libsdl-org/SDL_mixer 53390b72d605efddbd7385e6fcfcef592e9d82c0 ;;
		SDL3_net) echo libsdl-org/SDL_net 1a84a2a6b9663572f77e2eb5348d42845bac0053 ;;
		SDL3_shadercross) echo libsdl-org/SDL_shadercross 45ffcfb83004651755c816c196666d0d7456ee63 ;;
		hashlink) echo HaxeFoundation/hashlink c3f2a1563cf7aa9f4076b0808a7eaf40e18e8f14 ;;
	esac
}

fetch() {
	set -- "$1" "$2" $(sources "$1")
	if [ "$(git -C "$2" rev-parse HEAD 2>/dev/null)" != "$4" ] || [ ! -f "$2/.complete" ]; then
		rm -rf "$2"
		git init -q "$2"
		git -C "$2" fetch -q --depth 1 "https://github.com/$3" "$4"
		git -C "$2" -c advice.detachedHead=false checkout -q FETCH_HEAD
		git -C "$2" submodule --quiet update --init --recursive --depth 1
		touch "$2/.complete"
	fi
}
