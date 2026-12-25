# Windows L3 当前状态与真机重测清单

## 顶部状态（2026-12-25）

- owner 已在 Windows 真机 **LAPTOP-9MQ4MLTN**（HUAWEI KLVL-WXX9，Windows 11
  Pro 10.0.26300 / build 26300，physical machine，session 1）自行完成一轮 L3，
  并把 Windows 入口、证据与 MoUI 0.11.3 pin 推到 PR #2；原始轮次 head 为
  `f80bd30dba40fe05ba2652a111198a1f42ed6503`。当前证据报告是
  `docs/evidence/windows/final/report.md`。
- **WinBot 未配对/不可达，旧 handoff 从未发送。** 本文件不再是交给 WinBot 的
  待发送指令，而是 owner 已完成一轮后的真实状态、剩余 Windows 真机重测清单和
  历史设置参考。不得把本文件当作全部 L3 已通过。
- 当前仓库已有 `web`、`windows`、`linux` 平台入口；Windows entry 在
  `windows_skia/main.mbt`，依赖 pin 为 MoUI `0.11.3`、`moui_skia_renderer@0.11.3`、
  `moui_web_renderer@0.11.3`。旧 handoff 中“仓库只有 web/linux、Windows 由
  WinBot 添加并验证”的描述已过时。
- 新追加提交在 `windows_skia` 增加 opt-in tray diagnostic、独立
  `tools/windows_tray_probe` / `tools/windows_timer_probe`，并新增
  `docs/windows-l3-verification-runbook.md`。这些是 Windows 真机待执行的诊断/探针，
  不是 Windows 运行时结果；默认 app 行为仍不变。
- **Tray owner 最新口径覆盖旧假设**：owner 在真机右下角隐藏/overflow 通知区
  看到 MoDesk 托盘图标，并报告托盘功能均可用。该结论是 owner 物理观察，不是
  仓库中的自动截图、点击轨迹或菜单事件。自动化日志仍记录 `tray_set Failure`
  (`Windows tray item could not be created`)，UIA 查询 `ToolbarWindow32` 为 0；
  在 Windows 11 上 UIA 找不到 overflow 图标不能证明图标不存在。不要再写 tray
  unavailable，也不要写“没有图标可点”或“物理步骤 blocked”。

## 当前已确认与未确认边界

当前 MoUI 0.11.3 已提供 #172 clipboard change events、#171
`WindowControlSource::show()` / `can_show()`、#173 `QuitIntentSource`；#170 至
#175 均已关闭，0.11.3 已发布。MoUI current open issues 为 0。历史 Linux
0.11.2 证据在 `docs/evidence/report.md`，本轮没有重跑 Linux 0.11.3。

