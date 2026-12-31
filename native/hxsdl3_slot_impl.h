/* Creation and release of slots. Included once, by the glue of the core library, which defines
   HXSDL_ROOT(pointer to closure) and HXSDL_UNROOT(pointer to closure). */
static SDL_SpinLock hxsdl_slot_lock;
static SDL_AtomicInt hxsdl_slots_alive; /* created and not released: for the tests */
/* a queue, the oldest first, so that only slots that can go are looked at */
static hxsdl_slot *hxsdl_released_first, *hxsdl_released_last;

/* Queues a released slot and frees the ones that waited long enough. */
static void hxsdl_slot_retire(hxsdl_slot *slot)
{
	hxsdl_slot *old = NULL;
	Uint64 now = SDL_GetTicks();
	SDL_LockSpinlock(&hxsdl_slot_lock);
	slot->released_at = now;
	slot->next = NULL;
	if (hxsdl_released_last) hxsdl_released_last->next = slot;
	else hxsdl_released_first = slot;
	hxsdl_released_last = slot;
	/* The new slot stays, so the queue never gets empty here. Another thread may have queued one with a later time. */
	while (hxsdl_released_first != slot && hxsdl_released_first->released_at + HXSDL_SLOT_KEEP_MS < now) {
		hxsdl_slot *next = hxsdl_released_first->next;
		hxsdl_released_first->next = old;
		old = hxsdl_released_first;
		hxsdl_released_first = next;
	}
	SDL_UnlockSpinlock(&hxsdl_slot_lock);
	while (old) {
		slot = old->next;
		SDL_free(old);
		old = slot;
	}
}

/* The calling thread must be registered with the garbage collector. */
static void hxsdl_slot_release(hxsdl_slot *slot)
{
	int i;
	if (!slot || !SDL_CompareAndSwapAtomicInt(&slot->released, 0, 1)) return;
	for (i = 0; i < slot->count; i++) {
		HXSDL_UNROOT(&slot->closures[i]);
		slot->closures[i] = NULL;
	}
	SDL_AddAtomicInt(&hxsdl_slots_alive, -1);
	hxsdl_slot_retire(slot);
}

static hxsdl_slot *hxsdl_slot_create(int count, int final, bool until_zero)
{
	hxsdl_slot *slot = (hxsdl_slot *)SDL_calloc(1, sizeof(hxsdl_slot));
	int i;
	if (!slot || count > HXSDL_SLOT_MAX) return NULL;
	slot->count = count;
	slot->final = (Uint32)final;
	slot->until_zero = until_zero;
	slot->release = hxsdl_slot_release;
	for (i = 0; i < count; i++) HXSDL_ROOT(&slot->closures[i]);
	SDL_AddAtomicInt(&hxsdl_slots_alive, 1);
	return slot;
}
