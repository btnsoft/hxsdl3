/* What the generated glue needs from hxcpp. Included by every hxsdl3*_cpp.cpp. */
#ifndef HXSDL3_RUNTIME_CPP_H
#define HXSDL3_RUNTIME_CPP_H
#include "hxsdl3.h"
#include <hx/Native.h>
#include <stddef.h>
#include "hxsdl3_slot.h"

#define HXSDL_NAME(name) hxsdl3_##name
#define HXSDL_API extern "C"
#define HXSDL_ASSERT(test, what) static_assert(test, "SDL layout differs on this platform: " what)
#define HXSDL_BLOCKING_BEGIN __hxcpp_enter_gc_free_zone();
#define HXSDL_BLOCKING_END __hxcpp_exit_gc_free_zone();

static inline ::Dynamic hxsdl_box(void *p) { return ::Dynamic(::cpp::Pointer<hxsdl_opaque>((hxsdl_opaque *)p)); }
static inline void *hxsdl_unbox(const ::Dynamic &value) { return value.mPtr ? (void *)::cpp::Pointer<hxsdl_opaque>(value).ptr : 0; }

/* Leaves the free zone if this thread is in one, else registers the thread; undone at the end. Like on
   HashLink, the top of the stack is put a little higher, so that the whole frame is scanned. */
struct hxsdl_scope {
	bool was_free;
	hxsdl_scope() : was_free(::hx::TryExitGCFreeZone()) { ::hx::PushTopOfStack((void **)this + 16); }
	~hxsdl_scope() { ::hx::PopTopOfStack(); if (was_free) ::hx::EnterGCFreeZone(); }
};

#define HXSDL_ENTER(source, index) \
	hxsdl_slot *slot = source; \
	const int slot_index = index; \
	hxsdl_scope scope; \
	if (slot && slot->closures[slot_index]) { \
		::Dynamic c((::hx::Object *)slot->closures[slot_index]); \
		try {
#define HXSDL_LEAVE(zero) \
		} catch (::Dynamic error) { \
			SDL_LogError(SDL_LOG_CATEGORY_APPLICATION, "Uncaught exception in a callback: %s", error == null() ? "null" : ((::String)error->toString()).utf8_str()); \
		} \
	} \
	if (slot && hxsdl_done(slot, slot_index, zero)) slot->release(slot);
#endif
