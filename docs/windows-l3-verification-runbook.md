# Windows L3 真机验证运行手册

适用机器：**LAPTOP-9MQ4MLTN**（Windows 11 Pro，交互会话 **1**）。
PR：moui-mbt/modesk **#2**，分支 `wzzc-dev/modesk-windows-l3`。
PR base `main`：`a9690a074b866d3eeca1c6b4b3b8c27e35d32d0c`；前 8 个提交保持
不动，到锚点 `2aa1d84c4f9709602dee906c35de1d5960d388eb` 为止。其后三个诊断
提交已清理署名并保留原 tree/parent 关系：
`878b91c397186507ef1a48e07f04713b64a2918d` →
`e16adf14cb8fdc9e934e705b5a3a390530f6c3e0` →
`a2fcdf2f6d6c4fd1f1a432b5f1bb8391755aae86`；2026-12-26 真机执行时的原
head `76d41a291e2c44d32a5a112f172e2de14c095a66` 与最后一个提交 tree 相同。
其上是文档同步提交；后续 owner 物理证据提交应继续追加，不重写已有历史。

本手册定义 Windows 真机采集命令与证据边界；Linux 构建、fake 测试或非 Windows
stub 输出都不能写成 Windows 运行时结果。2026-12-26 的诊断轮已通过 **Mac Bot
handoff 交由 WinBot** 在 LAPTOP-9MQ4MLTN session 1 执行自动步骤并取证：early/
delayed `tray_set` 均为 Success，raw tray probe TRUE/error 0，persistence 与重启
恢复成功，actionless fallback 自动 Success x12，timer raw/public probe 复现
0 ticks FFI 缺口，脚本 `CloseMainWindow` 后观察到 `host_run_returned`。
owner 此前物理观察到 overflow 图标并报告托盘可用；本轮未执行 owner 物理操作，
因此 tray overflow/Open/Quit、快捷键 hide/show `IsIconic`、`Copy back #2`
after-readback、物理 toast 显示/点击和托盘菜单 Quit host drain 仍是
**Unverified**。旧 `tray_set Failure` 本轮未复现，根因仍未证明。

所有截图、日志和 JSON 先保存到：

```text
docs/evidence/windows/final/
```

如果 owner 只在笔记本执行、不提交仓库，请把该目录中新产生文件原样回传；
不要用摘要或改写替代原始日志。每项证据必须写明来源：

- **自动证据**：命令/程序原始输出、进程退出码、独立 OS 查询。
- **owner 物理证据**：owner 手工鼠标/键盘操作、手工截图和操作时间。

不要用 UIA 查询 `ToolbarWindow32 elements: 0` 推断无托盘图标；该查询在
Windows 11 overflow 区不可靠。不要用脚本 `SendInput`、UIA invoke 或合成点击
冒充物理操作。

## 0. 拉取与核对 PR head

在笔记本交互会话 1 打开 Windows PowerShell（已记录环境为 5.1.26100）。以下
`reset --hard` 只用于专用证据 checkout；如工作区有未保存改动，先自行备份，
不要直接丢弃。

```powershell
$ErrorActionPreference = "Stop"
$Repo = "C:\Users\chuang\orca\workspaces\modesk\modesk-windows-l3"
$Branch = "wzzc-dev/modesk-windows-l3"
$BaseMain = "a9690a074b866d3eeca1c6b4b3b8c27e35d32d0c"
$LegacyAnchor = "2aa1d84c4f9709602dee906c35de1d5960d388eb"
$Evidence = Join-Path $Repo "docs\evidence\windows\final"

Set-Location $Repo
git fetch origin $Branch
git switch $Branch
git reset --hard origin/$Branch

$Head = (git rev-parse HEAD).Trim()
git merge-base --is-ancestor $BaseMain $Head
if ($LASTEXITCODE -ne 0) {
  throw "$BaseMain is not an ancestor of HEAD=$Head"
}
git merge-base --is-ancestor $LegacyAnchor $Head
if ($LASTEXITCODE -ne 0) {
  throw "$LegacyAnchor is not an ancestor of HEAD=$Head"
}

$Head
git rev-list --reverse --oneline "$BaseMain..$Head"
git status --short
```

确认 `$Head` 与 GitHub PR #2 当前 head 一致、`a9690a074...` 与
`2aa1d84c4f97...` 都是 HEAD 的祖先、提交链保留前 8 个旧提交及重写后的三个
诊断提交，且 `git status --short` 没有待提交改动。不要 force push 或改写
现有提交历史。

