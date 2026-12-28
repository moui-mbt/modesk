# MoDesk — MoUI desktop-services evidence probe

MoDesk is a runnable MoUI 0.11.3 desktop-services spike (item 437) covering
tray, global shortcuts, clipboard history/notifications, window show/hide
intents, and app-facing quit intent. It records explicit host failures and
cannot claim unobserved behavior as a pass.

## Screenshots

These are committed evidence captures — historical Linux MoUI 0.11.2
screenshots and one Windows MoUI 0.11.3 diagnostic-round screenshot — not new
synthetic captures. Remaining Unverified Windows gaps (tray overflow/Open/Quit,
shortcut `IsIconic` state, `Copy back #2` after-readback, and physical toast
display/click) are tracked in `checks/desktop-capabilities.json` and
`docs/windows-l3-verification-runbook.md`.

<table>
<tr>
<td width="50%">
<img src="docs/evidence/linux/final/screen-startup.png" width="420" alt="MoDesk startup window on Linux with service statuses, clipboard history, and a Dunst notification">
<p>Historical Linux 0.11.2 startup window: explicit service statuses, three clipboard history entries, and the first Dunst notification for a clipboard change.</p>
</td>
<td width="50%">
<img src="docs/evidence/linux/final/screen-tray-menu-physical.png" width="420" alt="XFCE physical tray menu with Open and Quit over the MoDesk window">
<p>Historical Linux 0.11.2 physical XFCE tray menu with <code>Open</code> / <code>Quit</code>; MoDesk records <code>tray MenuOpened observed</code>.</p>
</td>
</tr>
<tr>
<td width="50%">
<img src="docs/evidence/linux/final/screen-history-writeback.png" width="420" alt="MoDesk clipboard history after write-back on Linux">
<p>Historical Linux 0.11.2 clipboard history after a physical <code>Copy back #2</code> click, showing <code>clipboard writeback succeeded</code> and updated history entries.</p>
</td>
<td width="50%">
<img src="docs/evidence/linux/final/screen-toast-epsilon.png" width="420" alt="Two Dunst notifications over the MoDesk window on Linux">
<p>Historical Linux 0.11.2 Dunst notifications for two clipboard changes, showing saved-history entries and persisted JSON history.</p>
</td>
</tr>
<tr>
<td width="50%">
<img src="docs/evidence/linux/final/screen-toasts-cleared.png" width="420" alt="MoDesk window after Dunst notifications cleared on Linux">
<p>Historical Linux 0.11.2 after the Dunst toasts were cleared: notification status is <code>Dismissed</code> and recent events record <code>Opened</code>/<code>Dismissed</code>; named <code>open</code> action activation was not independently verified.</p>
</td>
<td width="50%">
<img src="docs/evidence/windows/final/tray-diagnostic-app-screen2.png" width="420" alt="Windows MoDesk diagnostic-round window with tray, shortcut, clipboard, and notification statuses">
<p>Windows 0.11.3 diagnostic-round MoDesk window: configured tray actions, registered shortcut, actionless notification delivery, persisted 8-item clipboard JSON, and event-source flags. It does not show physical tray overflow/menu or toast interaction, which remain Unverified.</p>
</td>
</tr>
</table>

## Implemented

- **Tray:** sets a `MoDesk` tray item with `Open` / `Quit` actions, subscribes
  to `TrayEvent`, and records recent events. On Windows 0.11.3, MoDesk shares a
  hosted `QuitIntentSource`; tray Quit records host-drain intent and falls
  back to the injected quit callback only when the source is unavailable.
- **Global shortcut:** registers `Ctrl+Shift+D`, handles
  `GlobalShortcutEvent`, minimizes when visible, and queues the 0.11.3
  `WindowControlRequest::Show` intent when hidden.
- **Clipboard history:** subscribes to the #172 `ClipboardChangeEventSource`
  as the primary capture path. Timer polling is now a true fallback: it starts
  only when the clipboard event subscription has no active handler. Poll
  completions are guarded by request id/capture generation so a stale poll
  cannot overwrite a newer event capture. History is bounded/deduplicated and
  `Copy back #N` buttons write text back.
- **Notifications:** clipboard changes request a notification with an `open`
  action; notification events are displayed when the host provides an event
  source, and send outcomes remain explicit failures when unsupported. After
  MoUI's exact Windows action-button rejection, the app retries the same
  notification content without action buttons; this fallback is locally tested
  with fake services and ran automatically 12 times on Windows in the
  2026-12-26 diagnostic round, each returning `notification_fallback
  outcome=Success`. Named action buttons remain unavailable, and physical toast
  display/click delivery remains Unverified.
