#ifdef _WIN32

#ifndef WINVER
#define WINVER 0x0A00
#endif
#ifndef _WIN32_WINNT
#define _WIN32_WINNT 0x0A00
#endif
#define WIN32_LEAN_AND_MEAN
#include <windows.h>

#include <stdint.h>
#include <stdio.h>
#include <string.h>

#include <moonbit.h>

#pragma comment(lib, "user32.lib")

typedef struct ModeskWindowStats {
  int32_t total;
  int32_t visible;
  int32_t iconic;
  int32_t hidden_tool;
  HWND first_visible;
  int32_t first_visible_tool;
} ModeskWindowStats;

static BOOL CALLBACK count_current_process_window(HWND window,
                                                  LPARAM parameter) {
  ModeskWindowStats *stats = (ModeskWindowStats *)parameter;
  if (stats == NULL || window == NULL) {
    return TRUE;
  }
  DWORD process_id = 0;
  GetWindowThreadProcessId(window, &process_id);
  if (process_id != GetCurrentProcessId()) {
    return TRUE;
  }
  stats->total += 1;
  BOOL visible = IsWindowVisible(window);
  // GWLP_EXSTYLE is not defined by the Windows SDK headers (only the
  // 32-bit GWL_EXSTYLE = -20 exists); the long-pointer variant uses
  // the same -20 index on both architectures.
  LONG_PTR extended = GetWindowLongPtrW(window, -20);
  if (visible) {
    stats->visible += 1;
    if (stats->first_visible == NULL) {
      stats->first_visible = window;
      stats->first_visible_tool = (extended & WS_EX_TOOLWINDOW) != 0;
    }
  }
  if (IsIconic(window)) {
    stats->iconic += 1;
  }
  if (!visible && (extended & WS_EX_TOOLWINDOW) != 0) {
    stats->hidden_tool += 1;
  }
  return TRUE;
}

static void handle_text(HWND window, char *buffer, size_t capacity) {
  if (window == NULL) {
    snprintf(buffer, capacity, "0x0");
    return;
  }
  snprintf(buffer, capacity, "0x%llx",
           (unsigned long long)(uintptr_t)window);
}

static moonbit_bytes_t bytes_from_string(const char *value) {
  size_t length = strlen(value);
  int32_t size = (int32_t)length;
  moonbit_bytes_t bytes = moonbit_make_bytes(size, 0);
  if (size > 0) {
    memcpy(bytes, value, length);
  }
  return bytes;
}

MOONBIT_FFI_EXPORT double
modesk_windows_diag_monotonic_ms(void) {
  return (double)GetTickCount64();
}

MOONBIT_FFI_EXPORT moonbit_bytes_t
modesk_windows_diag_context(void) {
  DWORD saved_error = GetLastError();
  DWORD process_id = GetCurrentProcessId();
  DWORD thread_id = GetCurrentThreadId();
  DWORD session_id = 0xffffffffu;
  ProcessIdToSessionId(process_id, &session_id);
  HWND tray_window = FindWindowW(L"Shell_TrayWnd", NULL);
  HWND shell_window = GetShellWindow();
  HWND foreground_window = GetForegroundWindow();
  HWINSTA window_station = GetProcessWindowStation();
  HDESK thread_desktop = GetThreadDesktop(thread_id);
  ModeskWindowStats stats = {0};
  EnumWindows(count_current_process_window, (LPARAM)&stats);
  SetLastError(saved_error);

  char tray_text[32] = {0};
  char shell_text[32] = {0};
  char foreground_text[32] = {0};
  char first_visible_text[32] = {0};
  handle_text(tray_window, tray_text, sizeof(tray_text));
  handle_text(shell_window, shell_text, sizeof(shell_text));
  handle_text(foreground_window, foreground_text, sizeof(foreground_text));
  handle_text(stats.first_visible, first_visible_text,
              sizeof(first_visible_text));

  char summary[640] = {0};
  snprintf(
      summary, sizeof(summary),
      "platform=windows;pid=%lu;tid=%lu;session=%lu;"
      "windows=%ld;visible=%ld;iconic=%ld;hidden_tool=%ld;"
      "shell_tray=%s;shell_window=%s;foreground=%s;"
      "window_station_nonzero=%s;thread_desktop_nonzero=%s;"
      "first_visible=%s;first_visible_tool=%s",
      (unsigned long)process_id, (unsigned long)thread_id,
      (unsigned long)session_id, (long)stats.total, (long)stats.visible,
      (long)stats.iconic, (long)stats.hidden_tool, tray_text, shell_text,
      foreground_text, window_station != NULL ? "true" : "false",
      thread_desktop != NULL ? "true" : "false", first_visible_text,
      stats.first_visible_tool ? "true" : "false");
  return bytes_from_string(summary);
}

#else

#include <stdint.h>
#include <string.h>

#include <moonbit.h>

static moonbit_bytes_t bytes_from_string(const char *value) {
  size_t length = strlen(value);
  int32_t size = (int32_t)length;
  moonbit_bytes_t bytes = moonbit_make_bytes(size, 0);
  if (size > 0) {
    memcpy(bytes, value, length);
  }
  return bytes;
}

MOONBIT_FFI_EXPORT double
modesk_windows_diag_monotonic_ms(void) {
  return 0.0;
}

MOONBIT_FFI_EXPORT moonbit_bytes_t
modesk_windows_diag_context(void) {
  return bytes_from_string(
      "platform=non-windows-native-build;"
      "windows_runtime_observed=false;context=compile-stub");
}

#endif
