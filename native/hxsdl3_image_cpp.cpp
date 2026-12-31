/* The glue for hxcpp. */
#include <SDL3/SDL.h>
#include <SDL3_image/SDL_image.h>
#include "hxsdl3_image.h"
#include "hxsdl3_runtime_cpp.h"
#undef HXSDL_NAME
#define HXSDL_NAME(name) hxsdl3_image_##name

#include "generated/image_layout.inc"
#include "generated/image_callbacks_cpp.inc"
#include "generated/image_functions.inc"
