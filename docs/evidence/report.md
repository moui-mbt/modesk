# MoDesk spike 证据报告（Linux 0.11.2 历史基线）

- 日期：2026-12-24（Asia/Shanghai）
- 仓库：`moui-mbt/modesk`
- MoUI 依赖：`wzzc-dev/moui@0.11.2`
- 本地核对源码 HEAD：`ea3fd50fd2d7c7f06c8ed5c6a0248e01f0791a45`
- CLI：`moui 0.11.2`（可直接运行，无 fallback 摩擦）

> **历史基线说明（2026-12-25 更新）**：本页保留 2026-12-24 在 Linux
> X11/XFCE 上用 MoUI 0.11.2 采集的历史证据。当前仓库 pin 已升级为 MoUI
> 0.11.3；Windows L3 的当前证据在
> `docs/evidence/windows/final/report.md`，其中 2026-12-26 诊断轮已通过
> Mac Bot handoff 交由 WinBot 完成自动步骤；owner 物理项仍 Unverified。MoUI
> #170/#171/#172/#173/#174/#175
> 均已关闭，0.11.3 已发布，当前 MoUI open issues 为 0；其中 #170/#171/#172/#174
> 的相关修复已随 0.11.3 发布，但本轮没有重跑 Linux 0.11.3，因此本页历史
> pass 不能当作 0.11.3 的回归结果。

## 结论

MoDesk spike 已在真实 Linux X11/XFCE 桌面会话上跑通并留下证据：

- tray 的 SNI 注册、图标可见性、XFCE 菜单弹出（`MenuOpened`）和直调 D-Bus
  `Event` 的 Open/Quit 事件都到达了 app；
- XFCE 物理点击菜单 Quit 时调用 `EventGroup`，MoUI 返回 `UnknownMethod`，
  这是可复现的 MoUI 缺口（#170），没有被伪装为成功；
- 剪贴板轮询、历史去重/有界持久化、物理点击列表回写剪贴板端到端通过；
- 剪贴板变化发送 Dunst 真实 toast，物理点击/关闭产生 `Opened`/`Dismissed`；
- 全局快捷键在宿主上不可用：portal 无 owner、激活超时，MoUI 返回 generic
  `Rejected`，未观测到真实 `Ctrl+Shift+D` 事件（#174），handler 只在单测中验证；
- 本页历史基线没有验证 Windows 与 macOS，不要与本页 0.11.2 Linux 证据合并
  成同一轮验证。后续 Windows 真机 L3 由 owner 在 LAPTOP-9MQ4MLTN 完成并推送
  PR #2，2026-12-26 诊断轮通过 Mac Bot handoff 交由 WinBot 自动取证；当前证据
  和 owner 物理 Unverified 边界见 `docs/evidence/windows/final/report.md`。

所有探针日志、D-Bus 记录、持久化 JSON、截图和命令输出都在
`docs/evidence/`。本报告中的“通过”只覆盖证据明确展示的行为，不覆盖未运行平台。
本页仅覆盖 0.11.2 Linux 历史基线；Linux 0.11.3 未重跑。

## 宿主事实

来自 `docs/evidence/linux/final/environment.txt`：

- OS：Ubuntu 24.04.3 LTS，kernel `6.8.0-147-generic`。
- 桌面：XFCE 4.18.4（`xfce4-session` / `xfwm4` / `xfce4-panel`），X11 显示
  `DISPLAY=:20`，Xvnc `1280x800`；session bus 为
  `unix:path=/run/user/1000/bus`。这是真实 Linux 桌面会话（VNC 虚拟屏幕），
  **不是物理显示器或裸机硬件**。
- 通知守护进程：Dunst 1.9.2，配置 `docs/evidence/linux/dunstrc`。
- 剪贴板工具：xclip 0.13。
- 工具链：Moon `0.1.20261126 (ccd306a)`、moonc `v1.0.0-rc1+3c0520448`、
  moonrun `0.1.20261126`、gh `2.45.0`。
