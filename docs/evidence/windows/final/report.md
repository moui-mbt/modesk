# MoDesk Windows L3 real-machine report

Host: **LAPTOP-9MQ4MLTN** (HUAWEI KLVL-WXX9, Windows 11 Pro 10.0.26300, build 26300,
physical machine, user `chuang`). All GUI evidence was captured in **session 1**
(interactive console) via scheduled tasks; the agent shell itself runs in session 0.
Baseline commit `a9690a074b866d3eeca1c6b4b3b8c27e35d32d0c`, branch
`wzzc-dev/modesk-windows-l3`. Dependency pinned to **MoUI 0.11.3**
(`wzzc-dev/moui@0.11.3`, `moui_skia_renderer@0.11.3`, `moui_web_renderer@0.11.3`).
Packaged exe: `dist/windows/MoDesk/MoDesk.exe`, 13,498,368 bytes,
SHA-256 `4b4d180add0cee94adb5986435eae43e07be6878b935297dba656ec99b8e54fc`.
App identity / Windows AUMID: `dev.moui.modesk`. Launch used
`MODESK_HISTORY_PATH`, `MODESK_CLIPBOARD_POLL_MS=250`, `MODESK_HISTORY_LIMIT=8`.
Final run: PID 22540, clean exit code 0 via window close at 11:17:36+08:00
(no force-kill; stdout/stderr only flush on clean exit). Earlier run: PID 6836.

The handoff doc was written against MoUI `ea3fd50` / 0.11.2. Two of its stated
limits no longer hold on 0.11.3 and were verified live instead of assumed
(see "Version drift" below). The Windows entrypoint was added
(`moui.project.json` now lists `web`, `windows`, `linux`), `windows_skia/main.mbt`
is an explicit composition root, and the app now subscribes to the #172
`ClipboardChangeEventSource` (shared between `app_environment` and the program)
with the timer poll retained as fallback.

## Verdicts

