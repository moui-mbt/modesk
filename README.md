# MoDesk — MoUI 桌面服务证据探针

MoDesk 是一个可运行的 MoUI 桌面 spike（事项 437），用来验证
`tray`、`global_shortcuts`、`clipboard`、`notifications` 在真实桌面宿主上的行为，
并如实记录 MoUI 侧缺口。它不是完整产品；本轮没有实现 autostart、share、print、
system_menu 等不在范围内的能力。

## 已实现

- Tray：设置一个 `MoDesk` tray item（`Open` / `Quit`），订阅 `TrayEvent`，
  在窗口内显示最近事件；Quit 通过组合根注入的 quit 回调退出进程。
- Global shortcut：注册 `Ctrl+Shift+D`，订阅 `GlobalShortcutEvent`；
  触发时隐藏窗口（minimize），再次触发时请求显示窗口并明确标记
  `WindowControlSource` 的 show/unminimize 缺口。
- Clipboard history：无剪贴板事件 API，因此按定时器轮询文本剪贴板；
  追加到有界、去重的历史，并持久化为带 `schema_version` 的 JSON 文件；
  列表项可点击回写剪贴板。
- Notifications：剪贴板变化时发送通知（带 `open` action）；
  订阅 `Opened` / `Action` / `Dismissed` 事件，并在窗口中显示最近事件。
- 显式失败：所有服务结果都记录为 `Success`、`Failure`、`Rejected`、
  `Unavailable` 等状态，不把 no-op 伪装成成功。

## 起手与环境

脚手架最初由本机可用的 `moui` CLI `0.11.2` 通过 `moui new --template counter` 生成，
当前依赖固定为 `wzzc-dev/moui@0.11.3`，渲染器为 Skia；当前 manifest 的平台是 Linux
（native Skia 入口）与 Web（wasm-gc 入口）。起手前已阅读本地 MoUI 检出的
`docs/getting-started.md`、`docs/app-templates.md`，并将
`/home/chuang/Code/MoUI` 的 `main` 以 `git pull --ff-only` 更新到
`ea3fd50fd2d7c7f06c8ed5c6a0248e01f0791a45`；没有改动 MoUI 主仓。

本机 `moui` CLI 可直接使用，未走 `moon run --manifest .../tools/moui` 回退路径。

本机的构建摩擦：

- 系统只有 `libvulkan.so.1`，native 链接/探针需要 `libvulkan.so`。本机将
  `/usr/lib/x86_64-linux-gnu/libvulkan.so.1` 软链到
  `/home/chuang/.local/lib/libvulkan.so`，并用
  `LIBRARY_PATH=/home/chuang/.local/lib` 运行 native 二进制及 `moui agent`
  native 探针。换到有正常 Vulkan dev 包的主机时无需这一步。
- `moui agent` 的静态截图使用空的默认 `AppEnvironment`，因此画面会明确显示
  `Unavailable`；这证明失败关闭，但它不是宿主实跑证据。真实 Linux 入口
  `linux_skia/main.mbt` 显式注入平台环境、事件源、timer、window controls 和
  quit 回调。

Windows 与 macOS 未在本机验证：本任务没有 Windows 真机，也未运行 macOS。
Windows 验证步骤交给 WinBot，见
`docs/windows-l3-handoff.md`。按 MoUI 当前矩阵（`ea3fd50`），Linux 的
`tray` / `global_shortcuts` / `clipboard` 为 `degraded`、`notifications` 为
`available`；Windows 四项均为 `degraded`；macOS 的 `clipboard` 为 `planned`，
其余三项已标记 `available`（本轮仍不宣称 macOS 已验证）。

## 运行与验证

```sh
cd /home/chuang/Code/modesk
moon update                 # 首次拉取依赖时
moui doctor                 # 可选，检查工具链

# 构建门禁（native 与 wasm-gc 都跑）
moon check --target native
moon check --target wasm-gc
moon test --target native
moon build --target native
moon build web_wasm --target wasm-gc

# 真实 Linux 宿主运行（示例为本次 Xvnc/XFCE 的证据环境）
LIBRARY_PATH=/home/chuang/.local/lib \
MOUI_LINUX_WINDOWING=x11 \
DISPLAY=:20 \
DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus \
MODESK_HISTORY_PATH=/tmp/modesk-clipboard-history.json \
MODESK_CLIPBOARD_POLL_MS=250 \
MODESK_HISTORY_LIMIT=8 \
moon run linux_skia --target native

# MoUI agent 探针（静态截图/语义树，不代替真实服务证据）
LIBRARY_PATH=/home/chuang/.local/lib \
moui agent validate . --platform linux --checks doctor,build,test --json
LIBRARY_PATH=/home/chuang/.local/lib \
moui agent screenshot . --out docs/evidence/moui-agent/agent-screenshot.png \
  --width 1000 --height 740 --scale 1 --json
```

