# MoDesk — MoUI desktop-services evidence probe

MoDesk is a runnable MoUI 0.11.3 desktop-services spike (item 437) covering
tray, global shortcuts, clipboard history/notifications, window show/hide
intents, and app-facing quit intent. It records explicit host failures and
cannot claim unobserved behavior as a pass.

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
  with fake services, not yet verified on Windows runtime.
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
| Tray | **available — owner-reported** | Owner physically observes the icon in the bottom-right hidden/overflow area and reports tray functionality usable. Automated logs still show `tray_set` Failure and UIA finds 0 `ToolbarWindow32`. Remaining: physical hide/unhide/expand and tray menu Open/Quit interaction plus automated evidence, and diagnose why `tray_set` fails while the icon exists. Opt-in diagnostics, standalone Win32 tray probe, and exact session-1 steps are in `docs/windows-l3-verification-runbook.md`; Windows runtime results have not been collected yet. |
| Global shortcut | **partial** | Registered and owner physical presses produced `global_shortcut` plus queued hide/show logs; independent intermediate minimized/iconic state capture is missing. |
| Clipboard capture | **pass** | 11 external changes captured in memory through #172 change events; raw evidence preserves representative tokens and history #11 rather than every token name. |
| Clipboard write-back | **partial / unverified independent witness** | `clipboard_write outcome=Success` logs exist, but the later independent readback is the same token preselected by the worker, and no write-moment observation exists. |
| Clipboard JSON persistence | **failed** | App logs `file write failed`; same-env/path standalone fsprobe succeeds, no `history.json`, schema/restart unverified; runtime cause on Windows is unresolved. |
| Notification send | **unavailable in raw run; fallback runtime unverified** | Raw explicit upstream rejection: `Windows toast action buttons are not supported; send without actions`. Follow-up code retries identical content with `actions=[]` only after that exact message; fake-service logic tests pass on Linux, Windows runtime delivery still unverified. |
| Toast click/action | **unverified** | No toast/action observed; packaged COM activator and registered AUMID not probed; runtime records `notification_events=false`. |
| Window hide/show | **partial** | Queued logs and pre-cycle `show/unminimize=true`, but no independent intermediate/restored iconic state capture. |
| Timer poll fallback | **unavailable on Windows** | Raw timer probe `handle=0`, 0 ticks; Windows timer FFI failure needs true-machine reproduction. The app-side fallback/race logic is locally tested on Linux only. |
| Quit intent | **local logic tested; Windows runtime unverified** | Code now wires `QuitIntentSource` to host options; tray menu Quit / host-drain exit still needs Windows interaction evidence. |

Remaining Windows true-machine work: tray hidden/overflow capture, show/unhide
and menu Open/Quit; persistence diagnosis and restart/schema; actionless
notification fallback validation, toast click/action and COM/AUMID evidence;
shortcut/show intermediate iconic captures; clipboard readback from a different
baseline at write time; timer FFI reproduction; quit-intent host drain; actual
OS window state capture. Exact commands, artifact paths, physical/automated
separation, and optional/extra-configuration boundaries are in
`docs/windows-l3-verification-runbook.md`.
Upstream MoUI candidates include Windows tray creation, toast action support /
notification event source, Windows timer FFI, file-service behavior, and
COM activator/AUMID registration; those are recorded as pending owner
decisions in `docs/evidence/moui-issues.md`, not filed by this work.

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
  PID/timeline evidence, owner tray observation, static tray diagnosis, local
  follow-up validation, and remaining gaps.
- `docs/evidence/windows/final/`: raw Windows logs, screenshots, UIA dumps,
  package/env facts, timer/fs probes, and rerun artifacts.
- `docs/evidence/report.md`: historical Linux 0.11.2 evidence report, clearly
  distinguished from the current Windows 0.11.3 evidence.
- `docs/evidence/moui-issues.md`: closed MoUI issues plus Windows L3 upstream
  gaps awaiting owner decision.
- `docs/windows-l3-handoff.md`: current status after the owner's Windows round
  and remaining true-machine retest checklist; WinBot was not contacted.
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

No MoUI repository files, issues, or PRs were modified/opened by this task;
no WinBot handoff was sent.
