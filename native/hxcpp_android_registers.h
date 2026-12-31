/* Included before every file of the hxcpp runtime on Android arm64, see Library.xml.

   hxcpp 4.3 finds objects that are only in registers by looking at what setjmp saved. Android's setjmp scrambles
   the registers, so the garbage collector misses such objects and frees them while they are in use. This saves
   them as they are. It is not needed once hxcpp captures the registers itself. */
#if defined(__ANDROID__) && defined(__aarch64__)
#include <setjmp.h>
static inline __attribute__((always_inline)) int hxsdl3_save_registers(void *buffer)
{
	__asm__ volatile(
		"stp x19, x20, [%0]\n\t"
		"stp x21, x22, [%0, #16]\n\t"
		"stp x23, x24, [%0, #32]\n\t"
		"stp x25, x26, [%0, #48]\n\t"
		"stp x27, x28, [%0, #64]\n\t"
		: : "r"(buffer) : "memory");
	return 0;
}
#undef setjmp
#define setjmp(buffer) hxsdl3_save_registers(buffer)
#endif
