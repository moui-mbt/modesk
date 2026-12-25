# MoUI issue 与上游缺口清单

## 历史 Linux 0.11.2 issue 的当前状态

下表记录 2026-12-24 Linux X11/XFCE 证据对应的 MoUI issue；当时 MoUI 依赖为
`wzzc-dev/moui@0.11.2`，核对源码 HEAD 为
`ea3fd50fd2d7c7f06c8ed5c6a0248e01f0791a45`。这些 issue **当前均已关闭**，
`0.11.3` 已于 2026-12-25T00:06:02Z 发布，当前 `wzzc-dev/MoUI` 的 open issues
数量为 **0**。本轮没有修改 MoUI 主仓，也没有新建/重开 MoUI issue 或 PR。

| Issue | 历史缺口 | 当前状态与边界 | 历史证据 |
| --- | --- | --- | --- |
| [#170](https://github.com/wzzc-dev/MoUI/issues/170) | Linux tray dbusmenu 缺 `EventGroup`，XFCE 物理菜单项点击返回 `UnknownMethod` | 已关闭；相关修复随 0.11.3 发布，但 Linux 0.11.3 未在本任务重跑 | `docs/evidence/linux/final/dbus-monitor.log`、`tray-dbusmenu-events.txt`、`screen-after-physical-quit-click.png` |
| [#171](https://github.com/wzzc-dev/MoUI/issues/171) | `WindowControlSource` 无 show/unminimize，tray Open / notification Opened 无法恢复最小化窗口 | 已关闭；0.11.3 提供 `show()` / `can_show()`。Windows L3 有 queued 日志和 pre-cycle 能力，但缺中间/恢复后 iconic 状态独立捕获，仍是 Windows partial，不是复开旧 issue | `docs/evidence/linux/final/app.log` 的 `MODESK_LIMIT window_show`、Windows final report |
| [#172](https://github.com/wzzc-dev/MoUI/issues/172) | clipboard 只有 read/write，无变化事件源，采集只能 timer poll | 已关闭；0.11.3 的 change events 在 Windows 捕获 11 次外部变化，Linux 0.11.3 未重跑 | `docs/evidence/linux/final/app.log`、Windows `clipboard-*.txt` / UIA |
| [#173](https://github.com/wzzc-dev/MoUI/issues/173) | tray action 只给原始 id，无 app-facing quit intent | 已关闭；0.11.3 提供 `QuitIntentSource`。MoDesk 已接线并在 Linux 本地逻辑测试 host drain/fallback；Windows tray Quit 运行时仍待验证 | `docs/evidence/linux/final/app.log`、`app/app_test.mbt`、`windows_skia/main.mbt` |
| [#174](https://github.com/wzzc-dev/MoUI/issues/174) | Linux GlobalShortcuts portal 激活/超时折叠为 generic `Rejected` | 已关闭；相关修复随 0.11.3 发布，Linux 0.11.3 portal 行为未在本任务重跑 | `docs/evidence/linux/final/global-shortcut-portal.txt`、`dbus-monitor.log` |
| [#175](https://github.com/wzzc-dev/MoUI/issues/175) | External-consumer spike (MoReader) 的 scaffold → package → verify adoption gaps | 已关闭；不属于 MoDesk Windows L3 运行结果 | MoUI release/issue 记录 |

历史 Linux 报告 `docs/evidence/report.md` 保留的是 **0.11.2** 证据；不能把这些
历史 Linux pass 或旧缺口写成 0.11.3 重跑结果。当前 Windows L3 证据在
`docs/evidence/windows/final/report.md`。

## Windows L3 新发现：尚未在 MoUI 登记的上游候选

以下项按当前证据降级登记，供 owner 决定是否后续向 MoUI 开 issue；本轮只做
MoDesk 侧文档、缺口表和可静态验证的代码/诊断准备，没有触碰 MoUI 主仓。

1. **Windows tray `tray_set` 返回 Failure，但 owner 观察到图标存在且托盘可用。**
   原始日志是 `tray_set outcome=Failure code=platform-error message=Windows
   tray item could not be created`，UIA 查询 `ToolbarWindow32` 为 0；Windows 11
   的 overflow 图标不一定能被该 UIA 查询发现，因此 UIA 0 不能证明图标不存在。
   owner 在真机右下角隐藏/overflow 区看到图标并报告托盘功能可用，这是 owner
   物理观察，不是仓库内自动截图/点击日志。只读源码静态推断：MoUI Windows channel
   把 native 返回值 0 映射为这条 generic message；`windows_tray.cpp` 对空
   id/title、actions blob 无效、图标加载失败或 `Shell_NotifyIconW` 返回 FALSE
   都返回 0；本地非 Windows 探针确认 MoDesk 的 32 字节 actions blob、ASCII
   id/label/tooltip 和无 icon 路径编码正确。最可疑仍是 host pump/首帧前
   `tray_set` 导致的 `Shell_NotifyIconW` 时机问题，但根因未在 Windows 运行时
   证实。MoUI 公共 API 只返回 outcome/code/message，不暴露 native return 或
   `GetLastError`；仓库已准备 `MODESK_TRAY_DIAGNOSTIC=1` early/delayed 日志、
   独立 `tools/windows_tray_probe` Win32 探针以及
   `docs/windows-l3-verification-runbook.md`。这些尚未在 Windows 执行；待真机
   记录 native return / `GetLastError` 并比较提前调用与延迟重试，再决定是否开
   MoUI issue。
2. **Windows toast action buttons 不支持。**
   MoUI 0.11.3 Windows channel 在发送前明确返回
   `Windows toast action buttons are not supported; send without actions`，
   因此原始带 `open` action 请求没有 toast。MoDesk 后续已只在匹配该精确消息时
   自动重试无 action 的同内容通知（仅本地 fake 测试）；Windows 运行时和
   AUMID/COM 证据仍待重测，执行命令与证据路径见运行手册 2.5 节。action button
   支持本身仍属 MoUI 上游候选。
3. **Windows notification event source 未提供。**
   原始 init 记录 `notification_events=false`，没有可观测的通知事件投递路径；
   这是否为 MoUI 设计缺口需 owner 决定是否登记，不能推测内部 source 的具体
   实现值。没有 toast 可点击，toast click/action 仍 unverified。
4. **Windows timer FFI 失败。**
   `timer-probe.txt` 原始结果为 `handle=0`, `nonzero=false`, 3.03s 内 0 ticks。
   静态源码诊断指向 FFI 参数序/ABI 问题，但该 ABI 细节不能从 committed raw
   evidence 在 Linux 本地复验，必须在 Windows 真机重现后再确认和决定上游修复。
   仓库新增 `tools/windows_timer_probe`，分别走 raw FFI 与公开
   `windows_timer_source()`，但尚未在 Windows 执行；MoUI 公共 timer API
   不暴露 native handle，故 public 输出只记录 cleanup/ticks/elapsed，不编造
   native 返回值。MoUI 源码未被本任务修改。
5. **app 内 JSON `file write failed`，standalone fsprobe 同 env/path 成功。**
   app 日志 `history_persist outcome=Failure code=unavailable message=file write
   failed`，未产生 `history.json`；同 session/env/path 的 MoonBit fsprobe
   成功写入 77 字节。根因（host file service、路径、编码、权限或 session）
   尚未隔离，不能断言是 MoUI bug；这是 Windows 真机待诊断项。
6. **AppIdentity/AUMID 仅为配置，打包 COM activator/AUMID 未独立探针。**
   `environment.txt` 记录配置 `dev.moui.modesk`，`moui-package-windows.txt`
   记录 `manifest validation skipped (validator script not found)`。当前没有
   原始证据证明 AUMID 已注册或 packaged COM activator 存在；该项为 packaging /
   MoUI 上游候选，需在 Windows 真机独立核验，不能写成 confirmed failure 或
   confirmed registration。

## 非上游、仍需 Windows 真机验证的 MoDesk 证据缺口

- Tray：自动捕获隐藏/overflow 图标，物理展开/显隐，以及托盘菜单 `Open` / `Quit`
  的真实交互与事件证据；`tray_set` Failure 诊断另行进行。可执行诊断、独立
  Win32 探针及明确输出路径已写入 `docs/windows-l3-verification-runbook.md`
  第 1–3 节，当前仍只是准备，没有 Windows 运行结果。
- Global shortcut / window state：`Registered` 与 owner 物理按键事件、queued
  hide/show 日志已有；缺 hide 与 show 之间及恢复后的 `IsIconic`/窗口状态独立捕获。
  `Model.visible` 只表示 intent，不表示 OS 实际窗口状态。
- Clipboard write-back：有 `clipboard_write outcome=Success` 命令日志，但独立
  readback 是 worker 预先写入的同一个 rerun4 token，且未观察写入瞬间；需从不同
  baseline token 出发，在点击前后独立读取并见证写入。
- Clipboard persistence：同项 5，需要修复/诊断运行时失败，并验证
  `history.json` 创建、schema/顺序/去重/limit 与重启恢复；不能在 Linux 声称已修。
- Notification send/click/action：原始 action 请求失败和后续 actionless 重试都
  需要在 Windows 运行时复测；仍需独立 AUMID 注册/COM activator 探针和通知事件
  投递证据。
- Timer fallback：MoDesk 已实现真正 fallback 与 stale poll 防护并仅在 Linux
  本地 fake 测试；Windows 上事件可用/不可用与 timer tick 行为仍待真机验证。
  运行手册第 4 节提供 raw/public probe 的会话 1 命令；fallback 尚无 Windows
  强制关闭 events 的运行时路径。
- Quit intent：已接 `QuitIntentSource` 并在 Linux 本地 fake 测试 host drain /
  fallback；Windows 托盘菜单 Quit 与 host drain 退出仍待真机交互。诊断模式
  `MODESK_DIAG host_run_returned` 可区分 host drain 与注入 callback fallback，
  具体操作见运行手册第 3 节。

macOS 的 clipboard 在 0.11.2 历史文档中仍为 `planned`；本轮未运行 macOS。
