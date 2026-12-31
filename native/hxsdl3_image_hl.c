/* The glue for HashLink: builds hxsdl3_image.hdll. */
#include <SDL3/SDL.h>
#include <SDL3_image/SDL_image.h>
#define HL_NAME(name) hxsdl3_image_##name
#include "hxsdl3_runtime_hl.h"

#include "generated/image_layout.inc"
#include "generated/image_callbacks_hl.inc"
#include "generated/image_functions.inc"
#include "generated/image_prims.inc"