| Capability | Windows real-machine result | Method / independent observation | Evidence |
| --- | --- | --- | --- |
| Tray | **unavailable** | `tray.set` fails at runtime: `MODESK_RESULT tray_set outcome=Failure code=platform-error message=Windows tray item could not be created`. UIA found 0 `ToolbarWindow32` elements (no tray icon discoverable); no icon to click, so physical menu/Open/Quit could not be attempted. | `app-stdout.txt`, `uia-modesk.txt`, `uia-shortpath.txt`, `uia-tray.txt`, `screen-live-1106.png` |
| Global shortcut | **partial** | Registration independently verified: `MODESK_RESULT shortcut_register outcome=Registered shortcut=Ctrl+Shift+D` (UIA: `Registered: Ctrl+Shift+D`). No physical keypress was performed by this worker (no physical input path; scripted/`SendInput` input was not substituted), so hide/show behaviour is unverified. | `app-stdout.txt`, `uia-shortpath.txt` |
| Clipboard | **partial** | 11 external tokens captured in-memory via clipboard change events (UIA event log: `clipboard changed -> history #11: MODESK_CLIPBOARD_NATIVE_KILO_2026-12-25`; `Copy back #1/#2/#3` buttons present). JSON persistence fails every time: `MODESK_RESULT history_persist outcome=Failure ... file write failed`; no `history.json` was ever created. Copy-back click (physical) not attempted. | `clipboard-external.txt`, `clipboard-native8.txt`, `clipboard-shortpath.txt`, `uia-modesk.txt`, `app-stdout.txt`, `fsprobe-env-s1.txt` |
| Notification send | **unavailable** | Every capture request fails with the expected action-button rejection: `MODESK_RESULT notification_send outcome=Failure ... Windows toast action buttons are not supported; send without actions`. The `open` action was kept in the request; no toast is shown. | `app-stdout.txt`, `notification.txt`, `uia-shortpath.txt` |
| Toast click/action | **unverified** | No toast existed to click (send is rejected above); no packaged COM activator and no registered AUMID; `notification_events` source is `None` on Windows 0.11.3, so there is no event-delivery path to observe. | `notification.txt`, `app-stdout.txt` |
| Window show/unminimize (#171) | **partial** (drifted from doc) | 0.11.3 ships `WindowControlSource::show()` / `can_show()`; the host publishes show capability. UIA: `show/unminimize=true`; unit tests assert `WindowControlRequest::Show` is queued. No physical minimize/restore cycle was performed, so the live hide→show path is unproven. | `uia-shortpath.txt`, `moon-test-app.txt` |
| Timer poll (#172 fallback) | **unavailable** (MoUI Windows timer bug) | The 0.11.3 Windows timer host has an FFI parameter-order mismatch (call site passes interval in `xmm1`, trampoline in `rcx`; C stub reads `xmm0`/`rdx` and returns NULL), so the native handle is 0 and the timer never ticks. Clipboard capture therefore depends on the #172 change events, which work. | `timer-probe.txt`, `probe-build.txt` |

## Tray

`tray.set` is issued during `new_program` and fails synchronously:

```
MODESK_RESULT tray_set outcome=Failure code=platform-error message=Windows tray item could not be created
```

This is a runtime failure of the Windows tray host in MoUI 0.11.3, not merely
UIA invisibility: no tray icon exists to click. A UIA probe of session 1 found
1 top-level MoDesk window (`MBWWindowClass`) and **0 `ToolbarWindow32`** elements
(`uia-tray.txt`). Because there is no icon, the doc's physical steps (open menu,
`MenuOpened`, Open, Quit, independent exit confirmation) could not be attempted
and are recorded as blocked by this failure, not as passed. The `tray=true`
event-source line only means a tray event source was installed; it does not mean
an icon was created.

## Global shortcut

Registration is verified by two independent observations (app stdout and UIA):

```
MODESK_RESULT shortcut_register outcome=Registered shortcut=Ctrl+Shift+D
```

UIA also shows `Global shortcut: Registered: Ctrl+Shift+D`. The doc requires a
physical `Ctrl+Shift+D` keypress to count as L3; this worker has no physical
input path and did not use `SendInput`, UIA invoke, or any scripted key
injection. The hide/show cycle is therefore **unverified**, not passed. A human
operator with the packaged exe can perform this in one step; the show path in
0.11.3 is expected to queue `WindowControlRequest::Show` (see version drift).

## Clipboard

External tokens were written from a second session-1 process and read back with
`Get-Clipboard` (match=True for all):

- ALPHA–ECHO and FOXTROT–JULIET via `Set-Clipboard` (`clipboard-external.txt`).
- `MODESK_CLIPBOARD_NATIVE_KILO_2026-12-25` via native `OpenClipboard` /
  `SetClipboardData(CF_UNICODETEXT)` (`clipboard-native8.txt`).
- `MODESK_CLIPBOARD_SHORTPATH_LIMA_2026-12-25` via `Set-Clipboard`
  (`clipboard-shortpath.txt`).

The app captured all 11 through the #172 clipboard change events:
`clipboard_events=true`, event log `clipboard changed -> history #11:
MODESK_CLIPBOARD_NATIVE_KILO_2026-12-25`, and `Copy back #1/#2/#3` buttons with
the exact token strings in the live window (`uia-modesk.txt`, `uia-shortpath.txt`).

Persistence fails on every capture, including a clean-exit run:

```
MODESK_RESULT history_persist outcome=Failure code=unavailable message=file write failed
MODESK_RESULT history_load outcome=Failure code=unavailable message=file does not exist
```

No `history.json` was created in either run (long path under
`docs/evidence/windows/final/` or short path `C:\Users\chuang\modesk-hist-test.json`).
This was investigated rather than assumed:

- The service chain was traced end-to-end in the 0.11.3 dependency:
  `AppServices::files().write_text` → `HostServicesAdapter::service_task`
  (synchronous dispatch) → `HostServiceBridge::dispatch` (`TextFile` gated by
  `file_access=true`) → `DesktopHostServices` → `dispatch_text_file` →
  `@fs.write_bytes_to_file(path, @utf8.encode(text, bom=false))`, which catches
  any error and returns `Unavailable("file write failed")`.
- A standalone MoonBit probe using the **same** `moonbitlang/x@0.5.6`,
  **same** env-var path, **same** backslash path, **same** 77-byte history JSON,
  in session 1, wrote the file successfully (`fsprobe-env-s1.txt`).
- The packaged exe exports the 0.5.6 `moonbitlang_x_fs_*` symbols (verified with
  `dumpbin /exports`); the prebuilt 0.5.10 cache is not linked into this exe.
- Path separator, permissions, directory writability, content, session, and
  effect-task cancellation were each ruled out.

So the write failure is specific to the MoDesk process / Windows host context
in MoUI 0.11.3, and is recorded as a MoUI Windows file-service finding (do not
modify `wzzc-dev/MoUI` from this task). Consequences: the JSON
schema/order/dedup/limit checks, restart `history_load` success, and the
physical Copy-back write-back (`clipboard-readback.txt`) could not be completed
and are **unmet**, not passed. The capture itself (events → in-memory history
with dedup/limit) is proven by UIA and by 13/13 `moon test app` passing.

## Notifications

Every clipboard capture requests a notification with an `open` action and gets
the documented explicit rejection:

```
MODESK_TRACE notification_request id=modesk-clipboard-1 reason=clipboard-changed action=open
MODESK_RESULT notification_send outcome=Failure id=modesk-clipboard-1 code=unavailable message=Windows toast action buttons are not supported; send without actions
```

The action was deliberately kept in the request; removing it to fake a send was
not done. Toast click/action activation is **unverified**: no toast is shown,
there is no packaged COM activator, the AUMID is not registered, and the
`notification_events` source is `None` on Windows 0.11.3. See `notification.txt`.

## Version drift (doc: MoUI `ea3fd50` / 0.11.2; tested: 0.11.3)

- **#171 show/unminimize — fixed.** `WindowControlSource::show()` /
  `can_show()` exist; the Windows host publishes `show=true`
  (`windows_window_control_capabilities()`). Live UIA: `show/unminimize=true`;
  the app now queues `WindowControlRequest::Show` on tray Open, shortcut
  second press, and notification open, instead of the doc's `MODESK_LIMIT`
  stub. Unit tests assert the queued request. Physical hide→show was not
  performed (see global shortcut).
- **#172 clipboard change events — working.** `AddClipboardFormatListener`
  installs in session 1; `clipboard_events=true`; 11 captures observed via UIA.
  This is the primary capture path now; the timer poll is fallback only.
- **Timer — new MoUI Windows bug found in 0.11.3 (not in the doc).** The
  `win32_timer_host.c` stub and the generated call disagree on argument order,
  so `moui_windows_timer_start` always returns NULL and `TimerSource` never
  ticks (direct probe: `handle=0`, 0 ticks in 3 s; native
  `CreateTimerQueueTimer` fired normally in the same probe harness).
  `timer_available` in the UI reports `true` from `Some(timer)`, which is
  misleading. Recorded here and in `timer-probe.txt`; not fixed in `wzzc-dev/MoUI`.
- **Toast action buttons — still rejected** in 0.11.3
  (`windows_platform_channel.mbt`: "Windows toast action buttons are not
  supported; send without actions"), and no notification event source exists
  on Windows. Tray creation also fails at runtime in 0.11.3 (above).

## Builds and tests

- `moon check --target native` → exit 0 (`moon-check.txt`).
- `moon test app --target native` → **13 passed, 0 failed** (`moon-test-app.txt`).
- `moon build windows_skia --target native` → exit 0 (`moon-build-windows_skia.txt`).
- `moui package windows . --debug --no-build --name MoDesk --json` →
  `ok: true`, `dist/windows/MoDesk` (`moui-package-windows.txt`).
- Whole-workspace `moon test --target native` fails on the **Linux** backend
  (`linux_atspi_host.c` C2055 under MSVC `/std:c11`) — a dependency compile
  issue unrelated to the Windows entrypoint, so verification was scoped to
  `moon test app` and `moon build windows_skia` as recorded in `moon-test.txt`.

## What remains open (needs a human / MoUI-side fix)

1. Tray icon creation (`Windows tray item could not be created`) — MoUI Windows
   host. Until it works, tray menu L3 cannot be attempted.
2. Physical `Ctrl+Shift+D` hide/show cycle and physical Copy-back click with
   independent `Get-Clipboard` readback — needs a human at the keyboard/mouse.
3. History persistence `file write failed` inside the MoDesk process while the
   identical write succeeds standalone — MoUI Windows file-service finding.
4. Toast send with action buttons / COM activator / AUMID registration /
   notification event source — MoUI Windows platform-channel gaps.
5. Windows timer FFI parameter-order bug — MoUI Windows host.

No MoUI files were modified, no MoUI PR was opened, and no scripted or
simulated input was used as L3 evidence.
