# Windows L3 当前状态与真机验证清单

## 顶部状态（2026-12-27 同步；诊断轮执行于 2026-12-26）

- owner 已在 Windows 真机 **LAPTOP-9MQ4MLTN**（HUAWEI KLVL-WXX9，Windows 11
  Pro 10.0.26300 / build 26300，physical machine，session 1）完成过一轮 L3；
  2026-12-26 的自动诊断轮又在同一真机 session 1、原诊断执行 head `76d41a2`
  上完成。该诊断轮通过 **Mac Bot handoff 交由 WinBot 执行**，自动项已取证；
  证据与结论保存在 `docs/evidence/windows/final/report.md`。
- 本轮完成的是 runbook 的自动步骤（构建、tray early/delayed 诊断与 raw probe、
  clipboard persistence/restart、timer raw/public probe、脚本
  `CloseMainWindow` 关闭）。owner 物理步骤未执行，因此 tray overflow/菜单
  Open/Quit、快捷键 hide/show 中间 `IsIconic`、`Copy back #2` 写回后读回、
  物理 toast 显示/点击、托盘菜单 Quit host drain 仍为 **Unverified**。不得把本
  文件当作全部 L3 已通过。
- 本轮只用 `CloseMainWindow` 正常关闭进程并观察到 exit 0；没有合成输入、没有
  杀进程、没有把 WinBot 自动执行冒充 owner 物理操作。
- 当前仓库已有 `web`、`windows`、`linux` 平台入口；Windows entry 在
  `windows_skia/main.mbt`，依赖 pin 为 MoUI `0.11.3`、`moui_skia_renderer@0.11.3`、
  `moui_web_renderer@0.11.3`。旧 handoff 中“仓库只有 web/linux、Windows 由
  WinBot 添加并验证”的描述已过时。
- 新追加提交在 `windows_skia` 增加 opt-in tray diagnostic、独立
  `tools/windows_tray_probe` / `tools/windows_timer_probe`，并新增
  `docs/windows-l3-verification-runbook.md`。默认 app 行为仍不变。
- **Tray 口径已同步到本轮诊断证据**：owner 此前在真机右下角隐藏/overflow 通知区
  看到 MoDesk 托盘图标并报告功能可用；这是 owner 物理观察。本轮 PID 20924 记录
  early `MODESK_RESULT tray_set outcome=Success`（47 ms）与 delayed
  `tray_set_delayed outcome=Success`（1625 ms），独立 raw probe 记录
  `NIM_ADD`/`NIM_MODIFY`/`NIM_DELETE` 均 TRUE 且 `get_last_error=0`。之前保存的
  `tray_set Failure` 本轮未复现，根因仍未证明；UIA `ToolbarWindow32` 为 0 仍不能
  证明 overflow 图标不存在。本轮 owner 未物理展开/点击菜单，所以物理交互仍
  Unverified。

## 当前已确认与未确认边界

当前 MoUI 0.11.3 已提供 #172 clipboard change events、#171
`WindowControlSource::show()` / `can_show()`、#173 `QuitIntentSource`；#170 至
#175 均已关闭，0.11.3 已发布。MoUI current open issues 为 0。历史 Linux
0.11.2 证据在 `docs/evidence/report.md`，本轮没有重跑 Linux 0.11.3。

