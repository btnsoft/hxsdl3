# Coverage

Generated from the SDL 3.4.22 headers.

- Functions bound: 966
- Structs: 109
- Enums: 91

## Not bound

### C-only type

`SDL_SetErrorV`, `SDL_IOvprintf`, `SDL_hid_open`, `SDL_hid_get_manufacturer_string`, `SDL_hid_get_product_string`, `SDL_hid_get_serial_number_string`, `SDL_hid_get_indexed_string`, `SDL_LogMessageV`, `SDL_hid_device_info.serial_number`, `SDL_hid_device_info.manufacturer_string`, `SDL_hid_device_info.product_string`

### callback

`SDL_SetPointerPropertyWithCleanup`, `SDL_EnumerateProperties`, `SDL_PutAudioStreamDataNoCopy`, `SDL_SetAudioStreamGetCallback`, `SDL_SetAudioStreamPutCallback`, `SDL_SetAudioPostmixCallback`, `SDL_SetClipboardData`, `SDL_SetWindowHitTest`, `SDL_GL_GetProcAddress`, `SDL_EGL_GetProcAddress`, `SDL_EGL_SetAttributeCallbacks`, `SDL_ShowOpenFileDialog`, `SDL_ShowSaveFileDialog`, `SDL_ShowOpenFolderDialog`, `SDL_ShowFileDialogWithProperties`, `SDL_SetRelativeMouseTransform`, `SDL_SetEventFilter`, `SDL_AddEventWatch`, `SDL_RemoveEventWatch`, `SDL_FilterEvents`, `SDL_EnumerateDirectory`, `SDL_AddHintCallback`, `SDL_RemoveHintCallback`, `SDL_RunOnMainThread`, `SDL_LoadFunction`, `SDL_GetDefaultLogOutputFunction`, `SDL_SetLogOutputFunction`, `SDL_EnumerateStorageDirectory`, `SDL_SetX11EventHook`, `SDL_AddTimer`, `SDL_AddTimerNS`, `SDL_SetTrayEntryCallback`, `SDL_Vulkan_GetVkGetInstanceProcAddr`, `SDL_IOStreamInterface.size`, `SDL_IOStreamInterface.seek`, `SDL_IOStreamInterface.read`, `SDL_IOStreamInterface.write`, `SDL_IOStreamInterface.flush`, `SDL_IOStreamInterface.close`, `SDL_StorageInterface.close`, `SDL_StorageInterface.ready`, `SDL_StorageInterface.enumerate`, `SDL_StorageInterface.info`, `SDL_StorageInterface.read_file`, `SDL_StorageInterface.write_file`, `SDL_StorageInterface.mkdir`, `SDL_StorageInterface.remove`, `SDL_StorageInterface.rename`, `SDL_StorageInterface.copy`, `SDL_StorageInterface.space_remaining`, `SDL_VirtualJoystickDesc.Update`, `SDL_VirtualJoystickDesc.SetPlayerIndex`, `SDL_VirtualJoystickDesc.Rumble`, `SDL_VirtualJoystickDesc.RumbleTriggers`, `SDL_VirtualJoystickDesc.SetLED`, `SDL_VirtualJoystickDesc.SendEffect`, `SDL_VirtualJoystickDesc.SetSensorsEnabled`, `SDL_VirtualJoystickDesc.Cleanup`

### pointer to VkSurfaceKHR

`SDL_Vulkan_CreateSurface`

### variadic

`SDL_SetError`, `SDL_IOprintf`, `SDL_Log`, `SDL_LogTrace`, `SDL_LogVerbose`, `SDL_LogDebug`, `SDL_LogInfo`, `SDL_LogWarn`, `SDL_LogError`, `SDL_LogCritical`, `SDL_LogMessage`, `SDL_RenderDebugTextFormat`

### Whole headers

- `SDL_stdinc.h`: C runtime helpers
- `SDL_atomic.h`: use sys.thread / haxe.atomic
- `SDL_mutex.h`: use sys.thread
- `SDL_thread.h`: use sys.thread
- `SDL_assert.h`: C macros
- `SDL_endian.h`: C macros
- `SDL_bits.h`: C macros
- `SDL_intrin.h`: C macros
- `SDL_main.h`: Haxe owns the entry point
- `SDL_main_impl.h`: Haxe owns the entry point
