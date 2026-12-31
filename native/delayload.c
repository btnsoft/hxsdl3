/* Linked into every hdll on Windows. hl.exe comes with an SDL3.dll of its own, often an older one, and Windows
   looks there first. This loads the SDL libraries that lie next to the hdll instead. */
#include <windows.h>
#include <delayimp.h>
#include <hl.h>

static FARPROC WINAPI delay_hook(unsigned reason, DelayLoadInfo *info) {
	if (reason == dliNotePreLoadLibrary) {
		HMODULE self = NULL;
		wchar_t path[1024];
		DWORD length;
		GetModuleHandleExW(GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS | GET_MODULE_HANDLE_EX_FLAG_UNCHANGED_REFCOUNT,
			(LPCWSTR)&delay_hook, &self);
		length = GetModuleFileNameW(self, path, 1024);
		while (length > 0 && path[length - 1] != '\\') length--;
		if (length > 0 && length + strlen(info->szDll) < 1024) {
			const char *name = info->szDll;
			do path[length++] = *name; while (*name++);
			return (FARPROC)LoadLibraryExW(path, NULL, LOAD_WITH_ALTERED_SEARCH_PATH);
		}
	}
	if (reason == dliFailLoadLib) hl_fatal1("Failed to load library %s", info->szDll);
	if (reason == dliFailGetProc) hl_fatal1("This SDL library is too old, it has no %s", info->dlp.szProcName);
	return NULL;
}

const PfnDliHook __pfnDliNotifyHook2 = delay_hook;
const PfnDliHook __pfnDliFailureHook2 = delay_hook;