| 能力 | 当前 Windows 结果 | 证据边界 |
| --- | --- | --- |
| Tray | diagnostic automatic Success; physical Unverified | 本轮 early/delayed `tray_set` 均为 Success，raw probe Add/Modify/Delete 均 TRUE、error 0；旧 Failure 本轮未复现且根因未证明。owner 物理观察保留；overflow/Open/Quit 本轮未操作，仍 Unverified。 |
| Global shortcut | partial | `Registered`；此前 owner 物理 `Ctrl+Shift+D` 产生事件和 queued hide/show 日志。本轮未按键，仍缺中间 minimized/iconic 与恢复后状态捕获。 |
| Clipboard capture | pass | 本轮 12 次 `clipboard_read changed=true` 经 #172 事件捕获；此前轮次内存 history 到 #11，原始文件只保留部分代表 token，不能反推全部 token 名。 |
| Clipboard write-back | partial / unverified | 本轮 before readback 独立确认等于 Baseline，`#2` 为 Target，`matches_baseline=True`；owner 未物理点击 `Copy back #2`，没有 write 日志或 Baseline→Target after-readback。此前 rerun4 readback 仍是预置同 token。 |
| JSON persistence | pass (diagnostic round) | `history_persist outcome=Success` items 1–8；JSON inspect 为 `schema_version=1`、8 entries、`duplicate_count=0`；重启 `history_load outcome=Success items=8`、exit 0。之前 `file write failed` 本轮未复现，旧根因仍未解释。 |
| Notification send | action request Failure; actionless fallback Success; physical toast Unverified | 本轮 12 次带 `open` action 请求均 Failure，随后 12 次 actions=none fallback 均 Success；action button 仍不可用。owner 未物理看到 toast，物理投递/点击仍 Unverified。 |
| Toast click/action | unverified | 无物理 toast/action 证据；AUMID `dev.moui.modesk` 仅为配置，manifest validation skipped，无独立 COM activator/AUMID 探针；init 记录 `notification_events=false`。 |
| Window hide/show (#171) | partial | 此前 queued hide/show 日志和 pre-cycle `show/unminimize=true`, `iconic=False` 存在；本轮未按快捷键，仍缺中间/恢复后 `IsIconic` 独立捕获。 |
| Timer fallback (#172) | FFI gap reproduced; ticks 0; fallback Unverified | raw probe exit 0、`start_handle_nonzero=true` 但 3015 ms 内 0 ticks；public probe exit 0、`cleanup_returned_some=true` 但 3016 ms 内 0 ticks。二者不是通过证明；MoDesk fallback/race 仅 Linux fake 测试，尚无 Windows events-unavailable 路径。 |
| Quit intent | partial; script-close marker observed; tray Quit Unverified | `CloseMainWindow=True`、exit 0 后观察到 `MODESK_DIAG host_run_returned`；没有 tray `Action quit` / `tray_quit` / tray 事件，物理托盘菜单 Quit 与 host drain 仍 Unverified。 |
| Model visible intent | partial representation | `Model.visible` 表示 app 请求 hide/show intent，不表示 OS 实际 iconic/restored 状态；需独立窗口状态捕获。 |

## 本轮自动取证结论

1. **Tray 诊断已完成自动项。** PID 20924 的 early `tray_set`（47 ms）和首帧后
   延迟 `tray_set_delayed`（1625 ms）均为 Success；独立 raw probe 的
   `NIM_ADD`、`NIM_MODIFY`、`NIM_DELETE` 均 TRUE 且紧邻 `get_last_error=0`。
   此前 `tray_set Failure` 的 raw 日志仍保留，但本轮未复现。静态源码仍显示
   MoUI 将 native 返回 `0` 映射为 generic message，raw probe 不能证明 MoUI
   内部具体分支，因此**根因未证明**，本轮未改 MoUI。`windows_skia/main.mbt`
   的 startup timing 仍是候选假设，而不是已证实结论。
2. **Clipboard persistence 与重启恢复已完成。** items 1→8 后
   `history_persist outcome=Success`，独立 JSON inspect 确认 `schema_version=1`、
   8 entries、最新在前、`duplicate_count=0`；同路径重启 PID 9888 得到
   `history_load outcome=Success items=8` 且 exit 0。此前 `file write failed`
   未复现；其旧 app/host file service 行为未重新归因，留给 owner 决定是否登记。
3. **Notification actionless fallback 已完成自动验证。** 12 次 action 请求保留
   `notification_send outcome=Failure`，12 次 fallback 记录
   `notification_fallback outcome=Success`。这只证明自动日志路径成功，不证明
   toast 显示、点击或事件投递；`notification_events=false`，named action button
   本身仍受 MoUI 0.11.3 限制。
4. **Timer FFI 缺口已在真机复现。** raw 路径 exit 0 且
   `start_handle_nonzero=true`（2440028526048），但 3015 ms 内 ticks 0、
   `cancel_called=false`；public 路径 exit 0 且 `cleanup_returned_some=true`，
   但 3016 ms 内 ticks 0、`post_cancel_ticks=0`。非零 handle/cleanup closure
   不表示 native timer 已运行；0 ticks 不能写成通过。MoDesk fallback/race 仍只
   在 Linux fake 测试覆盖，Windows 尚无 events-unavailable 路径。
5. **自动关闭观察到 host marker。** PID 20924 仅以 `CloseMainWindow` 关闭
   （True、exit 0），flush 日志末尾有 `MODESK_DIAG host_run_returned`；没有
   tray Quit 事件或 `tray_quit` 行。它只说明异步 pump 在该正常关闭路径返回。
6. **Clipboard capture/write-back 边界。** 本轮 12 次
   `clipboard_read changed=true` 维持 capture pass；before readback 独立匹配
   Baseline，但 `Copy back #2` 未被物理点击，缺少 after readback。此前 capture
   原始文件只保留部分代表 token 和 history #11，不能反推全部 token 名。

## 剩余 owner 物理验证清单

1. **Tray 的物理交互（owner 已报告功能可用）。**
   - 捕获右下角隐藏/overflow 区的托盘图标截图；明确记录截图时间、窗口/Explorer
     状态和是 owner 观察还是自动采集。
   - 物理展开/显示、隐藏/收起 tray overflow；不要用 UIA `ToolbarWindow32` 为 0
     推断无图标。
   - 物理打开托盘菜单，确认 `Open` / `Quit` 标签；保存菜单截图、`MenuOpened`
     日志和实际触发的 `Action open/quit` 日志。
   - 物理点击 `Open`，观察窗口状态、菜单事件日志并保存独立结果；后续物理
     `Quit` 单独按第 5 项验证 host drain。
2. **Shortcut 与窗口实际状态。**
   - 已有 `Registered`、owner 物理按键与 queued hide/show；在两次按键之间及恢复后
     用 `IsIconic`/窗口截图独立记录 actual state。不能仅用 `Model.visible` 或
     queued 日志证明最小化/恢复成功。
3. **Clipboard `Copy back #2` after-readback。**
   - 本轮已经确认 before readback 等于 Baseline、`#2` Target 已就绪；owner 需
     物理点击 `Copy back #2`，随后立即独立 readback，证明 clipboard 从
     Baseline 变为 Target，并保存 stdout 中的 `clipboard_write` 行。
4. **Notification 物理显示/点击/事件投递。**
   - action 请求 Failure 与 actionless fallback Success x12 已是本轮自动证据；
     剩余是 owner 物理观察 toast 显示、点击/Opened/Action/Dismissed 事件并保存
     截图/日志，不能用自动 fallback 日志替代。
   - 单独探测 AUMID `dev.moui.modesk` 是否实际注册，以及 packaged COM activator
     是否存在；manifest validation skipped 不是注册证明。`notification_events=false`
     表示本轮无事件源证据。
5. **Quit intent 真机运行。**
   - 托盘菜单物理 Quit：记录 `MODESK_RESULT tray_quit outcome=Queued`/fallback
     路径、host drain、进程退出码和独立进程状态；验证共享 hosted
     `QuitIntentSource` 在 Windows host 真正触发退出。本轮仅在脚本
     `CloseMainWindow` 路径看到 `host_run_returned`，不能代替托盘 Quit。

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
测试，Linux native/wasm-gc 均为 23/23。2026-12-26 诊断轮在同一 Windows 真机
session 1 完成构建、tray/timer probes 和自动证据采集；Linux 上
`moon run tools/windows_tray_probe` / `tools/windows_timer_probe` 仍只会输出
`windows_runtime_observed=false` 的 non-Windows stub，不是 Windows 证据。

## Mac Bot handoff / WinBot 本轮执行与历史参考

本轮由 **Mac Bot handoff 交由 WinBot** 在 LAPTOP-9MQ4MLTN session 1 执行自动步骤
并回传 raw 证据；它解决的是本轮自动执行路由，不改变 owner 物理操作边界。旧版
WinBot 设置/采集步骤只作为历史参考；以下假设已被当前事实覆盖：

- “仓库只有 web/linux、由 WinBot 添加 Windows entry” → owner 已完成 Windows
  入口并推送 PR #2。
- “Windows tray 没有图标可点/物理动作 blocked” → owner 报告隐藏区图标存在且
  托盘功能可用；本轮诊断又记录了 early/delayed Success 与 raw Shell TRUE/error 0。
  剩余是 owner 物理交互，旧 Failure 的根因仍未证明。
- “0.11.2 无 clipboard events、无 show/unminimize、无 quit intent” → 当前
  MoUI 0.11.3 已提供这些 API。
- “Windows toast click 需要先验证” → 原始 send 已明确被 action buttons 拒绝；
  本轮 actionless fallback 自动 Success x12，但物理 toast 显示/点击、AUMID/COM
  与事件投递仍待 owner/额外探针验证。

## 边界与禁令

- 不修改 `wzzc-dev/MoUI` 主仓，不建 MoUI issue/PR，不为诊断改上游源码。
- 本轮自动执行通过 Mac Bot handoff 交给 WinBot；不得把 WinBot 自动化结果写成
  owner 物理结果。
- 不用 `SendInput`、UIA invoke 或脚本合成点击冒充物理触发；辅助注入只能单列 L2。
- 不把 `moui agent screenshot` 空环境静态图或 owner 口头观察伪造成自动日志。
- 不删除 app 的 notification action 或改代码伪造 Windows toast 成功。
- 不把 Linux 编译/fake 测试写成 Windows runtime 通过。
