/* The glue for HashLink: builds hxsdl3_shadercross.hdll. */
#include <SDL3/SDL.h>
#include <SDL3_shadercross/SDL_shadercross.h>
#define HL_NAME(name) hxsdl3_shadercross_##name
#include "hxsdl3_runtime_hl.h"

#include "generated/shadercross_layout.inc"
#include "generated/shadercross_callbacks_hl.inc"
#include "generated/shadercross_functions.inc"
#include "generated/shadercross_prims.inc"
