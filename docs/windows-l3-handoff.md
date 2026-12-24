# Windows L3 handoff — MoDesk 桌面服务 spike

本文件交给 WinBot 在 Windows 真机执行。Linux worker 没有 Windows 宿主，
没有在本轮验证 Windows；不得把本文件当作已通过结果。当前仓库只有 `web` 与
`linux` 平台入口，提交在 `moui-mbt/modesk` `main`。

目标：为 `tray`、`global_shortcuts`、`clipboard`、`notifications` 留下
Windows 真机证据，尤其是 MoUI 当前 `degraded` 的三项缺口：tray 可见性/菜单、
真实物理按键、toast 点击/动作激活。任何一项无法观测时，必须明确写
`Unavailable` / `Unverified` 和原因，不能把 `TRAY_SET_OK`、模拟输入或
“已发送”当作 L3 通过。

## 已知 Windows 平台约束（MoUI `ea3fd50` / 0.11.2）

依据本地 MoUI `docs/platform-notes-windows.md` 与源码：

- Tray：`Shell_NotifyIconW` + hidden message window + `TrackPopupMenuEx` 已接线；
  Windows 11 曾返回 set/remove OK，但 UIA 未找到通知区域图标/菜单，所以需要
  真机确认图标可见并用真实点击打开菜单、触发 Open/Quit。
- Global shortcuts：`RegisterHotKey`/`WM_HOTKEY` 已接线；2026-12-08 只验证
  `SendInput` 注入触发，因此不算物理触发证据。本轮必须用真实键盘按
  `Ctrl+Shift+D`。
- Notifications：WinRT `ToastNotificationManager` 要求已注册的 AUMID；
  缺失/未注册返回 `Unavailable`。**带 action buttons 的通知当前会被显式拒绝**：
  `Windows toast action buttons are not supported; send without actions`
  （`windows_platform_channel.mbt:195-256`）。MoDesk 的当前请求带 `open` action，
  因此 Windows 上预期是**明确失败码**；记录真实错误即可，不要篡改 app 去掉
  action 来伪装通过。真实 toast 点击/动作激活还需要 packaged COM activator。
- Clipboard：Win32 `CF_UNICODETEXT` 文本读写已接线，图片读写 unavailable；
  MoUI 仍无 clipboard change events（#172），所以 MoDesk 以 250–500 ms timer
  轮询是预期路径。
- Show/unminimize：共享 `WindowControlSource` 无 show/unminimize（#171）。
  shortcut 首次触发会 minimize，第二次触发预期只记录
  `MODESK_LIMIT window_show ...`，不能声称完整双向切换成功；这是 MoUI
  侧缺口，Windows 也共享该限制。

## 1. 准备 Windows 入口

先在 Windows 真机 clone/pull 已推送的 `moui-mbt/modesk`，确认 CLI 可用且依赖固定
在 `wzzc-dev/moui@0.11.2`：

```powershell
git clone https://github.com/moui-mbt/modesk.git
cd modesk
git log -1 --oneline
moui --version
moon update
```

添加 Windows 平台脚手架：

```powershell
moui add platform windows . --json
```

`moui add platform` 生成的 `windows_skia/main.mbt` 默认调用 `@app.program()`，
不会注入 Windows services/events/timer/quit。请把 `windows_skia/moon.pkg` 调整为
下面的导入（保留脚手架原有 `pkgtype`/`options`）：

```moonbit
import {
  "moonbitlang/core/env",
  "moonbitlang/core/string" @strconv,
  "wzzc-dev/moui/runtime",
  "wzzc-dev/moui/apphost",
  "wzzc-dev/moui/backend/windows" @platform_host,
  "wzzc-dev/moui_skia_renderer" @render_skia,
  "wzzc-dev/moui/services",
  "moui-mbt/modesk/app" @app,
}

supported_targets = "native"

pkgtype(kind: "executable")

options(
  link: { "native": { "cc-link-flags": "" } },
  targets: { "main.mbt": [ "native" ] },
)
```

把 `windows_skia/main.mbt` 替换为显式组合根（与 Linux 入口对齐）：

