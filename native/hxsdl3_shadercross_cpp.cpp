/* The glue for hxcpp. */
#include <SDL3/SDL.h>
#include <SDL3_shadercross/SDL_shadercross.h>
#include "hxsdl3_shadercross.h"
#include "hxsdl3_runtime_cpp.h"
#undef HXSDL_NAME
#define HXSDL_NAME(name) hxsdl3_shadercross_##name

#include "generated/shadercross_layout.inc"
#include "generated/shadercross_callbacks_cpp.inc"
#include "generated/shadercross_functions.inc"