必须从交互会话 1 的桌面 PowerShell 启动 GUI 与托盘；agent shell 的会话 0
不能显示窗口/托盘。若只能从会话 0 触发，请沿用既有 session 1 scheduled task
（`New-ScheduledTaskPrincipal -LogonType Interactive -RunLevel Limited`）并让
任务执行下面同一组命令；不要让 GUI 运行在会话 0。

## 1. 构建 diagnostic app 与独立探针

以下命令都在会话 1 执行，并把原始终端输出保存到明确路径。

```powershell
function Invoke-Logged([string]$Log, [string]$Label, [scriptblock]$Action) {
  Add-Content -Path $Log -Value "=== $Label ==="
  & $Action *>&1 | Tee-Object -FilePath $Log -Append
  $code = $LASTEXITCODE
  Add-Content -Path $Log -Value "COMMAND_EXIT=$code"
  if ($code -ne 0) { throw "command failed with exit $code; see $Log" }
}

Remove-Item "$Evidence\tray-diagnostic-build.txt" -ErrorAction SilentlyContinue
Remove-Item "$Evidence\tray-diagnostic-probe-build.txt" -ErrorAction SilentlyContinue
Remove-Item "$Evidence\timer-probe-build.txt" -ErrorAction SilentlyContinue

Invoke-Logged "$Evidence\tray-diagnostic-build.txt" "moon update" {
  moon update
}
Invoke-Logged "$Evidence\tray-diagnostic-build.txt" "moon check" {
  moon check --target native
}
Invoke-Logged "$Evidence\tray-diagnostic-build.txt" "moon build windows_skia" {
  moon build windows_skia --target native
}

Invoke-Logged "$Evidence\tray-diagnostic-probe-build.txt" "moon build windows_tray_probe" {
  moon build tools/windows_tray_probe --target native
}
Invoke-Logged "$Evidence\timer-probe-build.txt" "moon build windows_timer_probe" {
  moon build tools/windows_timer_probe --target native
}

$AppExe = "$Repo\_build\native\debug\build\windows_skia\windows_skia.exe"
$TrayProbeExe = "$Repo\_build\native\debug\build\tools\windows_tray_probe\windows_tray_probe.exe"
$TimerProbeExe = "$Repo\_build\native\debug\build\tools\windows_timer_probe\windows_timer_probe.exe"

@($AppExe, $TrayProbeExe, $TimerProbeExe) |
  ForEach-Object {
    if (-not (Test-Path $_)) { throw "missing artifact: $_" }
    $_
  } |
  Tee-Object -FilePath "$Evidence\tray-diagnostic-artifacts.txt"
```

这里构建的是源入口 `windows_skia.exe`。Linux 上的
`moon build windows_skia --target native` 仅证明 Linux host 分支可编译；真正
的 Windows C tray/timer stub、会话 1 托盘和 Win32 API 输出只能在本机产生。

## 2. 启动 opt-in tray diagnostic app

默认行为不变：未设置 `MODESK_TRAY_DIAGNOSTIC=1` 时没有 diagnostic 订阅、
没有延迟 retry，仍执行普通 `builder.run()`。本节显式设置 diagnostic env，
保留原始 early `tray_set` 结果并追加一次首帧后延迟重试。

