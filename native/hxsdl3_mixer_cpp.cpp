/* The glue for hxcpp. */
#include <SDL3/SDL.h>
#include <SDL3_mixer/SDL_mixer.h>
#include "hxsdl3_mixer.h"
#include "hxsdl3_runtime_cpp.h"
#undef HXSDL_NAME
#define HXSDL_NAME(name) hxsdl3_mixer_##name

#include "generated/mixer_layout.inc"
#include "generated/mixer_callbacks_cpp.inc"
#include "generated/mixer_functions.inc"
