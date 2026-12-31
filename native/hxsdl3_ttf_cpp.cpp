/* The glue for hxcpp. */
#include <SDL3/SDL.h>
#include <SDL3_ttf/SDL_ttf.h>
#include <SDL3_ttf/SDL_textengine.h>
#include "hxsdl3_ttf.h"
#include "hxsdl3_runtime_cpp.h"
#undef HXSDL_NAME
#define HXSDL_NAME(name) hxsdl3_ttf_##name

#include "generated/ttf_layout.inc"
#include "generated/ttf_callbacks_cpp.inc"
#include "generated/ttf_functions.inc"
