# MoDesk spike 证据报告

- 日期：2026-12-24（Asia/Shanghai）
- 仓库：`moui-mbt/modesk`
- MoUI 依赖：`wzzc-dev/moui@0.11.2`
- 本地核对源码 HEAD：`ea3fd50fd2d7c7f06c8ed5c6a0248e01f0791a45`
- CLI：`moui 0.11.2`（可直接运行，无 fallback 摩擦）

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
- Windows 与 macOS 未在本机验证。Windows 步骤交 WinBot，见
  `docs/windows-l3-handoff.md`。

所有探针日志、D-Bus 记录、持久化 JSON、截图和命令输出都在
`docs/evidence/`。本报告中的“通过”只覆盖证据明确展示的行为，不覆盖未运行平台。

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

补充：本地 MoUI 源码矩阵与任务概述略有版本差异。按 HEAD `ea3fd50` 的
`docs/desktop-services.md`：Linux `tray` / `global_shortcuts` / `clipboard`
为 `degraded`、`notifications` 为 `available`；Windows `tray` /
`notifications` / `global_shortcuts` / `clipboard` 均为 `degraded`；macOS
`clipboard` 为 `planned`，`tray` / `notifications` / `global_shortcuts` 已标记
`available`。本轮仍只把 Linux 实跑作为证据，不宣称 Windows/macOS 验证。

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

## 逐能力结果

### Tray

**状态：部分通过（Linux X11/XFCE）。**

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

未验证：物理点击 Open/Quit leaf 在 MoUI 侧因 `EventGroup` 缺失无法到达 app；
Windows tray 可见性/菜单/UIA 动作；macOS tray。Windows 交接在 handoff。

### Global shortcuts

**状态：宿主上不可用/未验证（Linux X11/XFCE）。**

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

未验证：Windows `RegisterHotKey` + 真实物理按键；macOS Carbon 热键。即使
Windows 注册并触发成功，第二次显示也会遇到 #171 的 show/unminimize 缺口。

### Clipboard history

**状态：通过（Linux X11/XFCE）。**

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

未验证：Windows `CF_UNICODETEXT` 轮询/持久化/回写及通知限制；macOS clipboard
（文档仍为 `planned`）。剪贴板回写的外部 `xclip` 值未单独落盘，本报告只以
app 日志 + 截图作为可点击回写证据。

### Notifications

**状态：通过发送、真实 toast 展示、默认点击与关闭事件；具名 `open` action 的物理激活未单独验证。**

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

未验证：`ActionInvoked("open")` 的物理触发（Dunst 侧未观测到具名 action；
当前物理点击走 `default`）；`notification Opened` 试图恢复窗口失败是共享
show gap（#171），不是通知投递失败。Windows 当前对带 actions 的通知直接
返回 `Unavailable: Windows toast action buttons are not supported`，需由 WinBot
记录实际失败码；macOS 通知未运行。

## MoUI 缺口与 issue

| Issue | 缺口 | 本轮证据 |
| --- | --- | --- |
| [#170](https://github.com/wzzc-dev/MoUI/issues/170) | Linux dbusmenu 缺 `EventGroup`；XFCE leaf click 返回 `UnknownMethod` | `dbus-monitor.log:4357-4367`、`tray-dbusmenu-events.txt`、`screen-after-physical-quit-click.png` |
| [#171](https://github.com/wzzc-dev/MoUI/issues/171) | `WindowControlSource` 无 show/unminimize；`Restore` 只清 maximize/fullscreen | `app.log` 多个 `MODESK_LIMIT window_show`、`screen-tray-open-via-event.png` |
| [#172](https://github.com/wzzc-dev/MoUI/issues/172) | clipboard 只有 read/write，无变化事件源 | `app.log` 的 timer poll / `clipboard_read`、`history.json` |
| [#173](https://github.com/wzzc-dev/MoUI/issues/173) | tray action 只给原始 id，无 app-facing quit intent | `app.log` 的 quit 注入路径、`linux_skia/main.mbt` |
| [#174](https://github.com/wzzc-dev/MoUI/issues/174) | Linux GlobalShortcuts portal 激活/超时折叠成 generic `Rejected` | `global-shortcut-portal.txt`、`dbus-monitor.log:60-66`、`app.log` |

issue 清单另见 `docs/evidence/moui-issues.md`。均为 open，本轮未修改 MoUI
主仓，也未提 PR。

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
5. 当前项目没有 Windows/macOS 入口；`moui package --json` 只列出 `web`、`linux`。
   Windows 由 WinBot 按 `docs/windows-l3-handoff.md` 添加平台并验证。