```powershell
$HistoryPath = Join-Path $Evidence "clipboard-history.json"
Remove-Item -Path $HistoryPath -Force -ErrorAction SilentlyContinue
Remove-Item -Path "$Evidence\tray-physical-actions.txt" -ErrorAction SilentlyContinue
Remove-Item -Path "$Evidence\notification-physical-observation.txt" -ErrorAction SilentlyContinue

$env:MODESK_TRAY_DIAGNOSTIC = "1"
$env:MODESK_HISTORY_PATH = $HistoryPath
$env:MODESK_CLIPBOARD_POLL_MS = "250"
$env:MODESK_HISTORY_LIMIT = "8"

$envReport = @(
  "timestamp=$((Get-Date).ToString('o'))"
  "host=$env:COMPUTERNAME"
  "user=$env:USERNAME"
  "shell_pid=$PID"
  "shell_session_id=$((Get-Process -Id $PID).SessionId)"
  "repo=$Repo"
  "branch=$((git branch --show-current).Trim())"
  "head=$((git rev-parse HEAD).Trim())"
  "parent=$((git rev-parse HEAD^).Trim())"
  "app_exe=$AppExe"
  "app_exe_sha256=$((Get-FileHash $AppExe -Algorithm SHA256).Hash)"
  "MODESK_TRAY_DIAGNOSTIC=$env:MODESK_TRAY_DIAGNOSTIC"
  "MODESK_HISTORY_PATH=$env:MODESK_HISTORY_PATH"
  "MODESK_CLIPBOARD_POLL_MS=$env:MODESK_CLIPBOARD_POLL_MS"
  "MODESK_HISTORY_LIMIT=$env:MODESK_HISTORY_LIMIT"
)
$envReport | Set-Content -Path "$Evidence\tray-diagnostic-environment.txt" -Encoding UTF8

if (Get-Process windows_skia -ErrorAction SilentlyContinue) {
  throw "close existing windows_skia before starting the diagnostic run"
}

$p = Start-Process -FilePath $AppExe `
  -WorkingDirectory $Repo `
  -RedirectStandardOutput "$Evidence\tray-diagnostic-app-stdout.txt" `
  -RedirectStandardError "$Evidence\tray-diagnostic-app-stderr.txt" `
  -PassThru
$p.Id | Set-Content -Path "$Evidence\tray-diagnostic-app-pid.txt"
Get-Process -Id $p.Id |
  Select-Object Id, ProcessName, SessionId |
  Tee-Object -FilePath "$Evidence\tray-diagnostic-app-process.txt"
```

保持这个 PowerShell 会话中的 `$p` 变量直到 app 退出。窗口出现后等待约 2 秒，
让首帧后的 `1200ms` 延迟重试发生；重定向 stdout 通常在进程退出时才完整刷新，
所以不要在 app 存活时把 `Get-Content` 的空结果当成日志丢失。
诊断重试复用同一 `modesk-tray` tray id：early 已 add 时 MoUI 走 `NIM_MODIFY`，
early add 失败时走一次 `NIM_ADD`；这是基于 MoUI 0.11.3 源码的静态行为。本地
fake 测试只覆盖 MoDesk 的队列/效果语义，不构成 Windows 运行时证明。物理观察时
同时记录是否存在重复图标，不能把延迟 retry 描述成新 tray item。

### 2.1 独立 Win32 tray probe（自动证据）

在 app 窗口已出现且 shell 通知区可见时运行。probe 使用自己的临时窗口/icon，
不修改 MoDesk 的 tray id；它直接记录 early/delayed `Shell_NotifyIconW` 结果、
紧邻调用的 `GetLastError`、PID/TID/session、Shell 窗口与线程窗口状态，并在
成功 add 后清理自己的临时图标。

```powershell
$env:MODESK_TRAY_PROBE_DELAY_MS = "1200"
$probeLines = & $TrayProbeExe 2>&1
$probeCode = $LASTEXITCODE
$probeReport = @("PROBE_EXIT=$probeCode") +
  @($probeLines | Where-Object { $null -ne $_ })
$probeReport | Set-Content -Path "$Evidence\tray-diagnostic-probe.txt"
Get-Content -Raw -Path "$Evidence\tray-diagnostic-probe.txt"
if ($probeCode -ne 0) { throw "tray probe failed; inspect raw output" }
```

### 2.2 托盘物理交互（owner 物理证据）

由 owner 在笔记本上手工鼠标/键盘操作，并手工截图保存到下列路径。不要用脚本
合成点击替代。

1. 先在任务栏右下角点击通知区展开按钮（chevron），找到 MoDesk 图标：
   - 折叠/overflow 区截图：`tray-overflow-icon-physical.png`
   - 已展开通知区截图：`tray-overflow-expanded-physical.png`
   - 再收起后截图：`tray-overflow-collapsed-physical.png`
2. 右键 MoDesk 图标，确认菜单同时有 `Open` 和 `Quit`：
   - 菜单截图：`tray-menu-open-quit-physical.png`
3. 先完成 2.3 的快捷 hide/show 状态捕获；若还要单独验证 `Open`，再物理按下
   一次 `Ctrl+Shift+D` 最小化窗口，然后由 owner 点击托盘菜单 `Open`：
   - 保存窗口恢复截图：`tray-open-result-physical.png`
   - 用 2.3 定义的同一个 Win32 查询 helper 保存恢复状态：`tray-open-state.txt`
4. 将动作、时间、截图路径追加到 `tray-physical-actions.txt`。这是 owner 物理
   证据；app stdout 和独立 Win32 查询是自动证据，二者分开描述。

