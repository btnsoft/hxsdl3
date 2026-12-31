/* The glue for HashLink: builds hxsdl3_net.hdll. */
#include <SDL3/SDL.h>
#include <SDL3_net/SDL_net.h>
#define HL_NAME(name) hxsdl3_net_##name
#include "hxsdl3_runtime_hl.h"

#include "generated/net_layout.inc"
#include "generated/net_callbacks_hl.inc"
#include "generated/net_functions.inc"
#include "generated/net_prims.inc"