- **Windows composition root:** `windows_skia/main.mbt` is an explicit entry
  with window controls, a shared clipboard event source, a hosted quit source,
  and configured AppIdentity/AUMID `dev.moui.modesk`; `moui.project.json`
  lists `web`, `windows`, and `linux`.
- **Opt-in Windows tray diagnostics:** `MODESK_TRAY_DIAGNOSTIC=1` enables
  diagnostic markers for the original runtime-init `tray_set` and one delayed
  retry 1200 ms after the first presented frame. Default behavior is unchanged:
  without that env var there is no diagnostic subscription/retry and the app
  uses the ordinary `builder.run()` path. The retry reuses `modesk-tray`, so
  MoUI uses `NIM_MODIFY` when early add succeeded and does not create a second
  tray item.
- **Standalone Windows probes:** `tools/windows_tray_probe` issues its own
  Win32 tray calls and captures `Shell_NotifyIconW` TRUE/FALSE, immediate
  `GetLastError`, PID/TID/session, shell/thread windows, and early vs pumped
  delayed attempts; `tools/windows_timer_probe` reproduces the MoUI 0.11.3
  raw/public Windows timer FFI paths. Non-Windows compilation produces explicit
  stubs that report `windows_runtime_observed=false`, not runtime evidence.
- **Machine-readable gaps:** `checks/desktop-capabilities.json` registers
  per-capability status, host evidence, gaps, remaining verification, upstream
  dependency, and evidence paths.

`Model.visible` records the app's requested hide/show intent; it is not an
independent representation of the actual OS iconic/restored window state.

## Current platform and verification status

The dependency pin is MoUI `0.11.3`. The repo now has a Windows Skia entry
and the evidence build was packaged on the Windows physical machine as
`dist/windows/MoDesk/MoDesk.exe` (13,498,368 bytes, SHA-256
`4b4d180add0cee94adb5986435eae43e07be6878b935297dba656ec99b8e54fc`,
as recorded in `docs/evidence/windows/final/report.md`). AppIdentity/AUMID
`dev.moui.modesk` is **configured**; package manifest validation was skipped
and AUMID registration / packaged COM activator were not independently probed.

### Windows L3 evidence (MoUI 0.11.3)

| Capability | Current Windows result | Boundary / remaining gap |
| --- | --- | --- |
| Tray | **diagnostic automatic Success; physical interaction Unverified** | The 2026-12-26 round ran on LAPTOP-9MQ4MLTN session 1 through a Mac Bot handoff to WinBot. PID 20924 recorded early `tray_set outcome=Success` (47 ms) and delayed `tray_set_delayed outcome=Success` (1625 ms); the raw probe recorded `NIM_ADD`/`NIM_MODIFY`/`NIM_DELETE` TRUE and `get_last_error=0`. The earlier `tray_set Failure` was not reproduced this round, and its root cause remains unproven. The earlier owner observation that the hidden/overflow icon exists and is usable remains physical owner-reported evidence. This round the owner did not expand overflow or physically open/use Open/Quit, so those interactions remain Unverified. |
| Global shortcut | **partial; physical state capture Unverified** | `Registered`; earlier owner physical presses produced `global_shortcut` and queued hide/show logs. The diagnostic round had no shortcut press and no independent intermediate minimized/restored `IsIconic` capture. |
| Clipboard capture | **pass** | The diagnostic round recorded 12 event-driven `clipboard_read changed=true` captures through #172 change events; the earlier round captured 11 external changes in memory and reached history #11. Raw files preserve representative tokens rather than every token name. |
| Clipboard write-back | **partial / unverified independent witness** | Earlier `clipboard_write outcome=Success` logs exist, but readback returned the preselected token and did not witness a rewrite. This round independently confirmed `before` readback matched Baseline, with `Target` at `#2`; the owner did not click `Copy back #2`, so there is no write line or after-readback proving Baseline→Target. |
| Clipboard JSON persistence | **pass (diagnostic round)** | PID 20924 logged `history_persist outcome=Success` for items 1–8; independent JSON inspection showed `schema_version=1`, 8 newest-first entries, `duplicate_count=0`, and restart logged `history_load outcome=Success items=8` with exit 0. The earlier `file write failed` behavior did not reproduce, and its old root cause remains unresolved. |
| Notification send | **action request Failure; actionless fallback automatic Success; physical toast Unverified** | MoUI 0.11.3 rejects action buttons with `Windows toast action buttons are not supported; send without actions`. This round preserved 12 action-request `Failure` results and 12 actionless `notification_fallback outcome=Success` results. Action buttons remain unavailable; physical toast display and click/action delivery remain Unverified. |
| Toast click/action | **Unverified** | No physical toast or click/action event was observed. `notification_events=false`; packaged COM activator and registered AUMID were not independently probed. |
| Window hide/show | **partial; physical state capture Unverified** | Earlier queued hide/show logs and pre-cycle capability exist; the diagnostic round had no shortcut press and no independent intermediate or restored `IsIconic` capture. |
| Timer poll fallback | **FFI gap reproduced; ticks 0; fallback Unverified** | Raw probe exit 0 recorded `start_handle_nonzero=true` (2440028526048) but `result_ticks=0` over 3015 ms; public probe exit 0 recorded `cleanup_returned_some=true` but `result_ticks=0` and `post_cancel_ticks=0` over 3016 ms. Neither proves timer operation or fallback success. MoDesk fallback/race logic remains locally tested on Linux only, with no Windows path that forces clipboard events unavailable. |
| Quit intent | **partial; host marker observed via script close; tray Quit Unverified** | PID 20924 was closed with `CloseMainWindow=True` (exit 0) and logged `MODESK_DIAG host_run_returned`. No tray `Action quit`, `tray_quit`, or tray event exists because the owner did not physically click Quit, so tray-menu host drain remains Unverified. |