不要把 UIA 找不到 `ToolbarWindow32` 记录为“无图标”。若截图或菜单未出现，
如实写 `observed=false` 和具体现象，不要改写为通过。

### 2.3 Shortcut 物理 hide/show 与独立 `IsIconic` 捕获

在 PowerShell 会话定义独立 Win32 查询 helper（只读，不调用
`ShowWindow`/`SetForegroundWindow`）：

```powershell
Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;
public static class ModeskWinState {
  private delegate bool EnumProc(IntPtr hwnd, IntPtr lparam);
  [DllImport("user32.dll")] private static extern bool EnumWindows(EnumProc cb, IntPtr lparam);
  [DllImport("user32.dll")] private static extern uint GetWindowThreadProcessId(IntPtr hwnd, out uint pid);
  [DllImport("user32.dll")] private static extern bool IsWindowVisible(IntPtr hwnd);
  [DllImport("user32.dll")] private static extern bool IsIconic(IntPtr hwnd);
  [DllImport("user32.dll")] private static extern int GetWindowText(IntPtr hwnd, StringBuilder text, int max);
  [DllImport("user32.dll", EntryPoint="GetWindowLongPtrW")]
  private static extern IntPtr GetWindowLongPtr(IntPtr hwnd, int index);
  public static string Describe(int pid) {
    var rows = new List<string>();
    int iconic = 0, visible = 0;
    EnumWindows((hwnd, lparam) => {
      uint owner;
      GetWindowThreadProcessId(hwnd, out owner);
      if (owner != (uint)pid) return true;
      bool isVisible = IsWindowVisible(hwnd);
      bool isIconic = IsIconic(hwnd);
      if (isVisible) visible++;
      if (isIconic) iconic++;
      var title = new StringBuilder(256);
      GetWindowText(hwnd, title, 256);
      long extended = GetWindowLongPtr(hwnd, -20).ToInt64();
      rows.Add(string.Format(
        "hwnd=0x{0:X};visible={1};iconic={2};toolwindow={3};title=[{4}]",
        hwnd.ToInt64(), isVisible, isIconic,
        (extended & 0x80) != 0, title));
      return true;
    }, IntPtr.Zero);
    return string.Format(
      "pid={0};windows={1};visible_windows={2};iconic_windows={3}",
      pid, rows.Count, visible, iconic) +
      Environment.NewLine + string.Join(Environment.NewLine, rows);
  }
}
'@

function Save-ModeskState([int]$ProcessId, [string]$OutFile) {
  @(
    "timestamp=$((Get-Date).ToString('o'))"
    "source=independent-win32-query"
    ([ModeskWinState]::Describe($ProcessId))
  ) | Set-Content -Path $OutFile -Encoding UTF8
  Get-Content -Raw -Path $OutFile
}
```

owner 在 MoDesk 窗口可见时手工按 `Ctrl+Shift+D`：

1. 第一次物理按键后等待约 1 秒，立即运行：
   `Save-ModeskState $p.Id "$Evidence\shortcut-hide-state.txt"`
   手工截图：`shortcut-hide-physical.png`。
   隐藏步骤的关键证据是主窗口行出现 `iconic=true`；Windows 最小化后
   `IsWindowVisible` 仍可能为 `true`，因此不能要求 `visible_windows=0`，
   也不能把 `visible=true` 单独当成未最小化的证明。
   若 `iconic_windows` 仍为 0，如实记录，不能拿 queued 日志替代。
2. 第二次物理按键后等待约 1 秒，立即运行：
   `Save-ModeskState $p.Id "$Evidence\shortcut-show-state.txt"`
   手工截图：`shortcut-show-physical.png`。
   检查恢复后 `iconic_windows=0` 且主窗口 `visible=true`。
3. 若还要验证托盘 `Open` 恢复窗口，再物理按键一次最小化窗口，然后按 2.2
   从托盘菜单点击 `Open`，保存 `tray-open-state.txt`。

`Model.visible` 和 `MODESK_TRACE window_hide/window_show` 只表示 app intent/queued
日志；独立 `IsIconic`/`IsWindowVisible` + 截图才是 OS 实际状态证据。

### 2.4 Clipboard JSON persistence 与独立 write-back readback