- 桌面 portal：`org.freedesktop.portal.Desktop` 仅列在 activatable names 中，
  无 owner；`org.freedesktop.impl.portal.desktop.gtk` 同为 activatable。
- Vulkan 链接 shim：`/home/chuang/.local/lib/libvulkan.so -> /usr/lib/x86_64-linux-gnu/libvulkan.so.1`。

补充：本地 MoUI 源码矩阵与任务概述略有版本差异。按历史 HEAD `ea3fd50` 的
`docs/desktop-services.md`：Linux `tray` / `global_shortcuts` / `clipboard`
为 `degraded`、`notifications` 为 `available`；Windows `tray` /
`notifications` / `global_shortcuts` / `clipboard` 均为 `degraded`；macOS
`clipboard` 为 `planned`，`tray` / `notifications` / `global_shortcuts` 已标记
`available`。这些是 0.11.2 历史记录；当前 Windows 0.11.3 的能力与证据缺口以
`docs/evidence/windows/final/report.md` 和
`checks/desktop-capabilities.json` 为准。

## 构建与 agent 门禁

证据在 `docs/evidence/commands/`，全部 exit code 0：

| 命令 | 结果 | 文件 |
| --- | --- | --- |
| `moon check --target native` | pass | `docs/evidence/commands/moon-check-native.txt` |
| `moon check --target wasm-gc` | pass | `docs/evidence/commands/moon-check-wasm-gc.txt` |
| `moon test --target native` | 12/12 pass | `docs/evidence/commands/moon-test-native.txt` |
| `moon build --target native` | pass，产物 `linux_skia.exe` | `docs/evidence/commands/moon-build-native.txt` |
| `moon build web_wasm --target wasm-gc` | pass，产物 `web_wasm.wasm` | `docs/evidence/commands/moon-build-web-wasm-gc.txt` |

`moui agent` 证据在 `docs/evidence/moui-agent/`：

- `cli-and-capabilities.txt`：`moui --version` = `0.11.2`，agent 工具版本 0.11.2，
  `agent.validate` / `agent.test` / `agent.screenshot` 等可用。
- `doctor.txt`：MoonBit/Skia/Node pass；无 active Wayland display（warn）；
  MSVC/Xcode/Android/HarmonyOS 因当前平台跳过。
- `describe.txt`、`inspect.txt`：语义树与 runtime 检查；节点/动作清单来自共享 app。
- `screenshot.txt`、`agent-screenshot.png`：Skia 静态快照。该快照使用默认空环境，
  画面明确显示 tray/shortcut/clipboard/history 的 `Unavailable`，是失败关闭证据，
  不冒充宿主实跑证据。
- `test.txt`、`validate.txt`：12/12 tests、doctor/build/test checks pass。
- `package.txt`：`moui package --json` 成功，清单平台为 `web`、`linux`；
  没有 Windows/macOS 平台包。

### 失败关闭与单测覆盖

`app/app_test.mbt` 与 `app/history_test.mbt` 共 12 个测试。测试日志同时证明：

- tray `set` 成功/`Failure(unavailable)` 都映射到显式 UI 状态；
- tray Open 进入“show intent unavailable”分支，Quit 调用注入的 quit；
- shortcut 事件 handler 在 visible 时请求 minimize，在 hidden 时遇到 show gap；
- shortcut 注册 `Failure(unavailable)` 与 `Rejected(key is not valid)` 都显式呈现；
- notification `Action(open)` 也进入 show gap；
- clipboard read `Unavailable`（`X11 clipboard absent`）显式记录；
- 历史 JSON 往返、版本校验、坏 JSON 拒绝、合并/去重/截断逻辑。

这些是逻辑覆盖，不是宿主事件证据；宿主证据见下文。

## 逐能力结果（MoUI 0.11.2 Linux 历史基线）

### Tray

**历史状态：部分通过（MoUI 0.11.2，Linux X11/XFCE）。**

已验证：

