/* The glue for HashLink: builds hxsdl3.hdll. */
#define SDL_MAIN_HANDLED
#include <SDL3/SDL.h>
#include <SDL3/SDL_main.h>
#include <SDL3/SDL_vulkan.h>
#include <stddef.h>
#define HL_NAME(name) hxsdl3_##name
#include <hl.h>

#define HXSDL_NAME(name) HL_NAME(name)
#define HXSDL_API HL_PRIM
#define HXSDL_ASSERT(test, what) _Static_assert(test, "SDL layout differs on this platform: " what)
#define HXSDL_BLOCKING_BEGIN hl_blocking(true);
#define HXSDL_BLOCKING_END hl_blocking(false);
#include "generated/layout.inc"
#include "generated/functions.inc"
#include "generated/prims.inc"

HL_PRIM void *HL_NAME(mem_get_ptr)(vbyte *p, int at) { return *(void **)(p + at); }
HL_PRIM void HL_NAME(mem_set_ptr)(vbyte *p, int at, void *v) { *(void **)(p + at) = v; }
DEFINE_PRIM(_BYTES, mem_get_ptr, _BYTES _I32);
DEFINE_PRIM(_VOID, mem_set_ptr, _BYTES _I32 _BYTES);