在正常的 X11 桌面会话中可省略 `DISPLAY`、`DBUS_SESSION_BUS_ADDRESS` 和证据用的
`MODESK_HISTORY_PATH`。Web 入口只用于脚手架完整性与 wasm-gc 编译门禁；桌面服务
没有在 Web 上验证。

### 环境变量

| 变量 | 默认 | 说明 |
| --- | --- | --- |
| `MODESK_HISTORY_PATH` | `$HOME/.modesk-clipboard-history.json`（Linux 入口）或 `modesk-clipboard-history.json`（Web 入口） | 剪贴板历史的 JSON 文件路径 |
| `MODESK_CLIPBOARD_POLL_MS` | `500` | 轮询间隔，限制在 100–5000 ms |
| `MODESK_HISTORY_LIMIT` | `16` | 历史条数上限，限制在 1–64 |
| `MOUI_LINUX_WINDOWING` | `auto` | 设为 `x11` 可强制 X11 后端；本次证据为 X11 |
| `LIBRARY_PATH` | — | 本机容器需指向 `/home/chuang/.local/lib` 以提供 `libvulkan.so` 软链 |

### Linux 宿主验证矩阵

| 能力 | 本次宿主结果 | 方法摘要 | 证据 |
| --- | --- | --- | --- |
| Tray | 部分通过 | SNI 注册成功、XFCE 面板图标可见、菜单弹出（`MenuOpened`）；物理菜单 Quit 触发 `EventGroup` 失败；直调 `Event` 的 Open/Quit 到达 app | `docs/evidence/linux/final/screen-tray-menu-physical.png`、`screen-tray-open-via-event.png`、`screen-after-physical-quit-click.png`、`tray-dbusmenu-events.txt`、`dbus-monitor.log` |
| Global shortcut | 不可用/未验证 | portal 无 owner，激活超时；MoUI 返回 `Rejected`，未观测到真实 `Ctrl+Shift+D` 事件 | `docs/evidence/linux/final/global-shortcut-portal.txt`、`app.log` |
| Clipboard history | 通过 | 轮询捕获探针 token，持久化有界 JSON，物理点击历史项回写剪贴板 | `docs/evidence/linux/final/history.json`、`app.log`、`screen-history-writeback.png` |
| Notifications | 通过（默认点击/关闭） | Dunst 真实 toast，D-Bus 请求含 `default` + `open` actions；物理点击/关闭产生 `Opened`/`Dismissed`；具名 `open` action 未被物理触发 | `docs/evidence/linux/final/screen-toast-epsilon.png`、`toast-epsilon-crop.png`、`screen-toast-action.png`、`screen-toasts-cleared.png`、`dbus-monitor.log` |

宿主是 Ubuntu 24.04.3 LTS / kernel 6.8.0-147，XFCE 4.18.4，X11 显示在
Xvnc `:20`（1280×800）；这是真实 Linux 桌面会话，但不是物理显示器或裸机硬件。
Windows/macOS 验证仍是未完成项。

## 证据与报告

- `docs/evidence/report.md`：宿主事实、逐能力结果、失败原因、MoUI 缺口与摩擦。
- `docs/evidence/linux/final/`：真实 Linux 运行的 app 日志、D-Bus monitor、
  D-Bus 探针结果、持久化 JSON 和截图。
- `docs/evidence/moui-agent/`：`moui agent` CLI 能力、doctor/describe/inspect/
  screenshot/test/validate/package 输出。
- `docs/evidence/commands/`：`moon check`、`moon test`、native/web build 输出。
- `docs/evidence/moui-issues.md`：提交到 `wzzc-dev/MoUI` 的缺口 issue 清单。
- `docs/windows-l3-handoff.md`：交给 WinBot 的 Windows L3 验证步骤与预期限制。

## MoUI issues

- [#170](https://github.com/wzzc-dev/MoUI/issues/170)：Linux dbusmenu 缺 `EventGroup`，XFCE 菜单动作无法到达 `TrayEventSource`。
- [#171](https://github.com/wzzc-dev/MoUI/issues/171)：`WindowControlSource` 没有 show/unminimize，tray Open 与通知激活无法恢复最小化窗口。
- [#172](https://github.com/wzzc-dev/MoUI/issues/172)：clipboard 只有读/写，没有变化事件/订阅，应用只能轮询。
- [#173](https://github.com/wzzc-dev/MoUI/issues/173)：tray `Action` 只携带原 action id，没有统一的 app-facing quit intent。
- [#174](https://github.com/wzzc-dev/MoUI/issues/174)：Linux GlobalShortcuts portal 激活/超时被折叠为通用 `Rejected`，不是结构化 `Unavailable`。

## 项目维护

- 增加平台：`moui add platform <name>`（Windows 步骤见 handoff）。
- 打包清单：`moui package --json`；当前输出平台为 `web`、`linux`。
- 本仓库只保留 MoUI spike 改动；MoUI 主仓缺口通过 issue 跟踪，不提 PR。