每次外部 `Set-Clipboard` 会触发 app 的 clipboard event capture、JSON persist
以及带 `open` action 的通知请求；MoDesk 会在精确的 Windows action-button
rejection 后重试 actionless 通知。等待约 `900ms` 再换下一个值。

```powershell
$persistTokens = 1..9 | ForEach-Object {
  "MODESK_PERSIST_{0:D2}_2026-12-26" -f $_
}
foreach ($token in $persistTokens) {
  Set-Clipboard -Value $token
  Start-Sleep -Milliseconds 900
}
# Repeat an earlier token to verify dedup moves it to the front.
Set-Clipboard -Value $persistTokens[2]
Start-Sleep -Milliseconds 900

# Seed different target and baseline values for independent Copy back readback.
$Target = "MODESK_CLIPBOARD_TARGET_TOKEN_2026-12-26"
$Baseline = "MODESK_CLIPBOARD_BASELINE_TOKEN_2026-12-26"
Set-Clipboard -Value $Target
Start-Sleep -Milliseconds 900
Set-Clipboard -Value $Baseline
Start-Sleep -Milliseconds 900

$before = Get-Clipboard
@(
  "timestamp=$((Get-Date).ToString('o'))"
  "source=independent-Get-Clipboard-before-physical-click"
  "pid=$($p.Id)"
  "expected=$Baseline"
  "observed=$($before.Trim())"
  "matches_baseline=$($before.Trim() -eq $Baseline)"
) | Set-Content -Path "$Evidence\clipboard-readback-before.txt" -Encoding UTF8

$histExists = Test-Path -Path $HistoryPath
$inspect = @(
  "timestamp=$((Get-Date).ToString('o'))"
  "path=$HistoryPath"
  "exists=$histExists"
)
if ($histExists) {
  $jsonRaw = Get-Content -Raw -Path $HistoryPath
  $json = $jsonRaw | ConvertFrom-Json
  $entries = @($json.entries)
  $inspect += "bytes=$((Get-Item $HistoryPath).Length)"
  $inspect += "schema_version=$($json.schema_version)"
  $inspect += "entries_count=$($entries.Count)"
  $inspect += "entries_joined=$($entries -join '|')"
  $inspect += "first=$($entries[0])"
  $inspect += "second=$($entries[1])"
  $inspect += "duplicate_count=$(@($entries | Group-Object | Where-Object Count -gt 1).Count)"
}
$inspect | Set-Content -Path "$Evidence\clipboard-persistence-inspect.txt" -Encoding UTF8
Get-Content -Raw -Path "$Evidence\clipboard-persistence-inspect.txt"
```

此时 UI 历史应为最新在前并有 8 项：`#1` 是 Baseline，`#2` 是 Target，
`PERSIST_03` 仍保持唯一且出现在 `#3`。

由 owner **物理点击窗口里的 `Copy back #2`**，等待约 1 秒，然后立即独立执行：

```powershell
$after = Get-Clipboard
@(
  "timestamp=$((Get-Date).ToString('o'))"
  "source=independent-Get-Clipboard-after-physical-click"
  "pid=$($p.Id)"
  "expected=$Target"
  "observed=$($after.Trim())"
  "matches_target=$($after.Trim() -eq $Target)"
) | Set-Content -Path "$Evidence\clipboard-readback-after.txt" -Encoding UTF8
Get-Content -Raw -Path "$Evidence\clipboard-readback-after.txt"
```

同时可手工保存点击前后截图：
`clipboard-copyback-before-physical.png`、`clipboard-copyback-after-physical.png`。
只有 app 日志 `clipboard_write outcome=Success` 且独立 readback 从 Baseline
变为 Target，才构成 write-back 证据；若 `matches_target=False`，如实记录。

### 2.5 Notification actionless retry、物理 toast 观察

上面的 clipboard 外部变化已经触发通知。退出后检查原始 stdout 是否包含：

```text
MODESK_TRACE notification_request ... action=open
MODESK_RESULT notification_send outcome=Failure ... Windows toast action buttons are not supported; send without actions
MODESK_TRACE notification_action_fallback ...
MODESK_RESULT notification_fallback outcome=Success|Failure ...
```

- 原始 action 请求的 `notification_send outcome=Failure` 必须保留；actionless
  retry 只由精确 rejection message 触发。
- owner 观察实际 toast 是否出现。出现时手工截图：
  `notification-actionless-physical.png`；无 toast 时也要记录观察失败，不能只凭
  日志中的 `outcome=Success` 宣称物理展示。
