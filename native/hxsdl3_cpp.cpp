/* The glue for hxcpp. */
#define SDL_MAIN_HANDLED
#include <SDL3/SDL.h>
#include <SDL3/SDL_main.h>
#include <SDL3/SDL_vulkan.h>
#include "hxsdl3_runtime_cpp.h"
#include "hxsdl3_shims.h"

#define HXSDL_ROOT(closure) ::hx::GCAddRoot((::hx::Object **)(closure))
#define HXSDL_UNROOT(closure) ::hx::GCRemoveRoot((::hx::Object **)(closure))
#include "hxsdl3_slot_impl.h"

static hxsdl_slot *hxsdl_main_slot;

#include "generated/sdl_layout.inc"
#include "generated/sdl_callbacks_cpp.inc"
#include "generated/sdl_functions.inc"

extern "C" void *hxsdl3_slot_create(int count, int final, bool until_zero) { return hxsdl_slot_create(count, final, until_zero); }
void hxsdl3_slot_set(void *slot, int index, ::Dynamic closure) { ((hxsdl_slot *)slot)->closures[index] = closure.mPtr; }
extern "C" void hxsdl3_slot_release(void *slot) { hxsdl_slot_release((hxsdl_slot *)slot); }
extern "C" int hxsdl3_slots_alive() { return SDL_GetAtomicInt(&hxsdl_slots_alive); }
