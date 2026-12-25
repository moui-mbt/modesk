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
| Global shortcut | **pass** | Registration `MODESK_RESULT shortcut_register outcome=Registered shortcut=Ctrl+Shift+D` (PID 9052, 16:13–16:16). The owner physically pressed Ctrl+Shift+D twice and closed with X; the instance exited normally (`exited code=0`, launcher task `LastTaskResult: 0`) and flushed stdout contains both events in order: `MODESK_EVENT global_shortcut id=modesk-toggle shortcut=Ctrl+Shift+D` + `MODESK_TRACE window_hide reason=global shortcut Ctrl+Shift+D minimize_queued=true`, then a second `MODESK_EVENT global_shortcut` + `MODESK_TRACE window_show reason=global shortcut Ctrl+Shift+D show_queued=true can_show=true`. Independent observation: UIA before the presses showed `Global shortcut: Registered: Ctrl+Shift+D`, `Window intent: visible`, `iconic=False`, `show/unminimize=true` (16:13:52). The intermediate minimized state was not separately captured (no IsIconic check between the two presses); the pass rests on the flushed log lines plus the pre-cycle UIA state, and the hide/show intents themselves are the app's record of the minimize/show queueing. Earlier physical runs (PID 22220 at 11:47/12:02 and PID 16996 at 13:18) remain partial-only evidence — PID 16996's launcher was killed by its 30-minute `ExecutionTimeLimit` and its logs were never written. | `owner-rerun/owner-rerun4-stdout.txt`, `owner-rerun/owner-rerun4-debug.txt`, `owner-rerun/owner-rerun4-after-seed.txt`, `owner-rerun/owner-rerun4-after-seed-window.png`, `owner-rerun/owner-rerun4-taskinfo.txt`, `app-stdout.txt`, `owner-physical-uia.txt`, `owner-rerun/owner-rerun3-foreground.txt` |
| Clipboard | **pass** (write-back + capture); **JSON persistence failed / schema & restart unverified** | Capture: 11 external tokens in-memory via change events (UIA: `clipboard changed -> history #11: MODESK_CLIPBOARD_NATIVE_KILO_2026-12-25`). Write-back (PID 9052, 16:13–16:16): the worker seeded `MODESK_CLIPBOARD_RERUN4_TOKEN_2026-12-25` (40 chars); the owner physically clicked `Copy back #1` (rect 190,752–1396,812, center 793,782), and the flushed stdout contains `MODESK_TRACE clipboard_write source=history item_chars=40` and `MODESK_RESULT clipboard_write outcome=Success item_chars=40`. Independent session-1 `Get-Clipboard` readback at 16:17:22 returns exactly `MODESK_CLIPBOARD_RERUN4_TOKEN_2026-12-25` (`match_rerun4_token=True`). `Poll clipboard now` only reads (`read_text`), never writes back; only `Copy back #N` buttons write. JSON persistence still fails every time, including this run (`MODESK_RESULT history_persist outcome=Failure code=unavailable message=file write failed`; `history_load` also fails with `file does not exist`); no `history.json` ever created, so schema/order/dedup/limit and restart restore remain unverified. Earlier physical Copy-back runs (PID 22220 `MODESK_RESULT`, PID 16996 `MODESK_CLIPBOARD_RERUN3_TOKEN_2026-12-25`) corroborate the write-back path but had no flushed log lines. | `clipboard-external.txt`, `clipboard-native8.txt`, `uia-modesk.txt`, `owner-physical-uia.txt`, `owner-physical-clipboard-readback.txt`, `owner-rerun/owner-rerun4-stdout.txt`, `owner-rerun/owner-rerun4-debug.txt`, `owner-rerun/owner-rerun4-clip-seed.txt`, `owner-rerun/owner-rerun4-after-seed.txt`, `owner-rerun/owner-rerun4-after-seed-window.png`, `owner-rerun/owner-rerun4-clipboard-readback.txt`, `owner-rerun/owner-rerun3-clipboard-readback.txt`, `app-stdout.txt`, `fsprobe-env-s1.txt` |
| Notification send | **unavailable** | Every capture request fails with the expected action-button rejection: `MODESK_RESULT notification_send outcome=Failure ... Windows toast action buttons are not supported; send without actions`. The `open` action was kept in the request; no toast is shown. | `app-stdout.txt`, `notification.txt`, `uia-shortpath.txt` |
| Toast click/action | **unverified** | No toast existed to click (send is rejected above); no packaged COM activator and no registered AUMID; `notification_events` source is `None` on Windows 0.11.3, so there is no event-delivery path to observe. | `notification.txt`, `app-stdout.txt` |
| Window show/unminimize (#171) | **pass** (drifted from doc) | 0.11.3 ships `WindowControlSource::show()` / `can_show()`; the host publishes show capability. The physical Ctrl+Shift+D cycle on PID 9052 produced both `MODESK_TRACE window_hide ... minimize_queued=true` and `MODESK_TRACE window_show ... show_queued=true can_show=true` in the flushed stdout; UIA before the presses showed `show/unminimize=true`, `Window intent: visible`, `iconic=False`. The intermediate minimized state was not separately captured (no IsIconic check between the two presses). | `owner-rerun/owner-rerun4-stdout.txt`, `owner-rerun/owner-rerun4-after-seed.txt`, `uia-shortpath.txt`, `moon-test-app.txt` |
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
injection.

### Owner physical run (2026-12-25, session 1, PID 22220, started 11:47:26)

The owner physically pressed `Ctrl+Shift+D` (twice) and clicked Copy back.
The owner launched the exe directly (`dist\windows\MoDesk\MoDesk.exe`, bare
command line, no stdout/stderr redirection), so this run has **no log file**:
its `println` output goes to the owner's terminal and is buffered in-memory.
The evidence below is therefore the live UIA dump, screenshots, and
`Get-Clipboard` readback captured at 11:51 while the app was still running,
not a stdout log. No `MODESK_EVENT global_shortcut`, `MODESK_TRACE window_hide`,
or `MODESK_TRACE window_show` log line exists for this run and none is claimed.

Independent observation (`owner-physical-uia.txt`, `owner-physical-window.png`,
`owner-physical-screen.png`):

- The window caption line reads
  `Window control caps: minimize=true maximize=true fullscreen=true · show/unminimize=true · intent: Show intent: show queued`.
  `Show intent: show queued` is only produced by the hidden branch of the
  shortcut toggle (`window_show` queues `WindowControlRequest::Show`), so the
  model had first been hidden by a shortcut press and then shown by a second.
- The window was still up at capture: `iconic=False`, `visible=True`,
  `GetWindowRect` 76,76–1610,1182, `MBWWindowClass`, and `Window intent: visible`.
- The visible event list (newest 5 only) shows clipboard/notification entries;
  the shortcut events scrolled past the 5-entry view, so the intermediate
  minimized state was **not directly observed** by this worker.

Verdict: **partial**. The second physical trigger (show/unminimize restore) is
directly observed via the queued-show intent and the restored visible window;
the first trigger (hide/minimize) is inferred from that state transition but
not independently observed, and no log lines exist for this run. This is not
counted as a full pass.

### Second owner keypress (2026-12-25, session 1, PID 22220, re-checked 12:02)

The owner pressed `Ctrl+Shift+D` again on the same still-running no-log
instance. The worker re-captured the live state at 12:02:34
(`owner-rerun/owner-rerun-state-before.txt`,
`owner-rerun/owner-rerun-before-window.png`,
`owner-rerun/owner-rerun-before-screen.png`). The window is up and not
minimized: `iconic=False`, `visible=True`, `GetWindowRect` 51,51–1074,788,
`MBWWindowClass`, `Window intent: visible`, caption
`intent: Show intent: show queued`. The visible event list now explicitly
contains both transitions:

- `• Ctrl+Shift+D event -> hide intent requested (minimize)`
- `• global shortcut Ctrl+Shift+D -> visible intent requested (show queued or unavailable)`
- `• Ctrl+Shift+D event -> show intent requested`

plus `• history item clicked: MODESK_RESULT` and
`• clipboard writeback succeeded: MODESK_RESULT`, and `Get-Clipboard` still
returns `MODESK_RESULT `. So the hide→show cycle is now visible in the app's
own event log text (the `window_status`/event-list UI), though still without
the underlying `MODESK_TRACE window_hide` / `MODESK_TRACE window_show`
stdout lines for this instance, because it has no redirected log. The
verdict remains **partial** until a redirected-log run captures those lines.

### Redirected-log rerun (2026-12-25, session 1) — first attempt conflicted

To obtain `window_hide`/`window_show` log lines, the worker launched a second
instance with stdout/stderr redirected (PID 9256, 12:02:46, same env:
`MODESK_HISTORY_PATH=...final\history.json`, poll 250 ms, limit 8). While the
original instance (PID 22220) was still running, the second instance reported
`Global shortcut: Conflict: Ctrl+Shift+D already owned` and
`MODESK_RESULT shortcut_register outcome=Conflict shortcut=Ctrl+Shift+D`
(`owner-rerun/owner-rerun-stdout.txt`, `owner-rerun/owner-rerun-state-started.txt`).
Both instances were then closed cleanly via `CloseMainWindow` (exit code 0,
`owner-rerun/owner-rerun-close-both.txt`; the flushed first-attempt log shows
only startup lines). A fresh single-instance redirected run was started immediately afterwards
(PID 19352, 12:03:40) and registered `Registered: Ctrl+Shift+D`, but it
exited on its own at 12:04:04 with code `-1073741819` (0xC0000005) before any
owner input — its flushed stdout is empty
(`owner-rerun/owner-rerun2-debug.txt`, `owner-rerun2-stdout.txt`). A third
single-instance redirected run was started at 12:04:29 (PID 16996) and is
still running at the time of writing; its state at 12:04:40 shows
`Window intent: visible`, `Global shortcut: Registered: Ctrl+Shift+D`,
`History path: ...final\history.json` (`owner-rerun/owner-rerun3-state-started.txt`,
`owner-rerun/owner-rerun3-started-window.png`). **This instance is left running
and waiting on the owner** to physically press `Ctrl+Shift+D` twice and click
a `Copy back #N` button; see "Waiting on the owner" below. (A fresh instance
starts with an empty in-memory history because `history.json` was never
persisted, so the owner should first copy some text in another app to
populate a `Copy back #N` button, or use an existing entry if one appears.)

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
schema/order/dedup/limit checks and restart `history_load` success are still
**unmet** — no `history.json` was ever created, so schema/order/dedup/limit
and restart restore remain unverified. The capture itself (events → in-memory
history with dedup/limit) is proven by UIA and by 13/13 `moon test app` passing.

### Owner physical Copy-back run (2026-12-25, session 1, PID 22220)

The owner physically clicked a Copy back button. The owner run had no stdout
redirection (see Global shortcut above), so there is no
`MODESK_TRACE clipboard_write` / `MODESK_RESULT clipboard_write` log line for
this run and none is claimed. Independent observation instead:

- UIA (`owner-physical-uia.txt`, 11:51:14) shows the history buttons
  `Copy back #1 · MODESK_RESULT` and
  `Copy back #2 · MODESK_CLIPBOARD_SHORTPATH_LIMA_2026-12-25`, with the event
  list showing `• clipboard changed -> history #2: MODESK_RESULT`.
- Independent `Get-Clipboard` readback at 11:51:15
  (`owner-physical-clipboard-readback.txt`) returns exactly
  `MODESK_RESULT` — matching `Copy back #1` verbatim. The write-back therefore
  landed in the system clipboard with the clicked entry's token.
- `owner-physical-window.png` / `owner-physical-screen.png` show the same
  history area and event list at capture time.

Verdict for the Copy-back write-back: **pass** (physical click + independent
`Get-Clipboard` token match). This does **not** change the persistence verdict:
the same UIA dump still shows
`History file: Unavailable: unavailable: file write failed` and
`• history persistence unavailable: unavailable - file write failed`, so the
JSON persistence / schema / restart gap remains open.

### Clarification: `Poll clipboard now` does not write back

The owner initially thought `Poll clipboard now` was the write-back control.
It is not. `Poll clipboard now` sends `PollClipboard`, which calls
`services.clipboard().read_text()` only — it reads the current system
clipboard and captures it into history; it never writes anything to the
clipboard (`app/app.mbt:824-837`, `poll_clipboard`). The real write-back
control is the clipboard-history button labeled
`Copy back #N · <token>` (for example `Copy back #1 · MODESK_RESULT`), which
sends `ClipboardWriteRequested(text)` and calls
`services.clipboard().write_text(text)` (`app/app.mbt:695-730`). Clicking
`Poll clipboard now` can therefore never produce a
`MODESK_RESULT clipboard_write outcome=Success` line; only a `Copy back #N`
click can. The write-back pass above was from a `Copy back #1` click, not
from polling.

## Waiting on the owner (redirected-log rerun, PID 16996)

A single-instance MoDesk with stdout/stderr redirected is running in session 1
(PID 16996, started 12:04:29, logs to be written on clean exit to
`docs/evidence/windows/final/owner-rerun/owner-rerun3-stdout.txt` /
`owner-rerun3-stderr.txt`).

### PID 16996 foreground and Copy back location (13:18–13:19, session 1)

At 13:18:50 the worker confirmed PID 16996 was still running and brought the
window to the foreground with `SetForegroundWindow` only (no keyboard or mouse
simulation). `owner-rerun3-foreground.txt`:

- `hwnd=723276 title=[MoDesk] class=[MBWWindowClass] getRect=True
  rect=101,101,1060,812 iconic=False visible=True`
- `SetForegroundWindow returned True foreground_after=723276`
- Caption: `Window control caps: minimize=true maximize=true fullscreen=true
  · show/unminimize=true · intent: Show intent: show queued`
- The visible event list contains both
  `Ctrl+Shift+D event -> show intent requested` and
  `Ctrl+Shift+D event -> hide intent requested (minimize)` — the owner had
  already pressed `Ctrl+Shift+D` twice on this instance (hide, then show).
  The window was visible and not minimized at capture.
- No `Copy back #N` button existed yet: the fresh instance starts with an
  empty in-memory history (`History file: Unavailable: unavailable: file
  does not exist`; only `Poll clipboard now` at rect 1219,709–1474,769,
  center 1346,739, and the `No clipboard entries yet...` caption).

The worker then seeded the system clipboard from session 1
(`owner-rerun3-clip-seed.txt`, 13:19:00–13:19:03):
`Set-Clipboard 'MODESK_CLIPBOARD_RERUN3_TOKEN_2026-12-25'` with
`Get-Clipboard` readback `match=True`. The clipboard change event captured
it, and `owner-rerun3-after-seed.txt` (13:19:10) shows:

- `Copy back #1 · MODESK_CLIPBOARD_RERUN3_TOKEN_2026-12-25`
  rect=268,777,1474,837 w=1206 h=60 center=871,807
- `Clipboard history` rect=268,718,517,759 center=392,738
- Event: `• clipboard changed -> history #1:
  MODESK_CLIPBOARD_RERUN3_TOKEN_2026-12-25`
- `Poll clipboard now` rect=1219,709,1474,769 center=1346,739 — this is
  **not** the write-back control; it only reads.
- `clipboard_now=[MODESK_CLIPBOARD_RERUN3_TOKEN_2026-12-25]`, window still
  `iconic=False visible=True`, `foreground=723276`, rect 101,101–1060,812.

So the owner can click the wide button at screen center **(871, 807)**
(labeled `Copy back #1 · MODESK_CLIPBOARD_RERUN3_TOKEN_2026-12-25`), then
close the window normally so the buffered stdout/stderr flush to
`owner-rerun3-stdout.txt` / `owner-rerun3-stderr.txt`.

### PID 16996 exit and the missing log flush (verified 15:55, session 1)

The owner did click `Copy back #1` at (871, 807) and closed the window
normally. PID 16996 is gone: a session-1 probe at 15:55:21
(`owner-rerun/owner-rerun3-clipboard-readback.txt`) reports
`pid_16996_running=False`, no `MoDesk` process exists, and the scheduled
task `MoDeskL3OwnerRerun3` shows `LastTaskResult: 267014` (still running
from its 12:04:29 start). **But the expected log files were never
written**: `owner-rerun3-stdout.txt` and `owner-rerun3-stderr.txt` do not
exist, and `owner-rerun3-debug.txt` still ends at `started pid=16996`
(no `exited code=...` line).

Root cause: the launcher task `MoDeskL3OwnerRerun3` was registered with a
**30-minute `ExecutionTimeLimit` (`PT30M`)**, so Task Scheduler killed the
launcher PowerShell at ~12:34:29 — about 44 minutes before the owner's
13:18–13:19 interaction. The launcher's `WaitForExit()` was therefore
never reached; MoDesk.exe survived as an orphan (proven by the 13:18
foreground capture), and when the owner closed the window normally, no
process remained to read the redirected pipes or write the log files.
The exit itself was a normal owner window close, not a force-kill — the
worker never ran `Stop-Process`/`taskkill` against PID 16996 — but the
exit code is unrecorded because the launcher was already dead. The
`ReadToEndAsync` pipes are gone with the launcher; the MoonBit stdout
buffered in the MoDesk process was discarded on process exit and is
unrecoverable. Consequently **no** `MODESK_EVENT global_shortcut`,
`MODESK_TRACE window_hide`, `MODESK_TRACE window_show`,
`MODESK_TRACE clipboard_write`, or `MODESK_RESULT clipboard_write` line
exists for this run, and none is claimed — the verdicts below stay as
they were, on UIA/screenshot/readback evidence only.

Independent `Get-Clipboard` readback after exit (session 1,
15:55:21, `owner-rerun3-clipboard-readback.txt`):

```
pid_16996_running=False
get-clipboard=[MODESK_CLIPBOARD_RERUN3_TOKEN_2026-12-25]
match_rerun3_token=True
```

The clipboard value equals the `Copy back #1` token verbatim, which is
consistent with the owner's physical click having written it back (the
token was seeded by the worker at 13:19:00 and re-written by the click;
the readback at 15:55 confirms the final system-clipboard state, not
the moment of the click, and no log line corroborates the write). The
Global shortcut verdict stays **partial** (hide+show observed via UIA
intents only, no log lines, intermediate minimize not directly
observed); the Clipboard write-back verdict rests on the physical
click plus independent `Get-Clipboard` token match. JSON persistence
remains **failed/unverified**.