- actionless toast 的默认点击/Opened/Action/Dismissed 事件仍要单独记录。当前
  raw runtime init 是 `notification_events=false`；即使日志显示 fallback
  Success，也不能自动判 click/action 通过。把观察、截图和任何
  `MODESK_EVENT notification` 行写入
  `notification-physical-observation.txt`（注明 owner-physical 或 automated）。
- MoUI 0.11.3 本身不支持具名 action buttons；不要声称 `open` action 点击通过。

AUMID/COM 仍属可选额外配置/打包验证。若要从 packaged entry 复测，先前 owner
环境使用本地 MoUI CLI：

```powershell
# Optional; requires the local moui CLI/package toolchain on this Windows host.
moui package windows . --debug --no-build --name MoDesk --json |
  Tee-Object -FilePath "$Evidence\notification-package-windows.txt"
```

`AppIdentity dev.moui.modesk` 只是配置；`moui-package-windows.txt` 的 manifest
validation skipped 不是注册证明。独立 AUMID/COM activator 探针当前不在仓库内，
需额外打包/注册与查询配置；如未完成，必须保留 unverified 边界。

## 3. 物理托盘 Quit、host drain 与进程退出

完成 2.1 至 2.5 后，由 owner 物理打开托盘菜单并点击 **Quit**。不要在点击前
用脚本 `Stop-Process`。等待 app 自行退出（最多等 60 秒）：

```powershell
if (-not $p.WaitForExit(60000)) {
  throw "app still running; record this observation and do not claim host drain"
}
$exitCode = $p.ExitCode

@(
  "timestamp=$((Get-Date).ToString('o'))"
  "pid=$($p.Id)"
  "exit_code=$exitCode"
  "waited=true"
  "independent_process_alive=$([bool](Get-Process -Id $p.Id -ErrorAction SilentlyContinue))"
) | Set-Content -Path "$Evidence\tray-diagnostic-app-exit.txt" -Encoding UTF8

@(
  "timestamp=$((Get-Date).ToString('o'))"
  "pid=$($p.Id)"
  "exit_code=$exitCode"
  "independent_process_alive=$([bool](Get-Process -Id $p.Id -ErrorAction SilentlyContinue))"
) | Set-Content -Path "$Evidence\tray-quit-process-exit.txt" -Encoding UTF8

$patterns = @(
  "MODESK_DIAG tray_set",
  "MODESK_DIAG tray_set_queued",
  "MODESK_RESULT tray_set",
  "MODESK_RESULT tray_set_delayed",
  "MODESK_EVENT tray",
  "MODESK_TRACE tray_quit",
  "MODESK_RESULT tray_quit",
  "MODESK_DIAG host_run_returned",
  "MODESK_TRACE init"
)
Select-String -Path "$Evidence\tray-diagnostic-app-stdout.txt" `
  -Pattern ($patterns -join "|") |
  ForEach-Object { $_.Line } |
  Set-Content -Path "$Evidence\tray-quit-evidence.txt" -Encoding UTF8

Get-Content -Raw -Path "$Evidence\tray-quit-evidence.txt"
Get-Content -Raw -Path "$Evidence\tray-diagnostic-app-exit.txt"
```

判定 host drain：

- host-owned drain 路径应出现
  `MODESK_RESULT tray_quit outcome=Queued`，随后 app 返回并输出
  `MODESK_DIAG host_run_returned timestamp_ms=... context=...`；同时 `exit_code=0`
  且独立进程查询为空。
- 若 `tray_quit outcome=Unavailable`，走注入 callback fallback；callback 直接
  `@env.exit(0)`，不会输出 `host_run_returned`。保存原始原因，不能把它写成
  hosted `QuitIntentSource` host drain 成功。
- 若进程无退出或退出码非 0，单独记录为失败/待查，不要补写成功。

### 3.1 Persistence 重启恢复与 root-cause 对照

退出后先确认 JSON 文件和 app 日志，再重启同一个 diagnostic build 使用同一个
`MODESK_HISTORY_PATH`，验证 `history_load`。以下重启由脚本关闭窗口，仅用于
load/restart 证据，不冒充托盘物理 Quit：

```powershell
$p2 = Start-Process -FilePath $AppExe `
  -WorkingDirectory $Repo `
  -RedirectStandardOutput "$Evidence\clipboard-persistence-restart-stdout.txt" `
  -RedirectStandardError "$Evidence\clipboard-persistence-restart-stderr.txt" `
  -PassThru
