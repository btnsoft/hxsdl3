/* The glue for HashLink: builds hxsdl3.hdll. */
#define SDL_MAIN_HANDLED
#include <SDL3/SDL.h>
#include <SDL3/SDL_main.h>
#include <SDL3/SDL_vulkan.h>
#include <stddef.h>
#define HL_NAME(name) hxsdl3_##name
#include <hl.h>

#define HXSDL_NAME(name) hxsdl3_##name
#define HXSDL_API HL_PRIM
#define HXSDL_ASSERT(test, what) _Static_assert(test, "SDL layout differs on this platform: " what)
#define HXSDL_BLOCKING_BEGIN hl_blocking(true);
#define HXSDL_BLOCKING_END hl_blocking(false);
#ifndef LIBHL_STATIC
/* HashLink before 1.16 includes windows.h, where CreateWindow is a macro. Here `name` is never expanded. */
#undef DEFINE_PRIM
#define DEFINE_PRIM(t, name, args) \
	EXPORT void *hlp_##name(const char **sign) { *sign = _FUN(t, args); return (void *)&hxsdl3_##name; }
#endif
#include "generated/layout.inc"
#include "generated/functions.inc"
#include "generated/prims.inc"

HL_PRIM void *HL_NAME(mem_get_ptr)(vbyte *p, int at) { return *(void **)(p + at); }
HL_PRIM void HL_NAME(mem_set_ptr)(vbyte *p, int at, void *v) { *(void **)(p + at) = v; }
DEFINE_PRIM(_BYTES, mem_get_ptr, _BYTES _I32);
DEFINE_PRIM(_VOID, mem_set_ptr, _BYTES _I32 _BYTES);