### Redirected-log rerun 4 (PID 9052, 16:13–16:16) — log lines captured

The rerun3 failure was a launcher problem, not an app problem, so one
more round was run with the fix: the scheduled task
`MoDeskL3OwnerRerun4` was registered with the default settings
(`ExecutionTimeLimit` PT0S — no limit, verified in
`owner-rerun/owner-rerun4-taskinfo.txt`), stdout/stderr redirected
through `ReadToEndAsync` as before, same env
(`MODESK_HISTORY_PATH=...final\history.json`, poll 250 ms, limit 8).
No other MoDesk instance was running, so the hotkey registered cleanly
(`Registered: Ctrl+Shift+D`).

At 16:13:40 the worker seeded `MODESK_CLIPBOARD_RERUN4_TOKEN_2026-12-25`
(40 chars, `match=True`) and foregrounded the window
(`SetForegroundWindow` only; hwnd 788576, title `MoDesk`,
`MBWWindowClass`, rect 101,101–768,634, `iconic=False`). UIA
(`owner-rerun4-after-seed.txt`) showed `Copy back #1 ·
MODESK_CLIPBOARD_RERUN4_TOKEN_2026-12-25` at rect 190,752–1396,812,
center (793, 782), and `Poll clipboard now` at rect 1141,684–1396,744,
center (1268, 714). The owner then physically pressed Ctrl+Shift+D
twice, clicked `Copy back #1` at (793, 782), and closed the window
with X. The launcher flushed at 16:16:58:

```
start 2026-12-25T16:13:28.6785836+08:00
started pid=9052
exited code=0
logs flushed 2026-12-25T16:16:58.4404482+08:00
```

(`owner-rerun4-debug.txt`; the launcher task itself reports
`LastTaskResult: 0`.) Flushed `owner-rerun4-stdout.txt` (stderr is
5 bytes, i.e. just a BOM) contains, in order:

```
MODESK_RESULT shortcut_register outcome=Registered shortcut=Ctrl+Shift+D
MODESK_EVENT clipboard_read changed=true sequence=1 item_chars=40 history_count=1
MODESK_RESULT history_persist outcome=Failure code=unavailable message=file write failed
MODESK_EVENT global_shortcut id=modesk-toggle shortcut=Ctrl+Shift+D
MODESK_TRACE window_hide reason=global shortcut Ctrl+Shift+D minimize_queued=true
MODESK_EVENT global_shortcut id=modesk-toggle shortcut=Ctrl+Shift+D
MODESK_TRACE window_show reason=global shortcut Ctrl+Shift+D show_queued=true can_show=true
MODESK_TRACE clipboard_write source=history item_chars=40
MODESK_RESULT clipboard_write outcome=Success item_chars=40
```

Independent session-1 `Get-Clipboard` readback at 16:17:22
(`owner-rerun4-clipboard-readback.txt`):