Remaining Windows physical verification: tray overflow/Open/Quit, tray-menu
Quit host drain, shortcut hide/show intermediate `IsIconic` and restored state,
physical `Copy back #2` after-readback, physical toast display and click/event
delivery, plus COM/AUMID packaging probes. MoDesk timer fallback still needs a
Windows events-unavailable path. Exact commands, artifact paths,
physical/automated separation, and optional/extra-configuration boundaries are
in `docs/windows-l3-verification-runbook.md`.
Upstream MoUI candidates awaiting owner decisions are Windows timer FFI
behavior, toast action support / notification event source, tray generic
failure/icon/timing diagnostics only (the earlier failure did not reproduce and
its root cause is unproven), earlier persistence app-file behavior, and COM
activator/AUMID registration; they are recorded in
`docs/evidence/moui-issues.md`, with no MoUI issue or PR opened by this work.

### Historical Linux baseline (MoUI 0.11.2)

The Linux evidence under `docs/evidence/linux/final/` and the canonical Linux
report `docs/evidence/report.md` are historical **0.11.2** evidence captured on
Ubuntu 24.04.3/XFCE via Xvnc `:20`; they are not a Linux 0.11.3 rerun.

| Capability | Historical Linux 0.11.2 result |
| --- | --- |
| Tray | Partial: SNI registration and physical menu open/menu actions observed; physical Quit hit the closed MoUI #170 `EventGroup` gap, direct D-Bus Open/Quit reached the app. |
| Global shortcut | Unavailable/unverified: portal had no owner and activation timed out; MoUI returned `Rejected`, no physical `Ctrl+Shift+D` event observed. |
| Clipboard history | Pass: timer polling captured probes, bounded JSON persisted, physical click wrote back and history restored. |
| Notifications | Pass for send/display/default click/dismiss; named `open` action activation was not independently verified. |

MoUI issue #170 through #175 are now closed, 0.11.3 was published on
2026-12-25T00:06:02Z, and the MoUI repository has 0 open issues. The old Linux
pass is not presented as a 0.11.3 regression result; Linux 0.11.3 remains
unrerun.

## Environment and run commands

The initial scaffold used local `moui` CLI 0.11.2; the current pin is
0.11.3. `moui.project.json` has `web`, `windows`, and `linux` platforms.
Current MoUI desktop-service details are in
`docs/evidence/windows/final/report.md`, `docs/evidence/moui-issues.md`, and
`docs/windows-l3-handoff.md`.

```sh
moon update
moon doctor                 # optional toolchain check

export LIBRARY_PATH=/home/chuang/.local/lib   # local container libvulkan.so shim
moon info
moon check --target native
moon test app --target native
moon test app --target wasm-gc
moon check --target wasm-gc
moon build web_wasm --target wasm-gc
moon build windows_skia --target native      # Linux host compile; not Windows runtime proof
moon build tools/windows_tray_probe --target native
moon build tools/windows_timer_probe --target native
moon run tools/windows_tray_probe --target native   # non-Windows stub on Linux
moon run tools/windows_timer_probe --target native  # non-Windows stub on Linux
python3 -m json.tool checks/desktop-capabilities.json

# Historical Linux host run (Xvnc/XFCE evidence environment)
MOUI_LINUX_WINDOWING=x11 \
DISPLAY=:20 \
DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus \
MODESK_HISTORY_PATH=/tmp/modesk-clipboard-history.json \
MODESK_CLIPBOARD_POLL_MS=250 \
MODESK_HISTORY_LIMIT=8 \
moon run linux_skia --target native

# Historical static MoUI agent probes (not host-run evidence)
moui agent validate . --platform linux --checks doctor,build,test --json
moui agent screenshot . --out docs/evidence/moui-agent/agent-screenshot.png \
  --width 1000 --height 740 --scale 1 --json
```

