/* The glue for HashLink: builds hxsdl3_ttf.hdll. */
#include <SDL3/SDL.h>
#include <SDL3_ttf/SDL_ttf.h>
#include <SDL3_ttf/SDL_textengine.h>
#define HL_NAME(name) hxsdl3_ttf_##name
#include "hxsdl3_runtime_hl.h"

#include "generated/ttf_layout.inc"
#include "generated/ttf_callbacks_hl.inc"
#include "generated/ttf_functions.inc"
#include "generated/ttf_prims.inc"