1. `MODESK_RESULT tray_set outcome=Success`；SNI 注册路径
   `:1.6193/org/kde/StatusNotifierItem/moui_3162383765` 出现在
   `dbus-monitor.log`，XFCE 面板右上角显示 MoDesk 图标
   （`screen-tray-menu-physical.png`）。
2. 用真实 XFCE 面板菜单交互打开菜单，画面显示 `Open` / `Quit`
   （`screen-tray-menu-physical.png`）；`com.canonical.dbusmenu` 收到
   `AboutToShowGroup([0])`（`dbus-monitor.log:3531`），app 日志：
   `MODESK_EVENT tray id=modesk-tray kind=MenuOpened`。
3. 物理点击 Quit：XFCE 调用 `EventGroup(id=2, "clicked")`；MoUI 返回
   `org.freedesktop.DBus.Error.UnknownMethod: No such method “EventGroup”`
   （`dbus-monitor.log:4357-4367`、`tray-dbusmenu-events.txt`）。app 继续运行，
   `screen-after-physical-quit-click.png` 显示窗口仍在。这是 #170。
4. 直调 D-Bus `Event(id=1)` 成功；app 收到
   `MODESK_EVENT tray id=modesk-tray kind=Action action=open`，并记录
   `MODESK_LIMIT window_show reason=tray Action open ... WindowControlSource has no show/unminimize intent`。
   `screen-tray-open-via-event.png` 的窗口内事件列表显示
   `tray Action open -> visible intent requested (MoUI show gap)` 与
   `tray MenuOpened observed`。这是 #171。
5. 直调 D-Bus `Event(id=2)` 成功；app 收到
   `MODESK_EVENT tray ... kind=Action action=quit` 和
   `MODESK_TRACE tray_quit`，随后进程干净退出（`app.log` 最后两行）。
   这是通过宿主入口注入的 `quit=() => @env.exit(0)`；MoUI 没有 app-facing
   quit intent（#173）。

历史基线未验证：物理点击 Open/Quit leaf 在 MoUI 0.11.2 侧因 `EventGroup`
缺失无法到达 app；macOS tray。Windows tray 不在本页 0.11.2 Linux 基线内：
当前 Windows 0.11.3 诊断轮记录 early/delayed `tray_set` Success，raw probe
`NIM_ADD`/`NIM_MODIFY`/`NIM_DELETE` TRUE 且 `get_last_error=0`；此前
`tray_set Failure` 未复现且根因未证明，owner 物理 overflow/Open/Quit 仍
Unverified，详见 Windows final report。

### Global shortcuts

**历史状态：宿主上不可用/未验证（MoUI 0.11.2，Linux X11/XFCE）。**

1. 启动时调用 `global-shortcut.register` 注册 `Ctrl+Shift+D`。
2. `org.freedesktop.portal.Desktop` 在 bus name 列表中是 activatable 但没有
   owner（`environment.txt`、`global-shortcut-portal.txt`）。
3. `dbus-monitor.log:60-66` 记录 MoUI 发
   `org.freedesktop.portal.GlobalShortcuts.CreateSession` 与
   `handle_token=moui_shortcut_1`，D-Bus 请求激活
   `xdg-desktop-portal.service`，但没有收到方法回复。
4. 外部 5 秒 portal 激活探针 exit=124
   （`global-shortcut-portal.txt`）。
5. App 收到：
   `MODESK_RESULT shortcut_register outcome=Rejected reason=global shortcut registration failed`
   （`app.log`）。这丢失了 portal 激活/超时的原因分类，见 #174。
6. 整个 run 没有 `MODESK_EVENT global_shortcut`，也没有真实 `Ctrl+Shift+D` 按键
   事件。因此“触发时切换显示/隐藏”在宿主上未验证；handler 分支仅在
   `moon test` 中覆盖。

历史基线未验证：macOS Carbon 热键。当前 Windows 0.11.3 证据见 final report：
`RegisterHotKey` 已 Registered，owner 物理按键产生事件和 hide/show queued
日志；本轮诊断未按键，仍缺少中间 minimized/iconic 与恢复后状态的独立捕获，
因此保持 partial。

