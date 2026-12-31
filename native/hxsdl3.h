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

/* Offsets that differ between 64-bit, 32-bit, and 32-bit where 8-byte values are 4-aligned: x86 outside Windows, and
   Visual C++, for which SDL's headers pack structs that way. */
#if defined(__LP64__) || defined(_WIN64) || defined(__aarch64__) || defined(__x86_64__)
#define HXSDL_PICK(wide, narrow, x86) (wide)
#elif defined(_MSC_VER) || (defined(__i386__) && !defined(_WIN32))
#define HXSDL_PICK(wide, narrow, x86) (x86)
#else
#define HXSDL_PICK(wide, narrow, x86) (narrow)
#endif

#define HXSDL_NAME(name) hxsdl3_##name
#define HXSDL_API extern "C"
#include "generated/sdl_functions.h"
#undef HXSDL_API
#undef HXSDL_NAME

extern "C" void *hxsdl3_slot_create(int count, int final, bool until_zero);
void hxsdl3_slot_set(void *slot, int index, ::Dynamic closure);
extern "C" void hxsdl3_slot_release(void *slot);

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

static inline ::cpp::Int64 hxsdl_mem_get_size(void *p, int at) { size_t v; memcpy(&v, (char *)p + at, sizeof(v)); return (::cpp::Int64)v; }
static inline void hxsdl_mem_set_size(void *p, int at, ::cpp::Int64 x) { size_t v = (size_t)x; memcpy((char *)p + at, &v, sizeof(v)); }
static inline ::cpp::Int64 hxsdl_mem_address(void *p) { return (::cpp::Int64)(intptr_t)p; }

/* Makes the compiler hold on to an object until here, so that the collector sees it on the stack. */
#if defined(_MSC_VER)
#include <intrin.h>
static __forceinline void hxsdl_keep_pointer(const void *p) { const void *volatile kept = p; (void)kept; _ReadWriteBarrier(); }
#else
static inline void hxsdl_keep_pointer(const void *p) { __asm__ volatile("" : : "r"(p) : "memory"); }
#endif
static inline void hxsdl_keep(const ::Dynamic &object) { hxsdl_keep_pointer(object.mPtr); }

static inline void *hxsdl_mem_of_array(::Array<unsigned char> a) { return a->length ? (void *)a->Pointer() : 0; }
static inline void *hxsdl_to_utf8(::String s) { return s.raw_ptr() ? (void *)s.utf8_str() : 0; }
static inline ::String hxsdl_from_utf8(void *p) { return p ? ::String::create((const char *)p) : ::String(); }
#endif
