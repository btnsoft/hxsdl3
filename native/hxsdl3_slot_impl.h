/* Creation and release of slots. Included once, by the glue of the core library, which defines
   HXSDL_ROOT(pointer to closure) and HXSDL_UNROOT(pointer to closure). */
static SDL_SpinLock hxsdl_slot_lock;
static hxsdl_slot *hxsdl_released_slots;

static void hxsdl_slot_free_old(void)
{
	Uint64 now = SDL_GetTicks();
	hxsdl_slot **link;
	SDL_LockSpinlock(&hxsdl_slot_lock);
	link = &hxsdl_released_slots;
	while (*link) {
		hxsdl_slot *slot = *link;
		if (now - slot->released_at > HXSDL_SLOT_KEEP_MS) {
			*link = slot->next;
			SDL_free(slot);
		} else
			link = &slot->next;
	}
	SDL_UnlockSpinlock(&hxsdl_slot_lock);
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
	hxsdl_slot_free_old();
	slot->released_at = SDL_GetTicks();
	SDL_LockSpinlock(&hxsdl_slot_lock);
	slot->next = hxsdl_released_slots;
	hxsdl_released_slots = slot;
	SDL_UnlockSpinlock(&hxsdl_slot_lock);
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
	return slot;
}