```moonbit
///|
fn env_int(name : String) -> Int32? {
  match @env.get_env_var(name) {
    Some(value) => Some(@strconv.parse_int(value)) catch { _ => None }
    None => None
  }
}

///|
fn env_double(name : String) -> Double? {
  match @env.get_env_var(name) {
    Some(value) => Some(@strconv.parse_double(value)) catch { _ => None }
    None => None
  }
}

///|
fn config_from_env() -> @app.Config {
  let history_path = @env.get_env_var("MODESK_HISTORY_PATH").unwrap_or(
    "modesk-clipboard-history.json",
  )
  let poll_ms = env_double("MODESK_CLIPBOARD_POLL_MS").unwrap_or(500.0)
  let history_limit = env_int("MODESK_HISTORY_LIMIT").unwrap_or(16)
  @app.Config::new(
    history_path=history_path,
    poll_ms=poll_ms,
    history_limit=history_limit,
  )
}

///|
fn main {
  let identity = @services.AppIdentity::new(
    logical_id="modesk",
    macos_bundle_id=Some("dev.moui.modesk"),
    windows_aumid=Some("dev.moui.modesk"),
    linux_desktop_id=Some("dev.moui.modesk"),
  )
  let controls = @services.WindowControlSource::new()
  let environment = @platform_host.app_environment(
    desktop_capabilities=@platform_host.windows_desktop_capability_matrix(
      identity=Some(identity),
    ),
    identity=Some(identity),
  )
  let runtime = @runtime.new_program_with_dimensions(
    program=@app.program(
      environment~,
      config=config_from_env(),
      controls~,
      quit=() => {
        @env.exit(0)
      },
    ),
    width=1000.0,
    height=800.0,
  )
  @apphost.run_app("MoDesk", runtime)
    .render_all(@render_skia.from_env(platform=@render_skia.NativeGpuPlatform::Windows))
    .backend(
      @platform_host.entry(
        options=@platform_host.WindowsHostAppOptions::new(
          window_controls=Some(controls),
        ),
      ),
    )
    .run()
}
```

在 Windows 构建前记录宿主事实：Windows 版本/build、会话 ID、显示器/缩放、
是否物理机、`moui`/`moon` 版本、当前 commit SHA、最终 exe SHA-256。
把原始输出写入 `docs/evidence/windows/final/environment.txt`。

注意 `.gitignore` 目前忽略 `*.log`，仅放行 Linux final 日志。开始 Windows 证据前
在 `.gitignore` 增加：

```gitignore
!docs/evidence/windows/final/*.log
```

或把日志保存为 `*.txt`。

## 2. 构建、打包与启动

使用固定环境，便于复现：

```powershell
New-Item -ItemType Directory -Force docs\evidence\windows\final | Out-Null
$env:MODESK_HISTORY_PATH = "$PWD\docs\evidence\windows\final\history.json"
$env:MODESK_CLIPBOARD_POLL_MS = "250"
$env:MODESK_HISTORY_LIMIT = "8"

moon check --target native
moon test --target native
moon build --target native
```

`moui build/run/package windows` 会配置 MSVC/vcpkg；首次运行按 MoUI
`docs/platform-notes-windows.md` 的 setup 步骤准备 Visual Studio Build Tools 与
`zlib:x64-windows`。如果仅构建/链接失败，先记录原始错误；不要以
`MOUI_SKIA_DISABLE_PREBUILD_SKIA=1` 的假 Skia stub 冒充真实 UI 证据。

打包并启动：

```powershell
moui package windows . --output dist/windows
# 按生成的包路径启动 run.cmd，或在前台运行：
moui run windows .
```

为通知保留已注册 AUMID。当前组合根使用 `dev.moui.modesk`；若
`notification_send` 返回 `Unavailable` 且消息指明 AUMID 未注册，记录该失败，
并在证据中说明 packaged COM activator / AUMID 注册缺失，不得声称 toast 已展示。

建议启动一个前台终端，把 stdout/stderr 同时记录到
`docs/evidence/windows/final/app.log`。若用 PowerShell 后台启动：

```powershell
$exe = Get-ChildItem dist\windows -Recurse -Filter *.exe | Select-Object -First 1
$p = Start-Process -FilePath $exe.FullName -WorkingDirectory (Split-Path $exe.FullName) `
  -RedirectStandardOutput docs\evidence\windows\final\stdout.log `
  -RedirectStandardError docs\evidence\windows\final\stderr.log `
  -PassThru
