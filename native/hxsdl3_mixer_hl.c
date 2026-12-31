/* The glue for HashLink: builds hxsdl3_mixer.hdll. */
#include <SDL3/SDL.h>
#include <SDL3_mixer/SDL_mixer.h>
#define HL_NAME(name) hxsdl3_mixer_##name
#include "hxsdl3_runtime_hl.h"

#include "generated/mixer_layout.inc"
#include "generated/mixer_callbacks_hl.inc"
#include "generated/mixer_functions.inc"
#include "generated/mixer_prims.inc"
