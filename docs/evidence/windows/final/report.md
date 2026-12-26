# MoDesk Windows L3 real-machine report

Host: **LAPTOP-9MQ4MLTN** (HUAWEI KLVL-WXX9, Windows 11 Pro 10.0.26300, build
26300, physical machine, user `chuang`). GUI evidence was captured in **session
1** (interactive console) via scheduled tasks; the agent shell itself runs in
session 0. PR baseline is `a9690a074b866d3eeca1c6b4b3b8c27e35d32d0c`, branch
`wzzc-dev/modesk-windows-l3`, pinned to **MoUI 0.11.3**
(`wzzc-dev/moui@0.11.3`, `moui_skia_renderer@0.11.3`,
`moui_web_renderer@0.11.3`).

Packaged evidence-build exe: `dist/windows/MoDesk/MoDesk.exe`, 13,498,368
bytes, SHA-256
`4b4d180add0cee94adb5986435eae43e07be6878b935297dba656ec99b8e54fc`.
`environment.txt` records `AppIdentity` configuration `dev.moui.modesk`.
That is configuration evidence, not proof that the AUMID is registered or that
a packaged COM activator exists. `moui-package-windows.txt` records
`manifest validation skipped (validator script not found)`.

The Windows entrypoint is present in `moui.project.json` (`web`, `windows`,
`linux`), with `windows_skia/main.mbt` as an explicit composition root. This
follow-up commit wires the hosted MoUI 0.11.3 `QuitIntentSource` and makes
clipboard polling a real fallback guarded against stale poll completions, and
adds a minimal actionless notification fallback after the exact Windows
action-button rejection message. A later diagnostic-prep commit adds an opt-in
early/delayed tray diagnostic, standalone Windows tray/timer probes, and
`docs/windows-l3-verification-runbook.md`. Those changes were first validated
by Linux compile/logic tests only. This round then executed the runbook on
the physical machine at head `76d41a2` (appended on top of
`2aa1d84c4f97`, which fixed the `GWLP_EXSTYLE`/`WINVER` C-stub build
failures). The runbook sections 0–2.1, 3.1 and 4 were completed with
automatic evidence; the owner-physical sections 2.2–2.5 and 3 were **not**
performed — the owner did not act after repeated pings from 20:15 to 22:06
(~2 hours), so those items are recorded as **Unverified** below. The app was
closed only with `CloseMainWindow` (exit code 0); no process was killed and
no input was synthesized.

## Verdicts