$p.Id | Set-Content docs\evidence\windows\final\pid.txt
```

若 `run.cmd` 是推荐启动器，优先通过它启动，并记录实际命令行与 cwd。

## 3. L3 验证步骤

每项都要同时保存：宿主/进程日志、截图（或录屏帧）、独立观测（UIA/剪贴板/
进程退出）和明确的 pass/partial/unavailable 结论。截图命名建议放进
`docs/evidence/windows/final/`。

### 3.1 Tray 可见性与真实菜单动作

1. 启动后确认日志有 `MODESK_RESULT tray_set outcome=Success` 与
   `MODESK_TRACE init ... tray_events=true timer=true`。
2. 观察通知区域/托盘溢出区是否有 MoDesk 图标；截全屏图
   `screen-tray-visible.png`。记录 Explorer/build 与任务栏位置。
3. 用 Win32 UI Automation 查询通知区域图标与菜单（若可）把原始 UIA 树写入
   `uia-tray.txt`。MoUI 历史记录曾出现 UIA 找不到图标/菜单；如果本轮仍如此，
   **如实记录**：图标若视觉可见但 UIA 不可发现，说明 L3 仍不完整。
4. 用真实指针点击图标，截菜单图 `screen-tray-menu-physical.png`，确认菜单项
   `Open` / `Quit` 两个标签都在；日志应出现
   `MODESK_EVENT tray id=modesk-tray kind=MenuOpened`。
5. 先让窗口最小化（用窗口按钮或 shortcut），再物理点击 tray `Open`：
   期待 `MODESK_EVENT tray ... Action action=open`；应用日志会记录
   `MODESK_LIMIT window_show ... show/unminimize unavailable`（#171）。
   截图 `screen-tray-open.png`，记录窗口是否恢复。不要把该缺口判成 Windows
   tray 传输失败，也不要声称 Open 成功恢复窗口。
6. 物理点击 tray `Quit`：期待 `Action action=quit` +
   `MODESK_TRACE tray_quit`，并独立确认进程退出（`Get-Process` 查 PID、记录
   exit code）。截图 `screen-after-quit.png`。若点击后进程仍在，记录
   `Unavailable/Unverified` 并保存日志。

### 3.2 全局快捷键与真实物理按键

1. 日志确认 `MODESK_RESULT shortcut_register` 的 outcome：
   `Registered` / `Conflict` / `Rejected` / `Failure`，保存原始行。
2. 用真实键盘（人手按键或可信硬件注入，不能使用 `SendInput`/脚本模拟键）
   按一次 `Ctrl+Shift+D`。Windows 上的 `WM_HOTKEY` 是物理触发证据的必要条件，
   但若只能使用模拟输入，只能记录为 L2/Auxiliary，L3 视为未验证。
3. 期待日志 `MODESK_EVENT global_shortcut id=modesk-toggle shortcut=Ctrl+Shift+D`、
   `MODESK_TRACE window_hide ... minimize_queued=true`；用 Win32
   `IsIconic=true` 或截图确认窗口最小化，保存 `screen-shortcut-hidden.png`。
4. 再按一次真实 `Ctrl+Shift+D`：期待
   `MODESK_LIMIT window_show ...`（#171），截图/记录窗口未恢复。明确写成
   “hide 已验证；show 被共享 MoUI 缺口阻塞”，不要写“toggle 全部通过”。
5. 若注册返回 Conflict（例如 `Ctrl+Shift+D` 已被占用），换用未被占用的组合键
   需要修改 app 的 `SHORTCUT_ID`/`global_shortcut()` 并在证据中注明改动，
   或直接记录原组合键冲突；不要用模拟按键掩盖。

### 3.3 Clipboard 历史、持久化与回写

1. 从另一个应用/终端复制探针 token，例如：

   ```powershell
   Set-Clipboard -Value "MODESK_CLIPBOARD_EVIDENCE_WIN_ALPHA_2026-12-24"
   ```

   连续写入至少 5 个不同 token，并用 PowerShell `Get-Clipboard` 记录当前值，
   保存 `clipboard-external.txt`。
2. 等待 250–500 ms 轮询，确认日志有
   `MODESK_EVENT clipboard_read changed=true sequence=... item_chars=...`、
   `MODESK_RESULT history_persist outcome=Success`。
3. 读取 `MODESK_HISTORY_PATH` 指向的 JSON，确认
   `schema_version=1`、最新在前、无重复、条数不超过 limit（8）。保存
   `history.json` 并复制到 `docs/evidence/windows/final/history.json`。
4. 关闭并重新启动 app，确认启动日志
   `MODESK_RESULT history_load outcome=Success items=N`，截图
   `screen-history-restored.png`。
5. 在窗口里用真实指针点击 `Copy back #2`（或任意行）：
   日志应出现 `MODESK_TRACE clipboard_write` 与
   `MODESK_RESULT clipboard_write outcome=Success item_chars=...`；独立用
   `Get-Clipboard`/Win32 读取剪贴板确认写回的 token；截图
   `screen-history-writeback.png`，并写 `clipboard-readback.txt`。
   若 WriteText 返回 unavailable，记录原始 code/message，不伪装成功。