| 能力 | 当前 Windows 结果 | 证据边界 |
| --- | --- | --- |
| Tray | **可用 — owner-reported** | owner 看到隐藏/overflow 图标并报告功能可用；自动日志 `tray_set Failure`、UIA 0 与 owner 观察的矛盾仍需诊断。物理显隐/展开、菜单 Open/Quit 和自动证据未完成。 |
| Global shortcut | partial | `Registered`，owner 物理 `Ctrl+Shift+D` 产生事件与 queued hide/show 日志；没有独立中间 minimized/iconic 与恢复后状态捕获。 |
| Clipboard capture | pass | 11 次外部变化经 #172 事件在内存中捕获；原始文件只保留部分代表 token 和 history #11，不能反推全部 token 名。 |
| Clipboard write-back | partial / unverified | `clipboard_write outcome=Success` 有命令日志；独立 readback 返回 worker 预置的同一个 rerun4 token，未见证写入瞬间，不能证明真正改写。 |
| JSON persistence | failed | app 内 `file write failed`，同 env/path standalone fsprobe 成功，无 `history.json`；schema/顺序/去重/limit/重启未验证，根因未定位。 |
| Notification send | unavailable（原始带 action 请求） | MoUI 0.11.3 拒绝 `Windows toast action buttons are not supported; send without actions`；没有 toast。后续 MoDesk 代码已对该精确失败消息增加无 action 重试，Windows 运行时仍待重测。 |
| Toast click/action | unverified | 原始轮次无 toast；AUMID `dev.moui.modesk` 仅为配置，manifest validation skipped，无独立 COM activator/注册探针；init 记录 `notification_events=false`。 |
| Window hide/show (#171) | partial | queued hide/show 日志和 pre-cycle UIA `show/unminimize=true`, `iconic=False` 存在；缺中间/恢复后 iconic 独立状态捕获。 |
| Timer fallback (#172) | Windows unavailable | 原始 timer probe `handle=0`, `nonzero=false`, 3.03s 0 ticks；静态 ABI 诊断需 Windows 真机复验。MoDesk 后续 fallback/race 逻辑只在 Linux fake 测试。 |
| Quit intent | local logic tested; Windows runtime unverified | `windows_skia/main.mbt` 已共享 hosted `QuitIntentSource`，tray Quit queue host drain，source unavailable 时回退注入 callback；Linux fake 测试通过，Windows tray menu Quit/host drain 仍待真机。 |
| Model visible intent | partial representation | `Model.visible` 表示 app 请求 hide/show intent，不表示 OS 实际 iconic/restored 状态；需独立窗口状态捕获。 |

## 剩余 Windows 真机重测清单

1. **Tray 的物理交互与自动证据（owner 已报告功能可用）。**
   - 捕获右下角隐藏/overflow 区的托盘图标截图；明确记录截图时间、窗口/Explorer
     状态和是 owner 观察还是自动采集。
   - 物理展开/显示、隐藏/收起 tray overflow；不要用 UIA `ToolbarWindow32` 为 0
     推断无图标。
   - 物理打开托盘菜单，确认 `Open` / `Quit` 标签；保存菜单截图、`MenuOpened`
     日志和实际触发的 `Action open/quit` 日志。
   - 物理点击 `Open`、`Quit`，观察窗口状态和进程退出并保存独立结果。
2. **诊断 `tray_set` 报 Failure 但图标存在的原因（只读 MoUI，不改主仓）。**
   - 当前日志 message 精确映射 MoUI Windows channel 的 native 返回 `0`
     (`MOUI_WINDOWS_TRAY_FAILED`)，不是线程错位 `-1` 或 unsupported `-2`。
     `windows_tray.cpp` 的空 id/title、无效 actions blob、图标加载失败或
     `Shell_NotifyIconW` 返回 FALSE 都返回 0；generic message 不能区分具体分支。
   - 本地非 Windows 探针已确认 MoDesk 的 `open/Open`、`quit/Quit` 32 字节
     actions blob 编码、FFI Bytes ABI、ASCII id/label/tooltip 正确；`icon=None`
     走 `LoadIconW(NULL, MAKEINTRESOURCEW(32512))`。因此 `Shell_NotifyIconW`
     返回 FALSE 是最可疑分支，但**根因尚未证实**。
   - 静态时序线索：`windows_skia/main.mbt` 的 environment 和
     `new_program_with_dimensions` 在 `@apphost.run_app(...).backend(...).run()`
     之前构造；runtime constructor 的 `initial_effects`（含 `tray_set_effect`）
     会在 host pump/主窗口启动前同步执行。旧 Windows p5 探针在
     `run_async_pump(frame_interval_ms=8)` 后约 1200ms 才 `tray_set`，同 build
     family 返回 `TRAY_SET_OK`。NIM_ADD 壳未就绪、图标来自旧实例或其他路径都只是
     假设。
   - 真机诊断应记录 native return 与 `GetLastError`，比较 host pump/首帧前
     立即 `tray_set` 和延迟重试结果。若需要改 MoUI 源码诊断，必须另行获得 owner
     明确同意；本轮未改 MoUI、未开 upstream issue/PR。只有在真机证实后再决定登记。
   - 仓库现已提供可执行准备：
     `MODESK_TRAY_DIAGNOSTIC=1` 保留原始 early `tray_set` outcome/code/message，
     并在首帧后 1200ms 追加一次同一 tray id 的 delayed retry；
     `moon build tools/windows_tray_probe --target native` 后运行 raw Win32 probe，
     直接记录 early/delayed `Shell_NotifyIconW` TRUE/FALSE、紧邻
     `GetLastError`、PID/TID/session 与窗口/线程上下文。MoUI 公共 API 不暴露
     native 返回码与 `GetLastError`；probe 是独立 Shell 调用，不能唯一证明 MoUI
     失败分支。精确命令与输出路径见
     `docs/windows-l3-verification-runbook.md`。以上均尚未在 Windows 执行。
3. **JSON persistence 根因与完整恢复。**
   - 复现 app 内 `file write failed`，同时用同 session/env/path 的 standalone
     fsprobe 对照；隔离路径、编码、权限、session 和 host file service 因素。
   - 生成 `history.json` 后独立读取验证 `schema_version=1`、最新在前、去重、
     limit=8，以及重启后 `history_load outcome=Success items=N`。
4. **Notification send / click / action。**
   - 原始带 `open` action 请求的失败记录保持不变；后续代码只对
     `Windows toast action buttons are not supported; send without actions` 精确
     消息重试 actions=[]，需要在 Windows 运行时验证结果和日志
     `notification_action_fallback`，不能声称 toast 已展示。
   - 单独探测 AUMID `dev.moui.modesk` 是否实际注册，以及 packaged COM activator
     是否存在；manifest validation skipped 不是注册证明。
   - 当前没有 notification event source (`notification_events=false`)；即便产生
     actionless toast，仍需独立通知事件/点击路径证据。具名 action button 本身仍受
     MoUI 0.11.3 限制，toast click/action 不做 pass。
5. **Shortcut 与窗口实际状态。**
   - 已有 `Registered`、owner 物理按键与 queued hide/show；在两次按键之间及恢复后
     用 `IsIconic`/窗口截图独立记录 actual state。不能仅用 `Model.visible` 或
     queued 日志证明最小化/恢复成功。
6. **Clipboard 独立 write-back 见证与事件 capture 复核。**
   - 先放一个不同 baseline token，确认 `Get-Clipboard` 值；物理点击 Copy back
     目标行，写入瞬间前后独立 readback，证明值从 baseline 变为目标 token。
     仅返回 worker 预置的同一 token 不构成改写证明。
   - Capture 目前按 11 次 #172 事件与内存历史 #11 判 pass；如果重测，保留每次
     外部 token 和对应 event/sequence，避免原始命名缺失的歧义。
7. **Timer FFI 与 fallback。**
   - 在 Windows 真机运行新 `tools/windows_timer_probe`：分别设置
     `MODESK_TIMER_PROBE_MODE=raw` / `public`，记录
     `start_handle_nonzero/value`、ticks、elapsed、cancel 结果与进程退出；
     保存到 `docs/evidence/windows/final/timer-probe-raw.txt`、
     `timer-probe-public.txt`、`timer-probe.txt`。
   - MoDesk 后续仅在 clipboard events 无 active handler 时启动 timer fallback，
     并对 poll request/capture generation 做 stale 防护；在真机验证事件可用分支
     不启动 timer、事件不可用分支正常 poll、交错时 stale poll 不覆盖新事件。
8. **Quit intent 真机运行。**
   - 托盘菜单物理 Quit：记录 `MODESK_RESULT tray_quit outcome=Queued`/fallback
     路径、host drain、进程退出码和独立进程状态；验证共享 hosted
     `QuitIntentSource` 在 Windows host 真正触发退出。

## 构建与验证参考

Linux 修改后的 head 树验证只用于编译/逻辑证明，不等同于 Windows 运行时：

```sh
export LIBRARY_PATH=/home/chuang/.local/lib
moon check --target native
moon test app --target native
moon test app --target wasm-gc
moon check --target wasm-gc
moon build web_wasm --target wasm-gc
moon build windows_skia --target native
moon build tools/windows_tray_probe --target native
moon build tools/windows_timer_probe --target native
python3 -m json.tool checks/desktop-capabilities.json
```

原始 Windows 轮次记录（见 `docs/evidence/windows/final/`）：`moon check` 0、
`moon test app` 13/13、Windows Skia build 0、`moui package windows ... --no-build`
`ok: true` 但 manifest validation skipped；整仓 Linux backend MSVC C2055 是已知
unrelated 失败。后续提交在 Linux 上增加 fake 测试与 actionless notification 回退，
`moon test app` 在 native 与 wasm-gc 均为 18/18；最新诊断提交又增加 5 个 fake
测试，Linux native/wasm-gc 均为 23/23。Windows runtime 尚未重跑；Linux 上
`moon run tools/windows_tray_probe` / `tools/windows_timer_probe` 输出
`windows_runtime_observed=false` 的 non-Windows stub，不是 Windows 证据。

## 历史 WinBot 操作参考与明确不再执行

旧版 handoff 的 WinBot 设置/采集步骤可作为真机重测的历史参考，但以下假设已被
当前事实覆盖：

- “仓库只有 web/linux、由 WinBot 添加 Windows entry” → owner 已完成 Windows
  入口并推送 PR #2。
- “Windows tray 没有图标可点/物理动作 blocked” → owner 报告隐藏区图标存在且
  托盘功能可用；剩余是物理交互验证/自动证据与 `tray_set` 失败诊断。
- “0.11.2 无 clipboard events、无 show/unminimize、无 quit intent” → 当前
  MoUI 0.11.3 已提供这些 API。
- “Windows toast click 需要先验证” → 原始 send 已明确被 action buttons 拒绝；
  后续 actionless 回退 + AUMID/COM + event delivery 仍需 Windows 真机验证。

## 边界与禁令

- 不修改 `wzzc-dev/MoUI` 主仓，不建 MoUI issue/PR，不为诊断改上游源码。
- 不向 WinBot 发 handoff；旧 handoff 未发送。
- 不用 `SendInput`、UIA invoke 或脚本合成点击冒充物理触发；辅助注入只能单列 L2。
- 不把 `moui agent screenshot` 空环境静态图或 owner 口头观察伪造成自动日志。
- 不删除 app 的 notification action 或改代码伪造 Windows toast 成功。
- 不把 Linux 编译/fake 测试写成 Windows runtime 通过。