Web entry remains for scaffold completeness and wasm-gc build gates; desktop
services are not verified there. The Windows package build command recorded
in `environment.txt` is `moui package windows . --debug --no-build --name
MoDesk --json`, using the Windows host toolchain; Linux cannot validate its
Windows runtime behavior.

### Environment variables

| Variable | Default | Meaning |
| --- | --- | --- |
| `MODESK_HISTORY_PATH` | `$HOME/.modesk-clipboard-history.json` on Linux, `modesk-clipboard-history.json` on Web/Windows fallback | Clipboard history JSON path |
| `MODESK_CLIPBOARD_POLL_MS` | `500` | Fallback poll interval, clamped to 100–5000 ms |
| `MODESK_HISTORY_LIMIT` | `16` | History size limit, clamped to 1–64 |
| `MODESK_TRAY_DIAGNOSTIC` | unset/`0` | Opt-in (`1` only) early vs first-frame delayed tray diagnostics; no retry/subscription when unset |
| `MODESK_TRAY_PROBE_DELAY_MS` | `1200` | Delay between standalone tray probe `NIM_ADD` and delayed attempt, clamped 0–10000 ms |
| `MODESK_TIMER_PROBE_MODE` | `both` | Standalone timer probe path: `raw`, `public`, or `both` |
| `MODESK_TIMER_PROBE_DELAY_MS` | `3000` | Timer probe observation window, clamped 0–10000 ms |
| `MODESK_TIMER_PROBE_INTERVAL_MS` | `250` | Timer probe interval, clamped 10–10000 ms |
| `MOUI_LINUX_WINDOWING` | `auto` | Historical Linux evidence forced `x11` |
| `LIBRARY_PATH` | — | Local container points at `/home/chuang/.local/lib` for `libvulkan.so` |

## Evidence and reports

- `docs/evidence/windows/final/report.md`: corrected Windows L3 verdicts,
  PID/timeline evidence, owner tray observation, diagnostic-round automatic
  results, local follow-up validation, and remaining Unverified physical gaps.
- `docs/evidence/windows/final/`: raw Windows logs, screenshots, UIA dumps,
  package/env facts, timer/fs probes, and rerun artifacts.
- `docs/evidence/report.md`: historical Linux 0.11.2 evidence report, clearly
  distinguished from the current Windows 0.11.3 evidence.
- `docs/evidence/moui-issues.md`: closed MoUI issues plus Windows L3 upstream
  gaps awaiting owner decision.
- `docs/windows-l3-handoff.md`: current diagnostic-round evidence, owner physical
  boundary, and remaining checklist after WinBot completed automatic execution
  through the Mac Bot handoff.
- `docs/windows-l3-verification-runbook.md`: exact session-1 Windows commands,
  output paths, physical/automated evidence rules, tray/timer probe usage, and
  remaining unverified Windows L3 boundaries.
- `checks/desktop-capabilities.json`: machine-readable capability/gap registry.
- `docs/evidence/linux/final/`, `docs/evidence/commands/`,
  `docs/evidence/moui-agent/`: historical Linux 0.11.2 raw evidence.

## MoUI issues

- [#170](https://github.com/wzzc-dev/MoUI/issues/170) — Linux dbusmenu `EventGroup` gap (closed).
- [#171](https://github.com/wzzc-dev/MoUI/issues/171) — `WindowControlSource` show/unminimize (closed; 0.11.3 exposes `show()` / `can_show()`).
- [#172](https://github.com/wzzc-dev/MoUI/issues/172) — clipboard change source (closed; #172 events observed on Windows 0.11.3).
- [#173](https://github.com/wzzc-dev/MoUI/issues/173) — app-facing quit intent (closed; 0.11.3 `QuitIntentSource` wired locally).
- [#174](https://github.com/wzzc-dev/MoUI/issues/174) — Linux portal `Unavailable` classification (closed; Linux 0.11.3 not rerun here).
- [#175](https://github.com/wzzc-dev/MoUI/issues/175) — external-consumer spike (closed).

No MoUI repository files, issues, or PRs were modified/opened by this task.