### Clipboard history

**历史状态：通过（MoUI 0.11.2，Linux X11/XFCE）。**

1. MoUI 没有剪贴板变化事件（#172），app 用 timer 每 250 ms 轮询
   `clipboard().read_text()`。
2. 最终 `history.json` 含 5 个探针 token（`ALPHA`…`EPSILON`，日期
   `2026-12-24`）加一个 `moonbitlang/core/async ` 条目，按最新在前排列：
   `EPSILON`、`DELTA`、`GAMMA`、`BETA`、`ALPHA`、`moonbitlang/core/async `。
   schema 为 `{"schema_version":1,"entries":[...]}`。
3. `app.log` 记录启动恢复 `history_load outcome=Success items=5`，随后
   轮询捕获两次变化（`MODESK_EVENT clipboard_read changed=true sequence=1/2`），
   每次写 JSON 成功（`history_persist outcome=Success items=5/6`），
   最终持久化 6 条（limit=8）。
4. 有界/去重由 `app/history_test.mbt` 覆盖：最新在前、重复项前置、空白拒绝、
   截断到 limit、schema 版本检查、坏 JSON 拒绝。
5. 用真实窗口点击 `Copy back #2`（`DELTA`）回写：`MODESK_TRACE clipboard_write`
   和 `MODESK_RESULT clipboard_write outcome=Success item_chars=42`；
   `screen-history-writeback.png` 显示状态 `History item written back to clipboard`
   以及事件 `clipboard writeback succeeded: ...DELTA...`。

历史基线未验证：macOS clipboard（0.11.2 文档仍为 `planned`）。剪贴板回写的
外部 `xclip` 值未单独落盘，本历史页只以 app 日志 + 截图作为可点击回写证据。
当前 Windows 0.11.3 诊断轮记录：12 次 `changed=true` 事件捕获，capture 保持
pass；`history_persist` items 1–8、JSON schema 1/8 entries/duplicate 0、重启
`history_load` items=8，persistence 本轮 pass；此前 rerun4 readback 是预置
同 token，本轮 `Copy back #2` 未被物理点击，write-back 仍 partial。不要把本页
Linux pass 延伸成 Windows pass。

### Notifications

**历史状态：通过发送、真实 toast 展示、默认点击与关闭事件（MoUI 0.11.2，Linux X11/XFCE）；具名 `open` action 的物理激活未单独验证。**

1. 剪贴板变化触发两次通知；`app.log`：
   `MODESK_TRACE notification_request id=modesk-clipboard-1/2 reason=clipboard-changed action=open` 与
   `MODESK_RESULT notification_send outcome=Success id=...`。
2. `dbus-monitor.log:173-199` 和 `:3401-3422` 显示真实
   `org.freedesktop.Notifications.Notify`，应用名 `dev.moui.modesk`，标题
   `MoDesk clipboard changed`，body 为历史条目，actions 数组为
   `"default"` + `"open", "Open MoDesk"`。Dunst 返回 notification id 4、5。
3. `screen-toast-epsilon.png` 和 `toast-epsilon-crop.png` 显示两条真实 Dunst
   toast，含 `Saved to history #1/#2` 与探测 token。
4. 真实指针点击 toast 后，D-Bus 记录
   `ActionInvoked(uint32 5, "default")` + `NotificationClosed(5, 2)`
   （`dbus-monitor.log:3457-3463`）以及 id 4 的对应信号
   （`:3502-3508`）。app 日志记录对应
   `MODESK_EVENT notification ... kind=Opened`、
   `MODESK_LIMIT window_show reason=notification Opened ...` 与
   `kind=Dismissed`；`screen-toast-action.png` 显示 `Dismissed` 与事件列表。
5. `screen-toasts-cleared.png` 显示 toast 已清除、app 状态与事件保持显式。