Start-Sleep -Seconds 3
$closed = $p2.CloseMainWindow()
if (-not $p2.WaitForExit(15000)) { $p2.Kill(); throw "restart run did not exit" }
@(
  "timestamp=$((Get-Date).ToString('o'))"
  "pid=$($p2.Id)"
  "CloseMainWindow=$closed"
  "exit_code=$($p2.ExitCode)"
) | Set-Content -Path "$Evidence\clipboard-persistence-restart-exit.txt" -Encoding UTF8
Select-String -Path "$Evidence\clipboard-persistence-restart-stdout.txt" `
  -Pattern "MODESK_RESULT history_load|MODESK_TRACE init|MODESK_RESULT history_persist" |
  ForEach-Object { $_.Line } |
  Set-Content -Path "$Evidence\clipboard-persistence-restart.txt" -Encoding UTF8
Get-Content -Raw -Path "$Evidence\clipboard-persistence-restart.txt"
```

成功判据是独立读取 `clipboard-history.json` 有
`schema_version=1`、最新在前且无重复，重启日志为
`MODESK_RESULT history_load outcome=Success items=N`。若 app 仍记录
`history_persist outcome=Failure ... file write failed`，不要称 persistence
通过。对同一会话/路径做 PowerShell 写探针以确认 OS/ACL 是否可写：

```powershell
$psProbePath = "$Evidence\clipboard-history-powershell-write-probe.json"
'{"schema_version":1,"entries":["powershell-write-probe"]}' |
  Set-Content -Path $psProbePath -Encoding UTF8
@(
  "timestamp=$((Get-Date).ToString('o'))"
  "source=PowerShell-session-1-not-MoUI-host-file-service"
  "path=$psProbePath"
  "exists=$(Test-Path $psProbePath)"
  "bytes=$((Get-Item $psProbePath -ErrorAction SilentlyContinue).Length)"
) | Set-Content -Path "$Evidence\clipboard-persistence-rootcause.txt" -Encoding UTF8
```

PowerShell 可写只排除部分 OS/ACL/路径问题，不能代替 MoUI host file service
对照；若 app 失败而 standalone 成功，需继续隔离 packaged/source build、host
file service、路径与编码，不能在本手册中预先断定根因。

## 4. Timer FFI 真机复现（自动证据）

在会话 1 分别运行 raw 与 public 模式，避免一条路径的异常污染另一条。raw
路径复现 MoUI 0.11.3 的 `windows_timer_start` 公共 FFI 声明；public 路径通过
`@platform_host.windows_timer_source()` 走同一个公共 API。

```powershell
$env:MODESK_TIMER_PROBE_DELAY_MS = "3000"
$env:MODESK_TIMER_PROBE_INTERVAL_MS = "250"

$env:MODESK_TIMER_PROBE_MODE = "raw"
$raw = & $TimerProbeExe 2>&1
$rawCode = $LASTEXITCODE
$rawReport = @("PROBE_EXIT=$rawCode") +
  @($raw | Where-Object { $null -ne $_ })
$rawReport | Set-Content -Path "$Evidence\timer-probe-raw.txt"

$env:MODESK_TIMER_PROBE_MODE = "public"
$public = & $TimerProbeExe 2>&1
$publicCode = $LASTEXITCODE
$publicReport = @("PROBE_EXIT=$publicCode") +
  @($public | Where-Object { $null -ne $_ })
$publicReport | Set-Content -Path "$Evidence\timer-probe-public.txt"

@(
  "=== raw (exit=$rawCode) ==="
  $rawReport
  "=== public (exit=$publicCode) ==="
  $publicReport
) | Set-Content -Path "$Evidence\timer-probe.txt" -Encoding UTF8
Get-Content -Raw -Path "$Evidence\timer-probe.txt"
```

raw 输出记录 `start_handle_nonzero/value`、`start_elapsed_ms`、`result_ticks`、
`elapsed_ms`、`cancel_called/reason`；public 输出记录
`cleanup_returned_some`、ticks、elapsed、`post_cancel_ticks`。MoUI public API
不暴露 native handle，因此 public `cleanup_returned_some=true` 只表示 adapter
返回了 cleanup closure，不能写成 native start 返回值非零。若进程崩溃，保留
`PROBE_EXIT` 与 stderr/异常原文，不把 0 ticks 写成“timer 不可用已证实”或
“fallback 通过”。MoDesk app 当前仅在 clipboard events 无 active handler 时
启用 timer fallback，尚无 Windows env 强制关闭 events 的开关；fallback/race
逻辑目前只有 Linux fake 测试，不能在 Windows 真机声称已验证 fallback。

