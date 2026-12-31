/* The glue for hxcpp. */
#include <SDL3/SDL.h>
#include <SDL3_net/SDL_net.h>
#include "hxsdl3_net.h"
#include "hxsdl3_runtime_cpp.h"
#undef HXSDL_NAME
#define HXSDL_NAME(name) hxsdl3_net_##name

#include "generated/net_layout.inc"
#include "generated/net_callbacks_cpp.inc"
#include "generated/net_functions.inc"
