/* The glue for hxcpp. */
#define SDL_MAIN_HANDLED
#include <SDL3/SDL.h>
#include <SDL3/SDL_main.h>
#include <SDL3/SDL_vulkan.h>
#include <stddef.h>
#include "hxsdl3.h"

#define HXSDL_API extern "C"
#define HXSDL_ASSERT(test, what) static_assert(test, "SDL layout differs on this platform: " what)
#define HXSDL_BLOCKING_BEGIN __hxcpp_enter_gc_free_zone();
#define HXSDL_BLOCKING_END __hxcpp_exit_gc_free_zone();
#include "generated/layout.inc"
#include "generated/functions.inc"
