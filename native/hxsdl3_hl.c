/* The glue for HashLink: builds hxsdl3.hdll. */
#define SDL_MAIN_HANDLED
#include <SDL3/SDL.h>
#include <SDL3/SDL_main.h>
#include <SDL3/SDL_vulkan.h>
#define HL_NAME(name) hxsdl3_##name
#include "hxsdl3_runtime_hl.h"
#include "hxsdl3_shims.h"

#define HXSDL_ROOT(closure) hl_add_root(closure)
#define HXSDL_UNROOT(closure) hl_remove_root(closure)
#include "hxsdl3_slot_impl.h"

static hxsdl_slot *hxsdl_main_slot;

#include "generated/sdl_layout.inc"
#include "generated/sdl_callbacks_hl.inc"
#include "generated/sdl_functions.inc"
#include "generated/sdl_prims.inc"

HL_PRIM void *HL_NAME(mem_get_ptr)(vbyte *p, int at) { return *(void **)(p + at); }
HL_PRIM void HL_NAME(mem_set_ptr)(vbyte *p, int at, void *v) { *(void **)(p + at) = v; }
HL_PRIM void HL_NAME(keep)(vdynamic *object) { (void)object; }
HL_PRIM void *HL_NAME(slot_create)(int count, int final, bool until_zero) { return hxsdl_slot_create(count, final, until_zero); }
HL_PRIM void HL_NAME(slot_set)(vbyte *slot, int index, vdynamic *closure) { ((hxsdl_slot *)slot)->closures[index] = closure; }
HL_PRIM void HL_NAME(slot_release)(vbyte *slot) { hxsdl_slot_release((hxsdl_slot *)slot); }
HL_PRIM int HL_NAME(slots_alive)(void) { return SDL_GetAtomicInt(&hxsdl_slots_alive); }
DEFINE_PRIM(_BYTES, mem_get_ptr, _BYTES _I32);
DEFINE_PRIM(_VOID, mem_set_ptr, _BYTES _I32 _BYTES);
DEFINE_PRIM(_VOID, keep, _DYN);
DEFINE_PRIM(_BYTES, slot_create, _I32 _I32 _BOOL);
DEFINE_PRIM(_VOID, slot_set, _BYTES _I32 _DYN);
DEFINE_PRIM(_VOID, slot_release, _BYTES);
DEFINE_PRIM(_I32, slots_alive, _NO_ARG);
