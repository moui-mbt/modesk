# MoUI 缺口 issue 清单

本轮在 `wzzc-dev/MoUI` 提交了 5 个 open issue，未修改 MoUI 主仓、未提 PR。
这些 issue 的证据都来自本 spike 的 Linux X11 实跑与源码核对；MoUI 依赖版本为
`0.11.2`，核对源码 HEAD 为
`ea3fd50fd2d7c7f06c8ed5c6a0248e01f0791a45`。

| Issue | 标题 | 对应缺口 | 关键证据 |
| --- | --- | --- | --- |
| [#170](https://github.com/wzzc-dev/MoUI/issues/170) | Linux tray: dbusmenu lacks `EventGroup`, so XFCE menu actions never reach `TrayEventSource` | XFCE 物理点击菜单项调用 `EventGroup`，MoUI 只声明/处理 `Event`，返回 `UnknownMethod` | `docs/evidence/linux/final/dbus-monitor.log`、`tray-dbusmenu-events.txt`、`screen-after-physical-quit-click.png` |
| [#171](https://github.com/wzzc-dev/MoUI/issues/171) | `WindowControlSource` cannot request show/unminimize, so tray Open and notification activation cannot restore a minimized window | app-facing `WindowControlRequest` 无 show/unminimize；`Restore` 只清 maximize/fullscreen | `docs/evidence/linux/final/app.log` 的 `MODESK_LIMIT window_show`、`screen-tray-open-via-event.png` |
| [#172](https://github.com/wzzc-dev/MoUI/issues/172) | Add clipboard change events/subscriptions instead of forcing app-side polling | `ClipboardServices` 只有 read/write；无 `ClipboardEventSource`，历史采集只能 timer poll | `docs/evidence/linux/final/app.log` 的 `MODESK_EVENT clipboard_read`、`history.json` |
| [#173](https://github.com/wzzc-dev/MoUI/issues/173) | Expose an app-facing quit intent for tray actions; `TrayEvent` only carries raw action ids | tray action 只给原始 id，应用需要宿主入口注入 quit 回调 | `docs/evidence/linux/final/app.log` 的 `MODESK_TRACE tray_quit`、`linux_skia/main.mbt` |
| [#174](https://github.com/wzzc-dev/MoUI/issues/174) | Linux GlobalShortcuts portal activation/timeout collapses to generic `Rejected` instead of explicit `Unavailable` | portal 激活超时未归类为 unavailable，app 只看到 generic `Rejected` | `docs/evidence/linux/final/global-shortcut-portal.txt`、`dbus-monitor.log`、`app.log` |

## 补充说明

- Windows toast action buttons 当前显式拒绝（`docs/platform-notes-windows.md`），
  这属于 MoUI 已记录的 Windows 限制；本轮未在 Windows 真机复现，交由 WinBot
  在 `docs/windows-l3-handoff.md` 中验证并记录实际失败码。
- macOS 的 `clipboard` 仍是 `planned`；本轮未运行 macOS，未对 macOS 行为提 issue。
- Linux 实跑中 `MODESK_RESULT shortcut_register outcome=Rejected ...` 的具体触发链：
  `org.freedesktop.portal.Desktop` 只是 activatable、没有 owner，MoUI 发
  `GlobalShortcuts.CreateSession` 后无回复，5 秒外部探针退出 124。