| Capability | Windows real-machine result | Automated evidence and observation boundary | Evidence |
| --- | --- | --- | --- |
| Tray | **diagnostic round: early and delayed `tray_set` both `Success` (automatic); physical menu/overflow Unverified** | This round (PID 20924, `MODESK_TRAY_DIAGNOSTIC=1`) the flushed stdout shows `MODESK_RESULT tray_set outcome=Success` at runtime-init and `MODESK_RESULT tray_set_delayed outcome=Success` after first presented frame +1200 ms, reusing the same `modesk-tray` id. The independent `tools/windows_tray_probe` records early `NIM_ADD` TRUE/`get_last_error=0`, delayed `NIM_MODIFY` TRUE, cleanup `NIM_DELETE` TRUE in session 1. This reverses the earlier-run `tray_set` Failure for this build/diagnostic path; the earlier failure is preserved in prior evidence. The owner did not physically expand the overflow or open the Open/Quit menu this round, so physical tray interaction remains Unverified. | `tray-diagnostic-app-stdout.txt`, `tray-quit-evidence.txt`, `tray-diagnostic-probe.txt`, `tray-diagnostic-app-state2.txt`; prior: owner report 2026-12-25, `uia-tray.txt` |
| Global shortcut | **partial (prior round); this round Unverified** | `shortcut_register outcome=Registered shortcut=Ctrl+Shift+D`; owner physical Ctrl+Shift+D presses in rerun 4 produced `MODESK_EVENT global_shortcut` and queued `window_hide` / `window_show` logs. There is no independent intermediate minimized/iconic state capture, so this is not a pass. This diagnostic round the owner did not press Ctrl+Shift+D; the flushed stdout contains no `MODESK_EVENT global_shortcut`, `window_hide`, or `window_show` lines. | `owner-rerun/owner-rerun4-stdout.txt`, `owner-rerun/owner-rerun4-after-seed.txt`, `owner-physical-uia.txt`, `uia-shortpath.txt`; this round: `tray-diagnostic-app-stdout.txt`, `tray-diagnostic-probe-state.txt` |
| Clipboard history capture | **pass** | 11 external clipboard changes were captured in memory through the #172 change events; the event log reaches `history #11: MODESK_CLIPBOARD_NATIVE_KILO_2026-12-25`, and raw probes preserve FOXTROT–JULIET, KILO, LIMA and `MODESK_RESULT`. Do not infer the names of every one of the 11 tokens where raw evidence does not preserve them. | `clipboard-external.txt`, `clipboard-native8.txt`, `clipboard-shortpath.txt`, `uia-modesk.txt`, `uia-shortpath.txt`, `owner-physical-uia.txt` |
| Clipboard write-back | **partial / unverified independent witness (prior round); this round Unverified** | `MODESK_TRACE clipboard_write` and `MODESK_RESULT clipboard_write outcome=Success` show the command path succeeding on the owner click in rerun 4. The later independent `Get-Clipboard` readback returns the same token that the worker preselected (`MODESK_CLIPBOARD_RERUN4_TOKEN_2026-12-25`; earlier `MODESK_RESULT`), and the write moment was not independently observed. This cannot prove the clipboard value was actually rewritten from a different prior value. This diagnostic round the before-readback was independent (`matches_baseline=True`) with `#2` Target ready, but the owner did not click `Copy back #2`; the flushed stdout has no `clipboard_write` lines and no after-readback exists. | `owner-rerun/owner-rerun4-stdout.txt`, `owner-rerun/owner-rerun4-clip-seed.txt`, `owner-rerun/owner-rerun4-clipboard-readback.txt`, `owner-physical-clipboard-readback.txt`, `owner-rerun/owner-rerun3-clipboard-readback.txt`; this round: `clipboard-readback-before.txt`, `clipboard-seed.txt`, `tray-diagnostic-app-stdout.txt` |
| Clipboard JSON persistence | **pass (diagnostic round)** | This round the flushed stdout logs `history_persist outcome=Success` for items 1→8 (dedup repeat capped at limit 8); the independent JSON inspect shows `schema_version=1`, 8 entries newest-first, `#1` Baseline, `#2` Target, `PERSIST_03` unique at `#3`, `duplicate_count=0`. Restart with the same `MODESK_HISTORY_PATH` logs `history_load outcome=Success items=8` and exits 0. The earlier `file write failed` failure is preserved in prior evidence; this round's build wrote the file successfully, so the earlier failure is no longer reproduced. | `tray-diagnostic-app-stdout.txt`, `clipboard-persistence-inspect.txt`, `clipboard-history.json`, `clipboard-persistence-restart.txt`, `clipboard-persistence-restart-exit.txt`; prior failure: `app-stdout.txt`, `owner-rerun/owner-rerun4-stdout.txt`, `fsprobe-env-s1.txt` |
| Notification send | **action-request Failure preserved; actionless fallback Success (automatic, this round); physical toast Unverified** | This round the flushed stdout records, 12 times, `notification_request action=open` → `notification_send outcome=Failure ... Windows toast action buttons are not supported; send without actions` → `notification_action_fallback actions=none` → `notification_fallback outcome=Success`. The original action-request Failure is preserved; the retry fired only on the exact rejection message. The owner did not physically observe any toast, and `notification_events=false` in init means no event-delivery path was observed. | `tray-diagnostic-app-stdout.txt`, `notification-physical-observation.txt`; prior: `app-stdout.txt`, `owner-rerun/owner-rerun4-stdout.txt`, `notification.txt`, `uia-shortpath.txt` |
| Toast click / action | **unverified** | There was no owner-observed toast to click. Raw evidence has no independent packaged COM activator or registered-AUMID probe; `environment.txt` records only AppIdentity configuration and package validation was skipped. The runtime init line records `notification_events=false`, so no event-delivery path was observed. This round's actionless fallback `Success` is automatic log evidence only and does not prove display or click/action delivery. | `notification.txt`, `environment.txt`, `moui-package-windows.txt`, `app-stdout.txt`, `notification-physical-observation.txt`, `tray-diagnostic-app-stdout.txt` |
| Window hide/show (#171) | **partial (prior round); this round Unverified** | The physical shortcut cycle in rerun 4 produced queued logs (`minimize_queued=true`, `show_queued=true can_show=true`), and pre-cycle UIA records `show/unminimize=true`, `iconic=False`, `visible=True`. No independent capture of the intermediate iconic state or the restored iconic state exists between/after the presses, so this is not a pass. This diagnostic round the owner did not press Ctrl+Shift+D; independent probes at 20:27–22:06 all show the main window `visible=True iconic=False`. | `owner-rerun/owner-rerun4-stdout.txt`, `owner-rerun/owner-rerun4-after-seed.txt`, `owner-physical-uia.txt`, `uia-shortpath.txt`; this round: `tray-diagnostic-probe-state.txt`, `tray-diagnostic-app-stdout.txt` |
| Timer poll fallback (#172) | **reproduced on Windows this round (automatic)** | Raw mode: `start_handle_nonzero=true` (handle 2440028526048), `result_ticks=0` over 3015 ms, `cancel_called=false` (`nonzero-handle-zero-ticks-skipped-dereference`). Public mode: `cleanup_returned_some=true`, `result_ticks=0`, `post_cancel_ticks=0` over 3016 ms. Both exit 0 in session 1. `cleanup_returned_some` only means the adapter returned a cleanup closure, not that a native timer started. No Windows env switch forces events-unavailable, so the MoDesk timer fallback path remains unvalidated on Windows (Linux fake tests only). MoUI source was not changed. | `timer-probe.txt`, `timer-probe-raw.txt`, `timer-probe-public.txt`; prior: `timer-probe.txt` (old), `probe-build.txt` |
| Quit intent | **host-drain marker observed via CloseMainWindow (automatic); physical tray Quit Unverified** | This round the app was closed only with `CloseMainWindow` (True), exited code 0, and the flushed stdout ends with `MODESK_DIAG host_run_returned` (context pid=20924, session=1). No `MODESK_EVENT tray`, `MODESK_TRACE tray_quit`, or `MODESK_RESULT tray_quit` lines exist because the owner never clicked tray Quit. Host drain through the tray menu is therefore Unverified; the `host_run_returned` line proves the async pump returned on this graceful close, not the tray Quit path. | `tray-diagnostic-app-exit.txt`, `tray-diagnostic-app-debug.txt`, `tray-quit-evidence.txt`, `tray-diagnostic-app-stdout.txt`; `app/app.mbt`, `app/app_test.mbt`, `windows_skia/main.mbt` |
| Model-visible intent | **partial representation** | `Model.visible` records the app's hide/show intent after queueing a window request; it does not represent the actual OS iconic/restored state. Keep the existing semantics and treat actual state as an independent Windows capture requirement. | `app/app.mbt`, `app/app_test.mbt`, `owner-rerun/owner-rerun4-after-seed.txt`, `owner-physical-uia.txt` |

## PID and rerun timeline

The raw files do not support one uniform PID/exit story. The corrected timeline
is:

| PID | Run | Raw facts |
| --- | --- | --- |
| 22540 | Final evidence build, session 1 | `environment.txt` begins at 11:16:27, `inner-app7-debug.txt` records `started pid=22540`, `exited code=0`, and `logs flushed` at 11:17:36. `close7.txt` records `CloseMainWindow=True` for PID 22540. `app-stdout.txt` / `app-stderr.txt` belong to this clean-exit run. |
| 6836 | Earlier evidence build, session 1 | `environment.txt` says 11:03:43–11:12 and points at `docs/evidence/windows/final/history.json`. `uia-modesk.txt` was captured at 11:08 with PID 6836 and shows history #11. No clean-exit code or taskinfo is recorded for this PID. |
| 22220 | Owner physical no-log run | `owner-physical-uia.txt` at 11:51 and `owner-rerun/owner-rerun-state-before.txt` at 12:02 use PID 22220. It was launched without stdout/stderr redirection. `owner-rerun-close-both.txt` records `CloseMainWindow=True` but the exit-code field is blank. |
| 9256 | Conflicting redirected run | `owner-rerun-debug.txt` records 12:02:46 start, PID 9256, `exited code=0`, and flush at 12:03:16. The log shows shortcut conflict while PID 22220 was alive. `owner-rerun-close-both.txt` also records close of PID 9256, with its exit-code field blank. |
| 19352 | Crash after conflict was cleared | `owner-rerun2-debug.txt` records start 12:03:40, PID 19352, `exited code=-1073741819`, flush at 12:04:04. `owner-rerun2-stdout.txt` is empty. |
| 16996 | Owner rerun 3 with redirected log | `owner-rerun3-debug.txt` ends at `started pid=16996`; no exit line or flushed stdout/stderr file exists. `owner-rerun3-foreground.txt` shows it alive at 13:18:50 after the owner's shortcut presses; `owner-rerun3-after-seed.txt` shows the seeded token and Copy back #1 at 13:19. `owner-rerun3-clipboard-readback.txt` reports it not running at 15:55 and returns the same token. Raw evidence does **not** record rerun 3's `LastTaskResult`, ExecutionTimeLimit, or exit code. Earlier claims such as `LastTaskResult: 267014` / `PT30M` are unsupported by committed raw taskinfo and are removed from the verdict basis. |
| 9052 | Owner rerun 4 with redirected log | `owner-rerun4-debug.txt` records 16:13:28 start, PID 9052, `exited code=0`, flush 16:16:58. `owner-rerun4-stdout.txt` contains the registered shortcut, clipboard capture, hide/show queued logs, and clipboard write lines. `owner-rerun4-taskinfo.txt` records `ExecutionTimeLimit=[PT72H]` and `MultipleInstances=[IgnoreNew]`. The raw taskinfo does **not** record `LastTaskResult: 0`. Earlier `PT0S`/unlimited claims are inaccurate for this task. |
| 20924 | Diagnostic round (`MODESK_TRAY_DIAGNOSTIC=1`), session 1 | `tray-diagnostic-app-debug.txt` records 20:09:53 start and `exited code=0` with logs flushed 22:07:02 after `CloseMainWindow=True` (`tray-diagnostic-app-exit.txt`). The launcher used the default scheduled-task settings (no 30-minute limit; `ExecutionTimeLimit` was not recorded in `tray-diagnostic-app-taskinfo.txt`). Flushed `tray-diagnostic-app-stdout.txt` (88 lines) shows early `tray_set` Success, delayed `tray_set_delayed` Success, 12 action-request notification Failures with actionless fallback Successes, and `host_run_returned`; no `global_shortcut`/`window_hide`/`window_show`/`clipboard_write`/`tray_quit` lines because the owner did not act. |
| 9888 | §3.1 persistence restart, session 1 | `clipboard-persistence-restart-exit.txt` records `CloseMainWindow=True`, `exit_code=0`; `clipboard-persistence-restart.txt` records `history_load outcome=Success items=8`. Script close only, not a tray physical Quit. |

The raw `owner-rerun4-debug.txt` exit code 0 is direct launcher evidence; `LastTaskResult` must be reported as unrecorded rather than inferred. For PID 22220/9256/16996, do not fill blank exit-code fields or claim task results not present in raw files.

## Tray

The owner corrected the earlier automated-only conclusion: on the physical
machine, the tray icon is observable in the bottom-right hidden/overflow
notification area and the owner reports that tray functionality is usable.
That is **owner-reported physical observation**, not an automatically captured
screenshot, click trace, or menu event. Do not record tray as unavailable and
do not claim there was no icon to click.

The raw evidence preserves two different automated outcomes. The earlier raw
log recorded this Failure and must remain preserved:

```
MODESK_RESULT tray_set outcome=Failure code=platform-error message=Windows tray item could not be created
```

`uia-tray.txt` reports `ToolbarWindow32 elements: 0`. On Windows 11 this UIA
query is not reliable for notification-area overflow icons; MoUI 0.11.3's own
historical note says a matching-host probe returned `TRAY_SET_OK` while UIA
still found no icon or menu. Consequently the UIA count does not prove that an
icon is absent.

The 2026-12-26 diagnostic round recorded early and delayed outcomes as
`Success`, plus raw Win32 TRUE/zero-error results (below). The earlier Failure
was not reproduced for this build/path, but the earlier failure remains part of
the evidence record and its root cause remains unproven.

### Read-only static diagnosis of the `tray_set` failure

This is source-based inference and was not proven in the Windows runtime:

- `moui/backend/windows/windows_platform_channel.mbt` maps native `tray_set`
  return code `1` to success, `-1`/`-2` to explicit `Unavailable` messages, and
  every other return (including `MOUI_WINDOWS_TRAY_FAILED = 0`) to the generic
  `Error("Windows tray item could not be created")` logged by MoDesk. The
  logged message therefore corresponds to native `0`, not the thread-mismatch
  `-1` or unsupported-request `-2` paths.
- `moui/backend/windows/windows_tray.cpp` returns `0` for empty id/title, an
  invalid decoded actions blob, failed icon loading, or `Shell_NotifyIconW`
  returning `FALSE`.
- MoDesk passes ASCII id/label/tooltip and two actions (`open`/`Open`,
  `quit`/`Quit`) with no icon path. MoUI's encoder writes little-endian int32
  lengths plus UTF-8 bytes; a local native probe (not Windows runtime evidence)
  reported the 32-byte blob and FFI/Bytes handling correct. `icon=None` selects
  `LoadIconW(NULL, MAKEINTRESOURCEW(32512))`, not a user icon path.
- Timing is the leading hypothesis. `windows_skia/main.mbt` builds the
  environment and `new_program_with_dimensions` before
  `@apphost.run_app(...).backend(...).run()`. The runtime constructor executes
  `initial_effects`, including `tray_set_effect`, before the backend pump loop
  and main window exist. MoUI 0.11.3's p5 note used
  `run_async_pump(frame_interval_ms=8)` and waited about 1200 ms before
  `tray_set`, obtaining `TRAY_SET_OK` on the same Windows build family.
  `Shell_NotifyIconW` returning `FALSE` because Explorer/shell notification
  area is not ready yet is plausible but **not established**. The observed
  icon could also be from an earlier/live instance or another path; that is
  unresolved.

The diagnostic preparation **has now run on Windows** (PID 20924). Flushed
automatic evidence:

- `MODESK_TRAY_DIAGNOSTIC=1` produced `MODESK_DIAG tray_set_queued` /
  `MODESK_DIAG tray_set` for the early runtime-init attempt (`elapsed_ms=47`,
  `outcome=Success`) and the delayed attempt after first presented frame +
  `1200ms` (`elapsed_ms=1625`, `MODESK_RESULT tray_set_delayed
  outcome=Success`), plus `MODESK_DIAG host_run_returned` on exit. Default
  behavior is unchanged without the env var.
- `tools/windows_tray_probe` (own temporary icon, session 1) recorded early
  `NIM_ADD` TRUE/`get_last_error=0`, delayed `NIM_MODIFY` TRUE, cleanup
  `NIM_DELETE` TRUE, with `shell_tray=0x101b0`/`shell_window=0x101d8`. This
  proves raw Win32 tray add/modify works in this session; the delayed retry
  reuses the same `modesk-tray` id (early add → `NIM_MODIFY`, early add
  failure → one `NIM_ADD`), not a second tray item.
- MoUI's public API does not expose the native tray return code or
  `GetLastError`. The raw probe isolates Shell-call/window/session timing but
  cannot by itself identify which MoUI pre-`Shell_NotifyIconW` branch failed.
- The owner did not expand the overflow or open the Open/Quit menu, so the
  physical tray interaction and the `MODESK_EVENT tray` / `tray_quit` lines
  remain Unverified. MoUI was not modified.

## Global shortcut and window hide/show

Registration is recorded as `outcome=Registered shortcut=Ctrl+Shift+D` in the
22540 evidence run and in rerun 4. Owner physical presses produced ordered
`MODESK_EVENT global_shortcut` lines and:

```
MODESK_TRACE window_hide reason=global shortcut Ctrl+Shift+D minimize_queued=true
MODESK_TRACE window_show reason=global shortcut Ctrl+Shift+D show_queued=true can_show=true
```

The owner run and pre-cycle UIA records show `Window intent: visible`,
`show/unminimize=true`, `iconic=False`, and later show intent text. However,
there is no independent capture of the window while minimized between the two
presses, nor a post-cycle iconic-state capture that proves restore. The queued
logs and pre-cycle capability are partial evidence, not a full pass.

## Clipboard history

### Capture

Clipboard changes were captured by the MoUI 0.11.3 #172 change-event source
(`clipboard_events=true`). The earliest UIA dump shows the in-memory history
at `history #11: MODESK_CLIPBOARD_NATIVE_KILO_2026-12-25`; raw probe files also
preserve FOXTROT–JULIET, KILO, LIMA, `MODESK_RESULT`, and rerun 3/4 tokens.
The raw files do not preserve the names of every token among the 11 captures,
so do not reconstruct an ALPHA–ECHO sequence that is not present in raw files.
Capture is pass.

### Write-back

In rerun 4 the worker preselected
`MODESK_CLIPBOARD_RERUN4_TOKEN_2026-12-25`, the owner clicked `Copy back #1`,
and the flushed stdout contains:

```
MODESK_TRACE clipboard_write source=history item_chars=40
MODESK_RESULT clipboard_write outcome=Success item_chars=40
```

The independent session-1 `Get-Clipboard` readback at 16:17:22 returned the
same preselected token (`match_rerun4_token=True`). Because the clipboard
already contained that value before the click and the write moment was not
independently observed, this does not prove the app changed the clipboard from
another value. Earlier PID 22220 readback similarly returned the token that
had already been captured. The status is **partial / unverified independent
witness**, not pass.

`Poll clipboard now` calls `clipboard.read_text()` only and never writes back;
only the `Copy back #N` buttons issue `clipboard.write_text()`.

### JSON persistence

Earlier clean evidence runs logged:

```
MODESK_RESULT history_load outcome=Failure code=unavailable message=file does not exist
MODESK_RESULT history_persist outcome=Failure code=unavailable message=file write failed
```

No `history.json` was created in those runs. A standalone session-1 MoonBit
fsprobe using the same environment/path successfully wrote a 77-byte JSON
file (`fsprobe-env-s1.txt`), so the failure was specific to the app/host
path in those evidence runs.

**Diagnostic round (this round, PID 20924): persistence succeeded.**
After seeding 9 `MODESK_PERSIST_*` tokens, a dedup repeat of `PERSIST_03`,
then Target and Baseline, the flushed stdout logs
`MODESK_RESULT history_persist outcome=Success` for items 1→8 (dedup repeat
capped at the limit of 8). The independent inspect
(`clipboard-persistence-inspect.txt`) shows `schema_version=1`,
`entries_count=8`, newest first (`#1` Baseline, `#2` Target, `PERSIST_03`
unique at `#3`), `duplicate_count=0`. A restart with the same
`MODESK_HISTORY_PATH` logs `history_load outcome=Success items=8` and exits
0 (`clipboard-persistence-restart.txt`). The earlier failure is **not
reproduced** by this build; the cause of the earlier failure is not
re-litigated here. `Poll clipboard now` remains read-only; only
`Copy back #N` writes back.

## Notifications

MoDesk requests a notification containing an `open` action. MoUI 0.11.3
explicitly rejects action buttons before showing a toast:

```
MODESK_RESULT notification_send outcome=Failure id=modesk-clipboard-1 code=unavailable message=Windows toast action buttons are not supported; send without actions
```

Notification send is **unavailable** on the Windows real machine with this
action-bearing request. The follow-up code preserves this initial failure
trace and retries the same content with `actions=[]` only when the exact
rejection message is returned.

**Diagnostic round (this round, PID 20924): the actionless fallback ran on
Windows.** For each of 12 clipboard-changed notifications the flushed stdout
records `notification_request action=open` →
`notification_send outcome=Failure ... Windows toast action buttons are not
supported; send without actions` →
`notification_action_fallback actions=none` →
`notification_fallback outcome=Success`. The original action-request Failure
is preserved in all 12 cases. The owner did not physically observe any toast
(`notification-physical-observation.txt`), and `notification_events=false`
in init means no event-delivery path was observed, so physical display and
click/action delivery remain **Unverified**.

Toast click/action is **unverified**: no independent probe established a
packaged COM activator or registered AUMID, and the runtime initialization
records `notification_events=false`. The AppIdentity `dev.moui.modesk` is
configured-only evidence; package manifest validation was skipped.

## Timer poll fallback

The earlier direct timer probe preserved:

```
exit=0 elapsed_s=3.03
direct start handle=0 nonzero=false
DIRECT_DONE ticks=0
```

This diagnostic round executed `tools/windows_timer_probe` on the Windows
machine in session 1. Raw mode reported `PROBE_EXIT=0`,
`start_handle_nonzero=true` with handle `2440028526048`, then
`result_ticks=0` over 3015 ms and `cancel_called=false`; public mode reported
`PROBE_EXIT=0`, `cleanup_returned_some=true`, `result_ticks=0`, and
`post_cancel_ticks=0` over 3016 ms. A nonzero raw handle and a returned cleanup
closure do not establish a running native timer: both raw and public paths
yielded 0 ticks, reproducing the Windows timer FFI parameter-order/ABI gap.
0 ticks is not a pass, and the exact internal cause remains a diagnosis rather
than a proven upstream fix. MoUI source was left unchanged.

On Linux, the same committed probes run only as compile stubs that explicitly
report `windows_runtime_observed=false`; they are not Windows evidence.

In MoDesk itself, clipboard change events are now the primary capture path.
The timer subscription starts only when the clipboard event subscription has
no active handler (`active_handler_count() == 0`); otherwise it starts no
timer. Poll completions carry a request id and capture generation, and an
in-flight poll completion is ignored if a newer clipboard event captured text.
This fallback/race logic was validated with fake event/timer services on Linux
through the native test suite and the wasm-gc test suite, not on the Windows
timer runtime.

## Quit intent, persistence, and notifications

`windows_skia/main.mbt` now constructs one hosted
`@services.QuitIntentSource::new()`, passes it to both
`app_environment(quit_intent~)` and
`WindowsHostAppOptions::new(quit_intent~)`, and keeps the existing
`quit=() => @env.exit(0)` callback. On a tray `quit` action, MoDesk calls
`quit_intent.request()`: `Queued` logs `MODESK_RESULT tray_quit
outcome=Queued` and records intent for host drain; `Unavailable(reason)`
logs the explicit reason and falls back to the injected callback. Tests cover
the host-drain path, fallback callback when no handler is installed/unhosted,
clipboard event/fallback wiring, stale poll suppression, and composition-level
window control queue intents.
In diagnostic mode the Windows entry prints `MODESK_DIAG host_run_returned`
after the async pump returns, so a later Windows physical Quit run can
distinguish host drain from the immediate injected-callback fallback exit.
This round observed that marker on Windows runtime after `CloseMainWindow=True`
(PID 20924, exit code 0), but no tray `Action quit`, `tray_quit`, or tray event
was logged because the owner did not physically click Quit. The marker therefore
proves the async pump returned on that script-close path; tray-menu host drain
remains **Unverified**.

Persistence is now **pass for the diagnostic round**: `history_persist
outcome=Success` appeared for items 1–8, the JSON inspect confirmed
`schema_version=1`, 8 newest-first entries and `duplicate_count=0`, and the
restart logged `history_load outcome=Success items=8` with exit 0. The earlier
`file write failed` behavior was not reproduced; its prior app/host file-service
cause was not re-litigated and remains unresolved as a historical observation.

For notifications, MoUI action-button support remains an upstream gap, while
this round executed MoDesk's actionless retry after the exact rejection message
12 times, each logging `notification_fallback outcome=Success`. That is
automatic send-path evidence only; physical toast display, click/action, and
event delivery remain **Unverified**, and named action buttons remain
unavailable.

## Version drift and MoUI status

- Historical Linux evidence used `wzzc-dev/moui@0.11.2` and source HEAD
  `ea3fd50fd2d7c7f06c8ed5c6a0248e01f0791a45`. The current repo pin is MoUI
  0.11.3, and the Linux evidence was **not rerun on 0.11.3**.
- MoUI issues #170, #171, #172, #173, #174, and #175 are closed;
  `0.11.3` was published on 2026-12-25T00:06:02Z and the current MoUI open
  issue count is 0. Windows 0.11.3 adds working clipboard change events and
  `WindowControlSource::show()`/`can_show()`, and exposes `QuitIntentSource`;
  #174's Linux portal behavior was not re-run in this task.
- Windows L3 findings not registered as MoUI issues are listed in
  `docs/evidence/moui-issues.md` as pending owner decisions: timer FFI
  parameter-order/ABI behavior reproduced by raw/public 0-tick probes,
  unsupported toast action buttons / missing Windows notification event source
  (with actionless fallback automatic Success but physical delivery Unverified),
  tray generic failure/icon/timing diagnostics only (earlier failure not
  reproduced; root cause unproven), earlier persistence app-file behavior (this
  round passed but the old failure was not root-caused), and packaged COM
  activator/AUMID registration coverage.

## Builds and tests

Raw Windows-head evidence (before this follow-up commit):

- `moon check --target native` → exit 0 (`moon-check.txt`).
- `moon test app --target native` → 13 passed, 0 failed (`moon-test-app.txt`).
- `moon build windows_skia --target native` → exit 0
  (`moon-build-windows_skia.txt`).
- `moui package windows . --debug --no-build --name MoDesk --json` →
  `ok: true`, output under `dist/windows/MoDesk`; manifest validation skipped
  (`moui-package-windows.txt`).
- Whole-workspace `moon test --target native` failed on the Linux backend
  (`linux_atspi_host.c` C2055 under MSVC `/std:c11`), unrelated to the Windows
  entrypoint (`moon-test.txt`).

Follow-up commit, validated on Linux against the modified head-tree code:

- `moon info` → exit 0.
- `moon check --target native` → exit 0.
- `moon test app --target native` → 18 passed, 0 failed
  (13 existing + 5 new tests).
- `moon test app --target wasm-gc` → 18 passed, 0 failed.
- `moon check --target wasm-gc` → exit 0.
- `moon build web_wasm --target wasm-gc` → exit 0, `web_wasm.wasm` produced.
- `moon build windows_skia --target native` → exit 0. On Linux this only
  proves compilation of the Linux host branch; it does not validate Windows
  runtime behavior.
- `moon fmt --check app` → exit 255 with pre-existing formatting drift in
  four files (`history.mbt`, `view.mbt`, `app_test.mbt`, `app.mbt`); no
  whole-repository formatting was performed.
- `python3 -m json.tool checks/desktop-capabilities.json` → exit 0.

Latest diagnostic-prep commit, validated locally on Linux only:

- `moon info` → exit 0.
- `moon check --target native` → exit 0.
- `moon test app --target native` → 23 passed, 0 failed.
- `moon test app --target wasm-gc` → 23 passed, 0 failed.
- `moon check --target wasm-gc` → exit 0.
- `moon build web_wasm --target wasm-gc` → exit 0.
- `moon build windows_skia --target native` → exit 0 (Linux host branch only;
  no Windows runtime proof).
- `moon build tools/windows_diag --target native` → exit 0.
- `moon build tools/windows_tray_probe --target native` → exit 0.
- `moon build tools/windows_timer_probe --target native` → exit 0.
- `moon check tools/windows_timer_probe --target native` → exit 0.
- `moon run tools/windows_tray_probe --target native` → non-Windows compile
  stub with `windows_runtime_observed=false`.
- `moon run tools/windows_timer_probe --target native` → non-Windows compile
  stub with `windows_runtime_observed=false`.
- `python3 -m json.tool checks/desktop-capabilities.json` → exit 0; `git diff
  --check` → exit 0.
- `moon fmt --check app` → exit 255 due existing package-wide drift in
  `history.mbt`, `view.mbt`, `app.mbt`, and `app_test.mbt`; no unrelated
  formatting was applied.
- `moon fmt --check windows_skia` → exit 255 due pre-existing drift in
  `main.mbt`.
- `moon fmt --check tools/windows_diag tools/windows_tray_probe tools/windows_timer_probe` → exit 0.

Documentation sync commit validated locally on Linux (2026-12-27):

- `LIBRARY_PATH=/home/chuang/.local/lib moon check --target native` →
  exit 0 (`Finished. moon: ran 12 tasks, now up to date`).
- `LIBRARY_PATH=/home/chuang/.local/lib moon test app --target native` →
  23 passed, 0 failed.
- `LIBRARY_PATH=/home/chuang/.local/lib moon test app --target wasm-gc` →
  23 passed, 0 failed.
- `LIBRARY_PATH=/home/chuang/.local/lib moon check --target wasm-gc` →
  exit 0.
- `python3 -m json.tool checks/desktop-capabilities.json` → exit 0.
- `git diff --check` → exit 0.

These are Linux local validation results for the documentation sync only; no
Windows runtime claim is added by them.

## Diagnostic round (2026-12-26, head `76d41a2`)

This round executed `docs/windows-l3-verification-runbook.md` on
LAPTOP-9MQ4MLTN session 1 via the **Mac Bot handoff to WinBot**. Automatic
evidence (raw command output, exit codes, independent OS queries):

- **Builds (§1):** session-1 `moon update`, `moon check --target native`,
  `moon build windows_skia`, `tools/windows_tray_probe`, and
  `tools/windows_timer_probe` all `COMMAND_EXIT=0`. Artifacts:
  `windows_skia.exe` 13,631,488 bytes SHA-256
  `1865001C78389803C0796710430FF4CB4BA3DC0CBBEA058B6E39DE5822220869`;
  `windows_tray_probe.exe` 260,096 bytes SHA-256
  `5a0ec05c132c9f80dfa0c0249a871a9275e356d616f83924e93eb46e38af8d66`;
  `windows_timer_probe.exe` 429,568 bytes SHA-256
  `00a21834c7574aca7c7bde0dabd6ea4e18f330581f27a88ea96c6037b8e9cb62`.
  Two append-only C-stub fix commits on top of `2aa1d84` (`cdd910a` WINVER
  guards, `76d41a2` `-20` instead of the nonexistent `GWLP_EXSTYLE` macro)
  were required for the Windows build.
- **Tray diagnostic (§2):** PID 20924 with `MODESK_TRAY_DIAGNOSTIC=1`,
  history path `docs/evidence/windows/final/clipboard-history.json`,
  poll 250 ms, limit 8. Early `tray_set` and delayed `tray_set_delayed`
  both `Success` (see Tray section). Independent tray probe: early
  `NIM_ADD` TRUE, delayed `NIM_MODIFY` TRUE, cleanup `NIM_DELETE` TRUE.
- **Clipboard (§2.4):** seeded 9 persist tokens + dedup repeat + Target +
  Baseline (900 ms apart). `history_persist outcome=Success` items 1→8;
  independent before-readback `matches_baseline=True`; JSON inspect
  `schema_version=1`, 8 entries newest first, `duplicate_count=0`.
  Restart (§3.1, PID 9888, script `CloseMainWindow` only):
  `history_load outcome=Success items=8`, exit 0.
- **Timer (§4):** raw mode `start_handle_nonzero=true`,
  `result_ticks=0` over 3015 ms; public mode `cleanup_returned_some=true`,
  `result_ticks=0`, `post_cancel_ticks=0` over 3016 ms; both exit 0.
- **Close (§3, automatic only):** `CloseMainWindow=True`, exit code 0,
  `MODESK_DIAG host_run_returned` in the flushed stdout. No tray Quit.

Owner-physical evidence: **none this round.** The owner was pinged
repeatedly from 20:15 to 22:06 and did not act. Therefore the following
are **Unverified/unavailable**, recorded honestly rather than inferred:
tray overflow expand and Open/Quit menu, shortcut hide/show intermediate
`IsIconic` capture, `Copy back #2` write-back after-readback, actionless
toast physical observation, and physical tray Quit host drain. No
`SendInput`, UIA invoke, or synthetic click was used. PID 20924 was closed
only via `CloseMainWindow`; no process was killed.

## Remaining gaps and Windows true-machine retest

1. **Tray:** physical hide/unhide/expand and tray menu `Open`/`Quit`
   interaction, plus automated evidence (screenshot/event log) while preserving
   the owner's observation that the icon exists in the hidden/overflow area.
   (Diagnostic round: early and delayed `tray_set` now `Success` and the raw
   probe shows `NIM_ADD`/`NIM_MODIFY` TRUE; the earlier failure is not
   reproduced by this build.)
2. **Persistence:** resolved this round — `history_persist` and restart
   `history_load` succeed (see Diagnostic round). The cause of the earlier
   `file write failed` runs is not re-litigated.
3. **Notification send/click/action:** actionless fallback now confirmed on
   Windows (12× `notification_fallback outcome=Success`); still open:
   physical toast display observation, upstream action-button support,
   packaged COM activator and registered AUMID probe, Windows notification
   event delivery.
4. **Shortcut/show state:** independent `IsIconic` capture between the hide
   and show presses and post-show restored state (still unperformed).
5. **Clipboard write-back:** physical `Copy back #2` click plus immediate
   independent after-readback proving the verified Baseline changes to Target
   (still unperformed; this round only captured the before-readback).
6. **Timer FFI:** reproduced on the true machine this round (raw/public,
   0 ticks); still open: validate the MoDesk timer fallback path on Windows
   (no env switch forces events-unavailable).
7. **Quit intent:** exercise tray menu Quit and host-drain exit on Windows
   (still unperformed; `host_run_returned` was observed only on a script
   `CloseMainWindow`).
8. **Model/window state:** capture actual OS window state separately from
   `Model.visible` intent.

Exact session-1 commands, artifact names, owner-physical vs automated labels,
and the remaining Windows/optional boundaries are in
`docs/windows-l3-verification-runbook.md`. The local Linux validation above
does not mark any Windows item complete.

Windows timer FFI parameter-order/ABI behavior, toast action support/event
source, tray generic failure/icon/timing diagnostics (earlier failure not
reproduced; root cause unproven), earlier persistence app-file behavior, and
packaged COM activator/AUMID registration are upstream MoUI candidates
requiring owner decision before opening upstream issues. The MoUI repository
was not modified and no MoUI issue or PR was opened. WinBot completed this
round's automatic execution through the Mac Bot handoff; owner-physical items
remain Unverified.
