/* What the generated hxcpp code sees. */
#ifndef HXSDL3_H
#define HXSDL3_H
#ifndef HXCPP_H /* GCC cannot include its precompiled hxcpp.h a second time. */
#include <hxcpp.h>
#endif
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

/* hxcpp compares Pointer<T> array elements with `null` only, which breaks Array.indexOf. */
struct hxsdl_opaque { unsigned char byte; };
inline bool operator==(const ::cpp::Pointer<hxsdl_opaque> &a, const ::cpp::Pointer<hxsdl_opaque> &b) { return a.ptr == b.ptr; }

#define HXSDL_NAME(name) hxsdl_##name
#define HXSDL_API extern "C"
#include "generated/functions.h"
#undef HXSDL_API

static inline void *hxsdl_mem_alloc(int size) { return calloc(1, (size_t)size); }
static inline void hxsdl_mem_free(void *p) { free(p); }
static inline void *hxsdl_mem_add(void *p, int at) { return (char *)p + at; }
static inline void hxsdl_mem_copy(void *to, void *from, int size) { memmove(to, from, (size_t)size); }

#define HXSDL_ACCESS(name, type, haxe) \
	static inline haxe hxsdl_mem_get_##name(void *p, int at) { type v; memcpy(&v, (char *)p + at, sizeof(v)); return (haxe)v; } \
	static inline void hxsdl_mem_set_##name(void *p, int at, haxe x) { type v = (type)x; memcpy((char *)p + at, &v, sizeof(v)); }
HXSDL_ACCESS(u8, uint8_t, int)
HXSDL_ACCESS(u16, uint16_t, int)
HXSDL_ACCESS(i32, int32_t, int)
HXSDL_ACCESS(f32, float, double)
HXSDL_ACCESS(f64, double, double)
HXSDL_ACCESS(ptr, void *, void *)
#undef HXSDL_ACCESS

static inline void *hxsdl_mem_of_array(::Array<unsigned char> a) { return a->length ? (void *)a->Pointer() : 0; }
static inline void *hxsdl_to_utf8(::String s) { return s.raw_ptr() ? (void *)s.utf8_str() : 0; }
static inline ::String hxsdl_from_utf8(void *p) { return p ? ::String::create((const char *)p) : ::String(); }
#endif