```
pid_9052_running=False
get-clipboard=[MODESK_CLIPBOARD_RERUN4_TOKEN_2026-12-25]
match_rerun4_token=True
```

Verdicts: **Global shortcut — pass** (both `window_hide` and
`window_show` log lines plus pre-cycle UIA state; the intermediate
minimized state was not separately captured between the two presses,
and that limitation is recorded rather than papered over);
**Clipboard write-back — pass** (`clipboard_write` log line plus
independent `Get-Clipboard` token match); **Window show/unminimize
(#171) — pass** on the same lines. JSON persistence remains
**failed/unverified** — `history_persist` failed in this run too and
no `history.json` was created.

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
  stub. Unit tests assert the queued request. The owner run additionally
  showed `intent: Show intent: show queued` with the window restored visible
  after a physical Ctrl+Shift+D pair (see Global shortcut; intermediate
  minimize not independently observed).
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
2. ~~Redirected-log capture of `window_hide`/`window_show`/`clipboard_write`
   log lines~~ — **resolved by rerun 4 (PID 9052)**: with an unlimited
   (`ExecutionTimeLimit` PT0S) launcher, the owner pressed Ctrl+Shift+D
   twice, clicked `Copy back #1`, and closed normally; the flushed
   `owner-rerun4-stdout.txt` contains both `window_hide` and
   `window_show` lines plus `clipboard_write` / `MODESK_RESULT
   clipboard_write outcome=Success`, with exit code 0. The PID 16996
   attempt had failed because its launcher task's 30-minute
   `ExecutionTimeLimit` killed the redirector at ~12:34:29, before the
   owner's 13:18+ interaction.
3. History persistence `file write failed` inside the MoDesk process while the
   identical write succeeds standalone — MoUI Windows file-service finding.
4. Toast send with action buttons / COM activator / AUMID registration /
   notification event source — MoUI Windows platform-channel gaps.
5. Windows timer FFI parameter-order bug — MoUI Windows host.

No MoUI files were modified, no MoUI PR was opened, and no scripted or
simulated input was used as L3 evidence.
