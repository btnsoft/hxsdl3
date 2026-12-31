/* Functions that cannot be bound as they are: macros, C varargs and wchar_t. The generator binds
   `hxshim_X` under the name of X. */
#ifndef HXSDL3_SHIMS_H
#define HXSDL3_SHIMS_H
#include <SDL3/SDL.h>
#include <SDL3/SDL_main.h>

/* Text is passed as an argument, never as the format. */
static inline bool hxshim_SDL_SetError(const char *message) { return SDL_SetError("%s", message ? message : ""); }
static inline void hxshim_SDL_Log(const char *message) { SDL_Log("%s", message); }
static inline void hxshim_SDL_LogTrace(int category, const char *message) { SDL_LogTrace(category, "%s", message); }
static inline void hxshim_SDL_LogVerbose(int category, const char *message) { SDL_LogVerbose(category, "%s", message); }
static inline void hxshim_SDL_LogDebug(int category, const char *message) { SDL_LogDebug(category, "%s", message); }
static inline void hxshim_SDL_LogInfo(int category, const char *message) { SDL_LogInfo(category, "%s", message); }
static inline void hxshim_SDL_LogWarn(int category, const char *message) { SDL_LogWarn(category, "%s", message); }
static inline void hxshim_SDL_LogError(int category, const char *message) { SDL_LogError(category, "%s", message); }
static inline void hxshim_SDL_LogCritical(int category, const char *message) { SDL_LogCritical(category, "%s", message); }
static inline void hxshim_SDL_LogMessage(int category, SDL_LogPriority priority, const char *message) { SDL_LogMessage(category, priority, "%s", message); }
static inline size_t hxshim_SDL_IOprintf(SDL_IOStream *context, const char *text) { return SDL_IOprintf(context, "%s", text); }
static inline bool hxshim_SDL_RenderDebugTextFormat(SDL_Renderer *renderer, float x, float y, const char *text) { return SDL_RenderDebugText(renderer, x, y, text); }

/* A closure cannot be the default function, so NULL brings it back, as in SDL_SetAssertionHandler. */
static inline void hxshim_SDL_SetLogOutputFunction(SDL_LogOutputFunction callback, void *userdata)
{
	SDL_SetLogOutputFunction(callback ? callback : SDL_GetDefaultLogOutputFunction(), userdata);
}

/* Macros in C. */
static inline SDL_Thread *hxshim_SDL_CreateThread(SDL_ThreadFunction fn, const char *name, void *data) { return SDL_CreateThread(fn, name, data); }
static inline SDL_Thread *hxshim_SDL_CreateThreadWithProperties(SDL_ThreadFunction fn, SDL_PropertiesID props, void *data)
{
	SDL_SetPointerProperty(props, SDL_PROP_THREAD_CREATE_ENTRY_FUNCTION_POINTER, (void *)fn);
	SDL_SetPointerProperty(props, SDL_PROP_THREAD_CREATE_USERDATA_POINTER, data);
	return SDL_CreateThreadWithProperties(props);
}
/** Stores a value for this thread. The destructor of the C function is not available. */
static inline bool hxshim_SDL_SetTLS(SDL_TLSID *id, const void *value) { return SDL_SetTLS(id, value, NULL); }
/** Calls the `callback` that a StorageInterface's `enumerate` was given. */
static inline SDL_EnumerationResult hxshim_SDL_CallEnumerateDirectoryCallback(void *callback, void *context, const char *dirname, const char *fname)
{
	return ((SDL_EnumerateDirectoryCallback)callback)(context, dirname, fname);
}

/* wchar_t is 2 bytes on Windows and 4 elsewhere. */
/** Converts a C wide string. */
static inline char *hxshim_SDL_WideToUTF8(const void *wide)
{
	const wchar_t *text = (const wchar_t *)wide;
	if (!text) return NULL;
	return SDL_iconv_string("UTF-8", sizeof(wchar_t) == 2 ? "UTF-16LE" : "UTF-32LE", (const char *)text, (SDL_wcslen(text) + 1) * sizeof(wchar_t));
}
static inline SDL_hid_device *hxshim_SDL_hid_open(unsigned short vendor_id, unsigned short product_id, const char *serial_number)
{
	wchar_t *serial = serial_number ? (wchar_t *)SDL_iconv_string(sizeof(wchar_t) == 2 ? "UTF-16LE" : "UTF-32LE", "UTF-8", serial_number, SDL_strlen(serial_number) + 1) : NULL;
	SDL_hid_device *device = SDL_hid_open(vendor_id, product_id, serial);
	SDL_free(serial);
	return device;
}
#define HXSHIM_READ_WIDE(call) wchar_t text[256]; text[0] = 0; if ((call) < 0) return NULL; text[255] = 0; return hxshim_SDL_WideToUTF8(text);
static inline char *hxshim_SDL_hid_get_manufacturer_string(SDL_hid_device *dev) { HXSHIM_READ_WIDE(SDL_hid_get_manufacturer_string(dev, text, 256)) }
static inline char *hxshim_SDL_hid_get_product_string(SDL_hid_device *dev) { HXSHIM_READ_WIDE(SDL_hid_get_product_string(dev, text, 256)) }
static inline char *hxshim_SDL_hid_get_serial_number_string(SDL_hid_device *dev) { HXSHIM_READ_WIDE(SDL_hid_get_serial_number_string(dev, text, 256)) }
static inline char *hxshim_SDL_hid_get_indexed_string(SDL_hid_device *dev, int string_index) { HXSHIM_READ_WIDE(SDL_hid_get_indexed_string(dev, string_index, text, 256)) }
#endif
