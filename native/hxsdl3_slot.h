/* A slot holds the Haxe closures behind one C callback registration. SDL gets the slot as `userdata`.

   Closures may run on SDL's own threads. Before one runs, the thread is registered with the garbage
   collector; if it was inside a call marked as blocking, that is undone for the duration.

   A released slot stays readable for a while, because another thread may just be entering it. */
#ifndef HXSDL3_SLOT_H
#define HXSDL3_SLOT_H
#include <SDL3/SDL.h>

#define HXSDL_SLOT_MAX 16
#define HXSDL_SLOT_KEEP_MS 30000

typedef struct hxsdl_slot {
	void *closures[HXSDL_SLOT_MAX];
	int count;
	Uint32 final;    /* bit i: after closure i ran, the slot is done */
	bool until_zero; /* done when a closure returns 0 */
	SDL_AtomicInt released;
	Uint64 released_at;
	struct hxsdl_slot *next;
	void (*release)(struct hxsdl_slot *slot);
} hxsdl_slot;

/* An address above everything in the current function's frame: the collector scans from there down. */
#ifdef _MSC_VER
#include <intrin.h>
#define HXSDL_STACK_TOP ((void **)_AddressOfReturnAddress() + 5) /* the callee may keep things in its 4 home slots */
#else
#define HXSDL_STACK_TOP ((void **)__builtin_dwarf_cfa())
#endif

static inline bool hxsdl_has(void *slot, int index) { return slot && ((hxsdl_slot *)slot)->closures[index]; }

static inline bool hxsdl_done(hxsdl_slot *slot, int index, bool zero)
{
	return (slot->final & (1u << index)) || (slot->until_zero && zero);
}
#endif
