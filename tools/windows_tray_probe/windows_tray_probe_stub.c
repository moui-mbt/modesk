#ifdef _WIN32

#ifndef WINVER
#define WINVER 0x0A00
#endif
#ifndef _WIN32_WINNT
#define _WIN32_WINNT 0x0A00
#endif
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <shellapi.h>

#include <stdarg.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <wchar.h>

#include <moonbit.h>

#pragma comment(lib, "shell32.lib")
#pragma comment(lib, "user32.lib")

static const UINT kProbeUid = 91991;
static const UINT kProbeCallbackMessage = WM_APP + 0x71;
static const wchar_t *kProbeTip = L"MoDesk Windows tray diagnostic probe";

typedef struct ModeskWindowSnapshot {
  int32_t total;
  int32_t visible;
  int32_t iconic;
  int32_t hidden_tool;
  HWND first_visible;
  int32_t first_visible_tool;
} ModeskWindowSnapshot;

static BOOL CALLBACK count_probe_process_window(HWND window,
                                                LPARAM parameter) {
  ModeskWindowSnapshot *snapshot = (ModeskWindowSnapshot *)parameter;
  if (snapshot == NULL || window == NULL) {
    return TRUE;
  }
  DWORD window_process = 0;
  GetWindowThreadProcessId(window, &window_process);
  if (window_process != GetCurrentProcessId()) {
    return TRUE;
  }
  BOOL visible = IsWindowVisible(window);
  // GWLP_EXSTYLE is not defined by the Windows SDK headers (only the
  // 32-bit GWL_EXSTYLE = -20 exists); the long-pointer variant uses
  // the same -20 index on both architectures.
  LONG_PTR extended = GetWindowLongPtrW(window, -20);
  snapshot->total += 1;
  if (visible) {
    snapshot->visible += 1;
    if (snapshot->first_visible == NULL) {
      snapshot->first_visible = window;
      snapshot->first_visible_tool = (extended & WS_EX_TOOLWINDOW) != 0;
    }
  }
  if (IsIconic(window)) {
    snapshot->iconic += 1;
  }
  if (!visible && (extended & WS_EX_TOOLWINDOW) != 0) {
    snapshot->hidden_tool += 1;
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

static void append_format(char *buffer, size_t capacity, size_t *length,
                          const char *format, ...) {
  if (*length >= capacity) {
    return;
  }
  va_list arguments;
  va_start(arguments, format);
  int written =
      vsnprintf(buffer + *length, capacity - *length, format, arguments);
  va_end(arguments);
  if (written < 0) {
    buffer[*length] = '\0';
    return;
  }
  size_t available = capacity - *length;
  if ((size_t)written >= available) {
    *length = capacity - 1;
    buffer[*length] = '\0';
  } else {
    *length += (size_t)written;
  }
}

static void snapshot_text(HWND probe_window, char *buffer, size_t capacity) {
  DWORD saved_error = GetLastError();
  DWORD process_id = GetCurrentProcessId();
  DWORD thread_id = GetCurrentThreadId();
  DWORD session_id = 0xffffffffu;
  SetLastError(0);
  BOOL session_result = ProcessIdToSessionId(process_id, &session_id);
  DWORD session_error = GetLastError();
  HWND tray_window = FindWindowW(L"Shell_TrayWnd", NULL);
  HWND shell_window = GetShellWindow();
  HWND foreground_window = GetForegroundWindow();
  ModeskWindowSnapshot snapshot = {0};
  EnumWindows(count_probe_process_window, (LPARAM)&snapshot);
  SetLastError(saved_error);

  char probe_text[32] = {0};
  char tray_text[32] = {0};
  char shell_text[32] = {0};
  char foreground_text[32] = {0};
  char first_visible_text[32] = {0};
  handle_text(probe_window, probe_text, sizeof(probe_text));
  handle_text(tray_window, tray_text, sizeof(tray_text));
  handle_text(shell_window, shell_text, sizeof(shell_text));
  handle_text(foreground_window, foreground_text, sizeof(foreground_text));
  handle_text(snapshot.first_visible, first_visible_text,
              sizeof(first_visible_text));

  size_t length = 0;
  buffer[0] = '\0';
  append_format(buffer, capacity, &length,
                "pid=%lu;tid=%lu;session=%lu;session_probe_result=%s;"
                "session_get_last_error=%lu;probe_hwnd=%s;shell_tray=%s;"
                "shell_window=%s;foreground=%s;process_windows=%ld;"
                "visible_windows=%ld;iconic_windows=%ld;"
                "hidden_tool_windows=%ld;first_visible=%s;"
                "first_visible_tool=%s",
                (unsigned long)process_id, (unsigned long)thread_id,
                (unsigned long)session_id,
                session_result ? "TRUE" : "FALSE",
                (unsigned long)session_error, probe_text, tray_text,
                shell_text, foreground_text, (long)snapshot.total,
                (long)snapshot.visible, (long)snapshot.iconic,
                (long)snapshot.hidden_tool, first_visible_text,
                snapshot.first_visible_tool ? "true" : "false");
}

static NOTIFYICONDATAW probe_notify_data(HWND window, HICON icon) {
  NOTIFYICONDATAW data;
  memset(&data, 0, sizeof(data));
  data.cbSize = sizeof(data);
  data.hWnd = window;
  data.uID = kProbeUid;
  data.uFlags = NIF_MESSAGE | NIF_ICON | NIF_TIP;
#ifdef NIF_SHOWTIP
  data.uFlags |= NIF_SHOWTIP;
#endif
  data.uCallbackMessage = kProbeCallbackMessage;
  data.hIcon = icon;
  size_t capacity = sizeof(data.szTip) / sizeof(data.szTip[0]);
  size_t length = wcslen(kProbeTip);
  if (length >= capacity) {
    length = capacity - 1;
  }
  if (length > 0) {
    memcpy(data.szTip, kProbeTip, length * sizeof(wchar_t));
  }
  data.szTip[length] = L'\0';
  return data;
}

typedef struct ModeskShellCallResult {
  char line[768];
  BOOL success;
  DWORD error;
} ModeskShellCallResult;

static ModeskShellCallResult shell_call(UINT operation, HWND window,
                                        HICON icon, const char *phase,
                                        ULONGLONG probe_start) {
  NOTIFYICONDATAW data = probe_notify_data(window, icon);
  ULONGLONG timestamp = GetTickCount64();
  SetLastError(0);
  BOOL result = Shell_NotifyIconW(operation, &data);
  DWORD error = GetLastError();
  const char *operation_name =
      operation == NIM_ADD ? "NIM_ADD"
      : operation == NIM_MODIFY ? "NIM_MODIFY"
                                : "NIM_DELETE";
  char context[480] = {0};
  snapshot_text(window, context, sizeof(context));

  ModeskShellCallResult call;
  memset(&call, 0, sizeof(call));
  call.success = result;
  call.error = error;
  snprintf(call.line, sizeof(call.line),
           "phase=%s;timestamp_ms=%llu;elapsed_ms=%llu;"
           "operation=%s;shell_notify_result=%s;get_last_error=%lu;"
           "context=%s",
           phase, (unsigned long long)timestamp,
           (unsigned long long)(timestamp - probe_start), operation_name,
           result ? "TRUE" : "FALSE", (unsigned long)error, context);
  return call;
}

static LRESULT CALLBACK probe_window_proc(HWND window, UINT message,
                                          WPARAM wparam, LPARAM lparam) {
  return DefWindowProcW(window, message, wparam, lparam);
}

static int pump_messages(DWORD delay_ms) {
  int dispatched = 0;
  ULONGLONG start = GetTickCount64();
  ULONGLONG deadline = start + (ULONGLONG)delay_ms;
  while (GetTickCount64() < deadline) {
    MSG message = {0};
    while (PeekMessageW(&message, NULL, 0, 0, PM_REMOVE)) {
      TranslateMessage(&message);
      DispatchMessageW(&message);
      dispatched += 1;
    }
    Sleep(10);
  }
  MSG message = {0};
  while (PeekMessageW(&message, NULL, 0, 0, PM_REMOVE)) {
    TranslateMessage(&message);
    DispatchMessageW(&message);
    dispatched += 1;
  }
  return dispatched;
}

MOONBIT_FFI_EXPORT moonbit_bytes_t
modesk_windows_tray_probe_run(int32_t delay_ms) {
  ULONGLONG probe_start = GetTickCount64();
  char report[16384] = {0};
  size_t report_length = 0;
  char context[480] = {0};
  snapshot_text(NULL, context, sizeof(context));
  append_format(report, sizeof(report), &report_length,
                "MODESK_WINDOWS_TRAY_PROBE version=1 platform=windows;"
                "delay_ms=%d;timestamp_ms=%llu;context=%s\n",
                (int)delay_ms, (unsigned long long)probe_start, context);

  HINSTANCE instance = GetModuleHandleW(NULL);
  DWORD process_id = GetCurrentProcessId();
  wchar_t class_name[64] = {0};
  swprintf(class_name, sizeof(class_name) / sizeof(class_name[0]),
           L"MoDesk.TrayDiagProbe.%lu", (unsigned long)process_id);

  WNDCLASSEXW window_class;
  memset(&window_class, 0, sizeof(window_class));
  window_class.cbSize = sizeof(window_class);
  window_class.lpfnWndProc = probe_window_proc;
  window_class.hInstance = instance;
  window_class.lpszClassName = class_name;
  SetLastError(0);
  ATOM atom = RegisterClassExW(&window_class);
  DWORD register_error = GetLastError();
  append_format(report, sizeof(report), &report_length,
                "MODESK_WINDOWS_TRAY_PROBE setup class=%ls",
                class_name);
  if (atom == 0) {
    append_format(report, sizeof(report), &report_length,
                  ";register_class_result=FALSE;get_last_error=%lu;"
                  "setup_ok=false\n",
                  (unsigned long)register_error);
  } else {
    SetLastError(0);
    HWND window = CreateWindowExW(
        WS_EX_TOOLWINDOW, class_name, L"MoDesk tray diagnostic probe",
        WS_POPUP, 0, 0, 0, 0, NULL, NULL, instance, NULL);
    DWORD window_error = GetLastError();
    if (window == NULL) {
      append_format(report, sizeof(report), &report_length,
                    ";register_class_result=TRUE;"
                    "create_window_result=FALSE;get_last_error=%lu;"
                    "setup_ok=false\n",
                    (unsigned long)window_error);
      UnregisterClassW(class_name, instance);
    } else {
      HICON icon = LoadIconW(NULL, MAKEINTRESOURCEW(32512));
      if (icon == NULL) {
        DWORD icon_error = GetLastError();
        char window_text[32] = {0};
        handle_text(window, window_text, sizeof(window_text));
        append_format(report, sizeof(report), &report_length,
                      ";register_class_result=TRUE;create_window_hwnd=%s;"
                      "load_icon_nonzero=false;get_last_error=%lu;"
                      "setup_ok=false\n",
                      window_text, (unsigned long)icon_error);
        DestroyWindow(window);
        UnregisterClassW(class_name, instance);
      } else {
        char window_text[32] = {0};
        handle_text(window, window_text, sizeof(window_text));
        append_format(report, sizeof(report), &report_length,
                      ";register_class_result=TRUE;create_window_hwnd=%s;"
                      "load_icon_nonzero=true;setup_ok=true\n",
                      window_text);
        ModeskShellCallResult early =
            shell_call(NIM_ADD, window, icon, "early", probe_start);
        append_format(report, sizeof(report), &report_length,
                      "MODESK_WINDOWS_TRAY_PROBE %s\n", early.line);

        ULONGLONG pump_start = GetTickCount64();
        int dispatched = pump_messages((DWORD)delay_ms);
        ULONGLONG pump_elapsed = GetTickCount64() - pump_start;
        char pump_context[480] = {0};
        snapshot_text(window, pump_context, sizeof(pump_context));
        append_format(report, sizeof(report), &report_length,
                      "MODESK_WINDOWS_TRAY_PROBE pump delay_ms=%d;"
                      "elapsed_ms=%llu;messages_dispatched=%d;context=%s\n",
                      (int)delay_ms, (unsigned long long)pump_elapsed,
                      dispatched, pump_context);

        ModeskShellCallResult delayed =
            shell_call(early.success ? NIM_MODIFY : NIM_ADD, window, icon,
                       "delayed", probe_start);
        append_format(report, sizeof(report), &report_length,
                      "MODESK_WINDOWS_TRAY_PROBE %s\n", delayed.line);

        if (early.success || delayed.success) {
          ModeskShellCallResult cleanup =
              shell_call(NIM_DELETE, window, icon, "cleanup", probe_start);
          append_format(report, sizeof(report), &report_length,
                        "MODESK_WINDOWS_TRAY_PROBE %s\n", cleanup.line);
        } else {
          append_format(
              report, sizeof(report), &report_length,
              "MODESK_WINDOWS_TRAY_PROBE phase=cleanup;operation=none;"
              "reason=no-add-succeeded\n");
        }
        DestroyWindow(window);
        UnregisterClassW(class_name, instance);
      }
    }
  }

  moonbit_bytes_t bytes =
      moonbit_make_bytes((int32_t)report_length, 0);
  if (report_length > 0) {
    memcpy(bytes, report, report_length);
  }
  return bytes;
}

#else

#include <stdio.h>
#include <stdint.h>
#include <string.h>

#include <moonbit.h>

MOONBIT_FFI_EXPORT moonbit_bytes_t
modesk_windows_tray_probe_run(int32_t delay_ms) {
  char report[256] = {0};
  snprintf(
      report, sizeof(report),
      "MODESK_WINDOWS_TRAY_PROBE version=1 "
      "platform=non-windows-native-build;windows_runtime_observed=false;"
      "delay_ms=%d;reason=compile-stub-does-not-call-shell_notify_icon",
      (int)delay_ms);
  size_t length = strlen(report);
  moonbit_bytes_t bytes = moonbit_make_bytes((int32_t)length, 0);
  if (length > 0) {
    memcpy(bytes, report, length);
  }
  return bytes;
}

#endif