### 3.4 Notifications 与真实 toast 点击/动作

1. 剪贴板变化后，日志会记录
   `MODESK_TRACE notification_request id=modesk-clipboard-N reason=clipboard-changed action=open`。
2. 根据当前 MoUI Windows 源码，带 `open` action 的请求预期返回显式失败：
   `MODESK_RESULT notification_send outcome=Failure code=unavailable message=Windows toast action buttons are not supported; send without actions`。
   把真实输出写入 `app.log` 与 `notification.txt`；这就是明确的平台失败记录。
   若实际返回 AUMID 未注册的 `Unavailable`，同样如实记录。
3. 如果要验证“真实 toast 点击/动作激活”的 L3：
   - 必须使用**已注册 AUMID** 与 packaged COM activator；
   - 需要在包安装/Start Menu 快捷方式注册完成后，由真实指针点击 toast 本体或
     action 按钮；
   - 观察日志中的 `MODESK_EVENT notification ... kind=Opened/Action/Dismissed`
     与截图；同时保存系统通知中心/Toast 的独立截图或 UIA 证据。
   - MoUI Windows 目前拒绝 toast action buttons，且 packaged COM activator 未在
     `ea3fd50` 的 L3 中完成；若本轮无法产生真实点击/action 事件，必须记录
     `Unverified: packaged COM activator/AUMID registration missing`，不要写通过。
4. 如果 `notification_send` 因 actions 不支持而失败，不能声称“发送了 toast”。
   可以在证据中单列“known MoUI Windows action-button rejection”，并附上
   `windows_platform_channel.mbt` 的源码引用与失败日志；是否另写 MoUI issue
   由 WinBot 根据现场结果决定，不要修改 MoUI 主仓。

### 3.5 窗口显示/隐藏的已知共享缺口

所有 tray Open、notification Opened/open action、第二次 shortcut 触发都会碰到
`WindowControlSource` 无 show/unminimize（#171）。WinBot 应记录每个触发点的
`MODESK_LIMIT window_show`，截图证明窗口未恢复（若确实未恢复），并把该行为归为
MoUI 缺口而不是 Windows L3 新发现。不要改 app 用 maximize/restore 伪装显示。

## 4. 需要回填的结论模板

WinBot 完成后在 `docs/evidence/windows/final/report.md` 填写：

| 能力 | Windows 真机结果 | 方法/独立观测 | 证据文件 |
| --- | --- | --- | --- |
| Tray | pass / partial / unavailable / unverified | 图标可见性 + 物理菜单 + UIA | 截图、`uia-tray.txt`、`app.log` |
| Global shortcut | pass / partial / unavailable / unverified | 注册 outcome + 真实物理按键 + 窗口状态 | `app.log`、截图 |
| Clipboard | pass / partial / unavailable / unverified | Set-Clipboard/轮询/JSON/重启/点击回写 | `clipboard-*.txt`、`history.json`、截图 |
| Notification send | pass / unavailable | WinRT/AUMID/actions 结果 | `app.log`、`notification.txt` |
| Toast click/action | pass / partial / unverified | COM activator + 物理点击 + app 事件 | 截图、`app.log` |

每个结果必须给出：宿主版本/build、session、AUMID、exe SHA-256、启动命令、
是否物理输入、实际日志行；不要合并多个结论成一个模糊的“已通过”。

## 5. 不要做

- 不要修改 `wzzc-dev/MoUI` 主仓，不要提/合并 MoUI PR。
- 不要用 `SendInput`、UIA invoke、脚本合成点击替代本任务要求的物理触发证据；
  如需辅助输入，单列为 L2 并说明 L3 未满足。
- 不要在失败时修改 spike 代码把 action buttons/其他能力删掉以制造成功；失败记录
  本身就是允许的结果。
- 不要让 `moui agent screenshot`（空环境静态图）冒充 Windows 实跑证据。
