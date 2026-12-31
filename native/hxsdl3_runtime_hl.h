/* What the generated glue needs from HashLink. Included by every hxsdl3*_hl.c after it defines HL_NAME. */
#ifndef HXSDL3_RUNTIME_HL_H
#define HXSDL3_RUNTIME_HL_H
#include <hl.h>
#include <stddef.h>
#include <stdio.h>
#include "hxsdl3_slot.h"

#define HXSDL_NAME(name) HL_NAME(name)
#define HXSDL_API HL_PRIM
#ifdef _MSC_VER
#	define HXSDL_ASSERT(test, what) static_assert(test, "SDL layout differs on this platform: " what)
#else
#	define HXSDL_ASSERT(test, what) _Static_assert(test, "SDL layout differs on this platform: " what)
#endif
#define HXSDL_PICK(wide, narrow, x86) (sizeof(void *) == 8 ? (wide) : (narrow))
#define HXSDL_BLOCKING_BEGIN hl_blocking(true);
#define HXSDL_BLOCKING_END hl_blocking(false);

#if defined(_WIN32) && !defined(LIBHL_STATIC)
/* HashLink before 1.16 includes windows.h, where CreateWindow and others are macros. Here hlp_##name is not
   expanded, so the function is exported under its real name. */
#undef DEFINE_PRIM
#define DEFINE_PRIM(t, name, args) EXPORT void *hlp_##name(const char **sign) { *sign = _FUN(t, args); return (void *)&HL_NAME(name); }
#endif

#if HL_VERSION < 0x011000
/* HashLink before 1.16 has this only inside its own program. */
static inline void hl_print_uncaught_exception(vdynamic *exception)
{
	varray *calls = hl_exception_stack();
	uprintf(USTR("Uncaught exception: %s\n"), hl_to_string(exception));
	for (int i = 0; i < calls->size; i++) uprintf(USTR("Called from %s\n"), hl_aptr(calls, uchar *)[i]);
	fflush(stdout);
}
#endif

typedef struct {
	bool registered; /* by us: a thread HashLink does not know */
	int blocked;     /* how often hl_blocking(true) was active */
} hxsdl_scope;

static inline void hxsdl_enter(hxsdl_scope *scope, void *stack_top)
{
	hl_thread_info *thread = hl_get_thread();
	scope->registered = thread == NULL;
	scope->blocked = 0;
	if (!thread)
		hl_register_thread(stack_top);
	else
		while (thread->gc_blocking > 0) { hl_blocking(false); scope->blocked++; }
}

static inline void hxsdl_leave(hxsdl_scope *scope)
{
	while (scope->blocked-- > 0) hl_blocking(true);
	if (scope->registered) hl_unregister_thread();
}

#define HXSDL_ENTER(source, index) \
	hxsdl_slot *slot = source; \
	const int slot_index = index; \
	hxsdl_scope scope; \
	hxsdl_enter(&scope, HXSDL_STACK_TOP); \
	{ \
		vclosure *volatile c = slot ? (vclosure *)slot->closures[slot_index] : NULL; \
		if (c) { \
			hl_trap_ctx trap; \
			vdynamic *exception; \
			hl_trap(trap, exception, failed); \
			{
#define HXSDL_LEAVE(zero) \
			} \
			hl_endtrap(trap); \
			goto finished; \
		failed: \
			hl_print_uncaught_exception(exception); \
		finished:; \
		} \
		if (slot && hxsdl_done(slot, slot_index, zero)) slot->release(slot); \
	} \
	hxsdl_leave(&scope);
#endif
