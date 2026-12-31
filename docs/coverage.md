# Coverage

| Library | Functions |
|---|---|
| SDL 3.4.22 | 1138 |
| SDL_net 3.2.0 | 34 |
| SDL_mixer 3.2.6 | 94 |
| SDL_ttf 3.2.2 | 117 |
| SDL_image 3.4.10 | 102 |
| SDL_shadercross 3.0.0 | 15 |

140 structs and 105 enums.

## Not bound

- `SDL_CreateThreadRuntime`: called by CreateThread.
- `SDL_CreateThreadWithPropertiesRuntime`: called by CreateThreadWithProperties.
- `SDL_IOvprintf`: takes a C va_list, use IOprintf.
- `SDL_LogMessageV`: takes a C va_list, use LogMessage.
- `SDL_SetErrorV`: takes a C va_list, use SetError.
- `SDL_SetMemoryFunctions`: the garbage collected runtime cannot serve as SDL's allocator.
- `SDL_main`: the program's own entry point, defined by the application.
- `SDL_stdinc.h`: only memory, random numbers, environment and hashes. The rest is the C library, which Haxe has.
- `SDL_GetMemoryFunctions`, `SDL_GetOriginalMemoryFunctions`: C function pointers that only `SDL_SetMemoryFunctions` can use.
- `SDL_AppInit`, `SDL_AppIterate`, `SDL_AppEvent`, `SDL_AppQuit`: written by the application; pass closures to `EnterAppMainCallbacks`.
- `SDL_endian.h`, `SDL_bits.h`, `SDL_intrin.h`: C macros.