历史基线未验证：`ActionInvoked("open")` 的物理触发（Dunst 侧未观测到具名
action；本次物理点击走 `default`）；`notification Opened` 试图恢复窗口失败是
当时共享 show gap（#171），不是通知投递失败；macOS 通知未运行。当前 Windows
0.11.3 诊断轮记录 12 次带 `open` action 请求 Failure，随后 12 次 actionless
fallback 记录 `notification_fallback outcome=Success`；具名 action buttons
仍不可用，物理 toast 显示/点击和 event delivery 仍 Unverified，COM activator /
AUMID 注册也未独立探针。

## MoUI 缺口与 issue（历史提交时状态）

| Issue | 缺口 | 本轮证据 |
| --- | --- | --- |
| [#170](https://github.com/wzzc-dev/MoUI/issues/170) | Linux dbusmenu 缺 `EventGroup`；XFCE leaf click 返回 `UnknownMethod` | `dbus-monitor.log:4357-4367`、`tray-dbusmenu-events.txt`、`screen-after-physical-quit-click.png` |
| [#171](https://github.com/wzzc-dev/MoUI/issues/171) | `WindowControlSource` 无 show/unminimize；`Restore` 只清 maximize/fullscreen | `app.log` 多个 `MODESK_LIMIT window_show`、`screen-tray-open-via-event.png` |
| [#172](https://github.com/wzzc-dev/MoUI/issues/172) | clipboard 只有 read/write，无变化事件源 | `app.log` 的 timer poll / `clipboard_read`、`history.json` |
| [#173](https://github.com/wzzc-dev/MoUI/issues/173) | tray action 只给原始 id，无 app-facing quit intent | `app.log` 的 quit 注入路径、`linux_skia/main.mbt` |
| [#174](https://github.com/wzzc-dev/MoUI/issues/174) | Linux GlobalShortcuts portal 激活/超时折叠成 generic `Rejected` | `global-shortcut-portal.txt`、`dbus-monitor.log:60-66`、`app.log` |

上述 issue 在本历史证据采集时曾有对应缺口；当前 GitHub 状态已全部关闭。
`0.11.3` 已发布，MoUI 当前 open issues 为 0。#170/#171/#172/#173/#174 的相关
修复/API 已进入 0.11.3，#175 外部消费者 spike 也已关闭。本轮未重跑 Linux
0.11.3。Windows 0.11.3 新发现的上游候选 gaps 不是这些旧 issue 的复开，已在
`docs/evidence/moui-issues.md` 中列为 owner 待决定是否登记的 MoUI 项；本轮
未修改 MoUI 主仓，也未再提 PR/issue。

## 构建摩擦记录

1. `moui` CLI 可用（0.11.2），因此没有使用
   `moon run --manifest ~/Code/MoUI/tools/moui/moon.mod` 回退。
2. 本地 MoUI 检出一开始落后；已 `git pull --ff-only` 到 `ea3fd50`，工作树干净，
   主仓未被本轮修改。
3. Native 链接需要 `libvulkan.so`，本机只有 `libvulkan.so.1`；通过
   `/home/chuang/.local/lib` 软链 + `LIBRARY_PATH` 解决。`moui agent`
   native 探针同样需要该环境变量。
4. `moui new` 生成的桌面入口调用默认 `@app.program()`；为了让真实宿主注入
   services/timer/events/controls/quit，Linux 入口显式传入
   `@platform_host.app_environment(...)` 和 `quit` 回调。静态 agent 截图保留
   空环境以显示显式 `Unavailable`，避免误判。
5. 历史 0.11.2 提交当时没有 Windows/macOS 入口；当时的 `moui package --json`
   只列出 `web`、`linux`。后续 owner 已在真机完成 Windows L3 并推送 PR #2，
   2026-12-26 诊断轮通过 Mac Bot handoff 交由 WinBot 自动取证；当前仓库有
   Windows Skia 入口和 Windows 证据，剩余 owner 物理项见
   `docs/windows-l3-handoff.md`。
