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
| [#172](https://github.com/wzzc-dev/MoUI/issues/172) | clipboard 只有 read/write，无变化事件源，采集只能 timer poll | 已关闭；0.11.3 的 change events 在 Windows 此前捕获 11 次外部变化，本轮诊断又记录 12 次 `changed=true`；Linux 0.11.3 未重跑 | `docs/evidence/linux/final/app.log`、Windows `clipboard-*.txt` / UIA、本轮 stdout |
| [#173](https://github.com/wzzc-dev/MoUI/issues/173) | tray action 只给原始 id，无 app-facing quit intent | 已关闭；0.11.3 提供 `QuitIntentSource`。MoDesk 已接线并在 Linux 本地逻辑测试 host drain/fallback；Windows tray Quit 运行时仍待验证 | `docs/evidence/linux/final/app.log`、`app/app_test.mbt`、`windows_skia/main.mbt` |
| [#174](https://github.com/wzzc-dev/MoUI/issues/174) | Linux GlobalShortcuts portal 激活/超时折叠为 generic `Rejected` | 已关闭；相关修复随 0.11.3 发布，Linux 0.11.3 portal 行为未在本任务重跑 | `docs/evidence/linux/final/global-shortcut-portal.txt`、`dbus-monitor.log` |
| [#175](https://github.com/wzzc-dev/MoUI/issues/175) | External-consumer spike (MoReader) 的 scaffold → package → verify adoption gaps | 已关闭；不属于 MoDesk Windows L3 运行结果 | MoUI release/issue 记录 |

历史 Linux 报告 `docs/evidence/report.md` 保留的是 **0.11.2** 证据；不能把这些
历史 Linux pass 或旧缺口写成 0.11.3 重跑结果。当前 Windows L3 证据在
`docs/evidence/windows/final/report.md`。

## Windows L3 本轮复验后的 MoUI 上游候选（仍未登记）

以下候选依据 2026-12-26 Windows 真机诊断轮的 raw 证据更新，供 owner 决定是否
后续向 MoUI 开 issue。本轮没有触碰 `wzzc-dev/MoUI`，没有新建/重开 MoUI issue
或 PR。

1. **Windows timer FFI 参数序/ABI 缺口已在真机 raw/public 探针复现。**
   raw 模式 `PROBE_EXIT=0`、`start_handle_nonzero=true`（2440028526048），但
   3015 ms 内 `result_ticks=0`、`cancel_called=false`；public 模式
   `PROBE_EXIT=0`、`cleanup_returned_some=true`，但 3016 ms 内
   `result_ticks=0` 且 `post_cancel_ticks=0`。public API 不暴露 native handle，
   cleanup closure 不代表 native timer 已启动；raw 非零 handle 也不等于
   ticks 证明。该轮复现了 timer FFI 缺口，0 ticks 不能写成通过。MoDesk 的
   fallback/race 只在 Linux fake tests 中覆盖，Windows 尚无强制 events
   unavailable 的验证路径。是否开上游 issue 仍待 owner 决定。
2. **Windows toast action buttons 仍不可用。**
   MoUI 0.11.3 Windows channel 保留 12 次精确拒绝：`notification_send
   outcome=Failure ... Windows toast action buttons are not supported; send
   without actions`。MoDesk 仅在该精确消息后尝试 `actions=[]`，本轮 12 次均记录
   `notification_fallback outcome=Success`，证明自动日志路径成功，但不证明
   toast 显示、点击或事件投递。具名 action button 支持仍属 MoUI 上游候选；
   owner 尚未决定是否登记新 issue。
3. **Windows notification event source / 事件投递仍缺证据。**
   本轮 init 仍记录 `notification_events=false`，stdout 没有 notification event；
   actionless fallback Success x12 仅是自动发送日志，不是 display/click/event
   delivery 证据。是否属于 MoUI 设计缺口需 owner 决定登记，不能推测内部 source
   实现值；AUMID/COM 也仍待独立探针。
4. **Windows tray generic failure/icon/timing 仅诊断，根因未证明。**
   此前 raw 日志保留 `tray_set outcome=Failure code=platform-error message=Windows
   tray item could not be created` 与 UIA `ToolbarWindow32=0`；owner 此前物理观察
   到 overflow 图标并报告托盘可用。本轮同一真机 session 1 的诊断记录 early
   `tray_set`（47 ms）与 delayed `tray_set_delayed`（1625 ms）均为 Success，
   raw probe 的 `NIM_ADD`/`NIM_MODIFY`/`NIM_DELETE` 均 TRUE、
   `get_last_error=0`。旧 Failure 本轮未复现；MoUI public API 不暴露 native
   return 或 `GetLastError`，源码映射 native 0 到 generic message，host pump
   前调用时机只是候选假设，根因仍未证明。本轮未改 MoUI，物理 overflow/Open/Quit
   仍 Unverified；是否登记 issue 由 owner 决定。
5. **app 内 JSON persistence：本轮 pass，早期 app-file behavior 仍待决定。**
   本轮 `history_persist outcome=Success` items 1–8，JSON inspect 为
   `schema_version=1`、8 entries、`duplicate_count=0`，重启
   `history_load outcome=Success items=8` 且 exit 0。此前
   `history_persist outcome=Failure ... file write failed` 与无 `history.json`
   的 raw 证据仍保留，本轮构建未复现该失败；旧 app/host file service 行为未被
   重新归因，不能断言已修复或属于 MoUI bug。是否开 issue 仍待 owner 决定。
6. **AppIdentity/AUMID 仅为配置，打包 COM activator/AUMID 未独立探针。**
   `environment.txt` 记录配置 `dev.moui.modesk`，`moui-package-windows.txt`
   仍记录 `manifest validation skipped (validator script not found)`。没有原始
   证据证明 AUMID 已注册或 packaged COM activator 存在；该项仍为 packaging /
   MoUI 上游候选，需额外 Windows 探针，不能写成 confirmed failure 或
   confirmed registration。

## 非上游、仍需 owner 物理/额外探针的 MoDesk 证据缺口

- Tray：本轮自动诊断已完成 early/delayed Success 与 raw Add/Modify/Delete
  TRUE/error 0；剩余 owner 物理操作是 overflow 展开/收起、托盘菜单 `Open` /
  `Quit` 截图与事件证据。旧 `tray_set Failure` 本轮未复现，根因仍未证明。
- Global shortcut / window state：`Registered` 与此前 owner 物理按键事件、queued
  hide/show 日志已有；本轮未按键，仍缺 hide 与 show 之间及恢复后的
  `IsIconic`/窗口状态独立捕获。`Model.visible` 只表示 intent，不表示 OS 实际状态。
- Clipboard write-back：本轮 before readback 独立匹配 Baseline，`#2` Target
  已就绪；owner 未物理点击 `Copy back #2`，缺 write 日志与 Baseline→Target
  after-readback。此前 rerun4 独立 readback 是预置同 token，不能证明改写。
- Clipboard persistence：本轮 automatic pass（schema/entries/duplicate/restart）；
  保留“不能由本轮推断早期 file write failed 根因已修复”的边界。
- Notification send/click/action：本轮 12 次 action Failure 与 12 次 actionless
  fallback Success 已记录；剩余 owner 物理 toast 显示/点击/event delivery 证据，
  以及 AUMID 注册/COM activator 独立探针。
- Timer fallback：raw/public probes 已复现 0 ticks FFI 缺口；MoDesk fallback
  与 stale-poll 防护只被 Linux fake tests 覆盖，Windows 上事件不可用分支尚无
  可执行强制路径。
- Quit intent：已接 `QuitIntentSource` 并进行 Linux fake 测试；本轮
  `CloseMainWindow=True`、exit 0 后观察到 `MODESK_DIAG host_run_returned`，但
  没有 tray Quit 事件/`tray_quit` 行。owner 物理托盘菜单 Quit 与 host drain
  仍未验证。

macOS 的 clipboard 在 0.11.2 历史文档中仍为 `planned`；本轮未运行 macOS。