## 5. 真机取证状态与对应命令

| 证据项 | 本手册对应命令/路径 | 当前状态边界 |
| --- | --- | --- |
| Tray 物理 overflow/菜单 Open/Quit | 第 2–3 节；`tray-overflow-*`、`tray-menu-*`、`tray-open-*` | 本轮未做 owner 物理操作，仍 Unverified；此前 owner 报告图标存在且可用 |
| Tray early/delayed 诊断与 raw probe | 第 1–3 节；`tray-diagnostic-*` | 本轮 early/delayed `tray_set` Success，raw `NIM_ADD`/`NIM_MODIFY`/`NIM_DELETE` TRUE、error 0；旧 Failure 未复现，根因未证明 |
| Clipboard JSON persistence 与重启恢复 | 2.4、3.1；`clipboard-history.json`、`clipboard-persistence-*` | 本轮 pass：items 1–8、schema 1、8 entries、duplicate 0、重启 load 8；旧 failure 未复现 |
| Notification actionless fallback / 物理 toast / click | 2.5；`notification-physical-observation.txt`、原始 stdout | fallback 自动 Success x12；named action button 仍不可用，物理显示/点击/event delivery 仍 Unverified |
| Shortcut hide/show 中间与恢复后 OS 状态 | 2.2–2.3；`shortcut-*`、`tray-open-state.txt` | 本轮未按键；仍需 owner 物理 press 与独立 `IsIconic` capture |
| Clipboard `Copy back #2` after-readback | 2.4；`clipboard-readback-before/after.txt` | 本轮 before readback 匹配 Baseline、`#2` 为 Target；owner 未物理点击，after-readback 仍缺 |
| Timer raw/public FFI | 第 4 节；`timer-probe-*.txt` | 本轮 raw/public 均 exit 0 但 0 ticks，复现 FFI 缺口；0 ticks 不是通过，fallback 尚无 Windows events-unavailable 路径 |
| Tray Quit host drain | 第 3 节；`tray-quit-evidence.txt`、`tray-quit-process-exit.txt` | 本轮仅脚本 `CloseMainWindow` exit 0 后观察到 `host_run_returned`；物理托盘 Quit 仍未执行 |

以下项目为**可选/需额外配置**：

- AUMID 注册与 packaged COM activator：额外打包/注册查询；本仓库尚无独立
  Windows probe，不能以 AppIdentity 配置替代。
- Notification 具名 `open` action 按钮与事件：MoUI 0.11.3 明确拒绝 action
  buttons，需上游支持后才能验证，本轮不改 MoUI。
- Clipboard event 不可用时的 timer fallback 运行时路径：需先在 Windows 环境
  强制/模拟 events unavailable 或提供独立探针，当前只有 Linux fake 测试。

不提交临时脚本/`.review-pr2/`。本轮自动 raw 文件已保存在
`docs/evidence/windows/final/` 并随证据提交；后续 owner 物理文件按明确来源和
时间保存，不得伪造 Windows 结果。

## Owner 最短执行顺序（本轮后剩余项）

1. 本轮已完成自动步骤：第 0 节 head 核对、第 1 节构建、第 2.1 节 diagnostic
   app + raw tray probe、2.4 的 persistence 写入/JSON inspect、3.1 重启恢复、
   第 4 节 raw/public timer probe，以及脚本 `CloseMainWindow` 关闭。
2. 第 2.2–2.3 节：owner 物理展开/收起 tray overflow、打开菜单并点击 `Open`，
   保存截图和事件日志；随后物理按两次快捷键，并在中间/恢复后独立采集
   `IsIconic`/窗口状态。
3. 第 2.4–2.5 节：owner 物理点击 `Copy back #2` 并立即独立 after-readback；
   物理观察 toast 显示/点击并保存 event 日志。
4. 第 3 节：owner 物理点击托盘菜单 Quit，等待退出并保存 `tray_quit`、
   `host_run_returned`、exit code 和独立进程状态。
5. 可选额外探针：AUMID 注册与 packaged COM activator；若 owner 决定追查旧
   persistence failure，则在同 session/env/path 重新隔离 app/host file service。
6. 仍未出现的证据保持 `Unverified`，不得宣称 Windows 全 L3 通过。
