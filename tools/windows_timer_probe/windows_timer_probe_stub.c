#ifdef _WIN32

#define WIN32_LEAN_AND_MEAN
#include <windows.h>

#include <stdint.h>

#include <moonbit.h>

static volatile LONG g_public_ticks = 0;
static volatile LONG g_raw_ticks = 0;

MOONBIT_FFI_EXPORT int32_t modesk_timer_probe_is_windows(void) {
  return 1;
}

MOONBIT_FFI_EXPORT void modesk_timer_probe_mark_public_tick(void) {
  InterlockedIncrement(&g_public_ticks);
}

MOONBIT_FFI_EXPORT void modesk_timer_probe_mark_raw_tick(void) {
  InterlockedIncrement(&g_raw_ticks);
}

MOONBIT_FFI_EXPORT int32_t modesk_timer_probe_public_ticks(void) {
  return (int32_t)InterlockedCompareExchange(&g_public_ticks, 0, 0);
}

MOONBIT_FFI_EXPORT int32_t modesk_timer_probe_raw_ticks(void) {
  return (int32_t)InterlockedCompareExchange(&g_raw_ticks, 0, 0);
}

MOONBIT_FFI_EXPORT void modesk_timer_probe_reset_public_ticks(void) {
  InterlockedExchange(&g_public_ticks, 0);
}

MOONBIT_FFI_EXPORT void modesk_timer_probe_reset_raw_ticks(void) {
  InterlockedExchange(&g_raw_ticks, 0);
}

#else

#include <stdint.h>

#include <moonbit.h>

MOONBIT_FFI_EXPORT int32_t modesk_timer_probe_is_windows(void) {
  return 0;
}

MOONBIT_FFI_EXPORT void modesk_timer_probe_mark_public_tick(void) {}

MOONBIT_FFI_EXPORT void modesk_timer_probe_mark_raw_tick(void) {}

MOONBIT_FFI_EXPORT int32_t modesk_timer_probe_public_ticks(void) {
  return 0;
}

MOONBIT_FFI_EXPORT int32_t modesk_timer_probe_raw_ticks(void) {
  return 0;
}

MOONBIT_FFI_EXPORT void modesk_timer_probe_reset_public_ticks(void) {}

MOONBIT_FFI_EXPORT void modesk_timer_probe_reset_raw_ticks(void) {}

#endif
