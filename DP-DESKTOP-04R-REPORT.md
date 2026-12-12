# DP-DESKTOP-04R — 验收修订与安全边界收口

- 日期：2026-12-13
- 仓库：`<REPO_ROOT>`
- HEAD：`af7eaa08c3b99247fe9927ec971bd3ed86daee04`
- 分支：`main`，`origin/main...main` ahead 34
- 工作区：未提交、未推送
- Release 二进制：`<REPO_ROOT>/desktop/target/release/deep-prediction-desktop.exe`
  - 27,825,664 B
  - SHA256 `2E34318351CA12A34D524389A710CA93313DF8141F2FD813D2D0B658D173E6A5`

本报告只记录 04R 的修订与证据。没有扩展业务功能，没有修改 Core 策略，没有访问生产 VPS，没有读写生产 Shadow 文件，没有启动 `dp-live`，没有改变 Kill Switch，没有加载交易凭据，没有真实订单。

## 1. 修复文件清单

| 文件 | 变更 |
| --- | --- |
| `desktop/src/main.rs` | 启动只做本地任务（`startup_should_probe` / `run_startup`）；`refresh_vps` 增加 `production_probe_allowed` 模式守卫；Header 刷新改为本地 `refresh_recording`，不再触发生产探测；Overwiew/Capture 的生产探测按钮在 offline 下不构建 |
| `desktop/src/theme.rs` | 新增 `kv_a11y` / `metric_a11y` / `metric_strip_a11y`；`Role::Label` 同时设置 `aria_label` 与 `aria_value`，使 Windows UIA 真正发布文本节点 |
| `desktop/src/views_shadow.rs` | Post-Gate 范围改为 `legacy_lines + 1 .. legacy_lines + post_gate_lines`；删除 `LEGACY_FIRST`；Cohort 指标条使用带 selector 的可访问节点；offline 下隐藏 Shadow 探测入口和空态按钮 |
| `desktop/src/views_backtest.rs` | Research scope 的“目标窗口 / 范围 / 来自”改为 `kv_a11y`，selector 为 `bt-scope-target` / `bt-scope-range` / `bt-scope-source` |
| `desktop/src/views_monitor.rs` | offline 下隐藏 `probe-once` / `probe`，并改写为空态说明 |
| `desktop/src/views_live.rs` | offline 下隐藏 `live-probe`，说明启动、刷新、页面初始化都不探测 |
| `desktop/src/ui_tests.rs` | 新增启动/离线/刷新/cohort a11y 测试；扩展 Research a11y 断言 |
| `docs/DP-DESKTOP-04-REPORT.md` | 修正第 145 行错误文案 `Post-Gate 1–571` → `532–571` |
| `docs/screenshots/desktop-04r/*` | 新的 WGC 截图、只读 UIA dump、采集脚本与 Git 审查输出 |
| `docs/DP-DESKTOP-04R-REPORT.md` | 本报告 |

最后时刻实验过的每行“查看”按钮、`track_focus`、`on_key_down` 以及静态“查看首条”按钮已全部移除。它们不属于 04 功能，也没有形成稳定的验收证据；最终源码只保留原有点击行 + 可访问标签方案。

## 2. Cohort 范围显示与 UI 测试

571 行真实账本下的正确标签：

- `Legacy cohort 1–531`
- `Post-Gate cohort 532–571`

`views_shadow.rs` 现在使用：

```text
post_first = legacy_lines + 1
post_last  = legacy_lines + post_gate_lines
```

不再使用 `LEGACY_FIRST` 常量。`ui_tests.rs` 的 `cohort_ranges_are_published_to_the_accessibility_tree_with_the_right_lines` 用 571 行 fixture 同时断言：

- `Legacy cohort 1–531` 存在；
- `Post-Gate cohort 532–571` 存在；
- 旧的 `Post-Gate cohort 1–571` 不存在。

真实 Release 窗口的外部 UIA dump `uia-cohort-summary.json` 也读出这两个文本节点，`cohort_legacy=true`、`cohort_post=true`。截图 `01-shadow-cohort.png` 显示同一结果。

## 3. Offline / 无参数 fail-closed

### 代码边界

- `Desk::new` 不再在 online 分支调用 `refresh_vps`。
- `startup_should_probe(_offline) -> false`，`run_startup` 只做本地录制状态、Shadow 账本与归档扫描。
- `production_probe_allowed(&self) -> !self.offline`；`refresh_vps` 入口先检查，离线时记录“已阻止生产 VPS 探测：离线模式不允许任何生产网络动作”并直接返回。
- Header 的 `刷新` 只调用 `refresh_recording`，不调用 `refresh_vps`。
- Header 的 `page-probe` 在 `Overview/Capture` 且 offline 时返回 `None`。
- Shadow / Capture / Live 的离线空态均不构建任何探测按钮。

### 测试

`ui_tests.rs` 通过：

- `startup_is_local_only_and_offline_probe_is_refused`
- `header_refresh_is_local_and_never_starts_a_probe`
- `offline_mode_hides_every_production_probe_control`

这些测试在模型层直接断言启动、刷新、页面初始化不产生探测，不访问网络，不需要 mock SSH。

### 真实 Offline Release 窗口

进程以 `DEEP_PREDICTION_DESKTOP_OFFLINE=1`、`--offline`、中性账本/数据根启动。外部 UIA 查询：

```text
probe_present=False
offline_badge / 离线·只读 = true
```

窗口 Title 为 `deep-prediction · 只读监控`，Header 只有“离线·只读”和“刷新”，没有 `探测 VPS`。截图 `01`–`04` 均为该进程。

**没有为验证访问任何真实 VPS。**

## 4. Research UIA 可读性

旧 04 的 `research_scope=false` 原因是：纯 `div` 绘制文本没有发布到 UIA；仅设置 `Role::Label` 和 `aria_label` 仍不足以让 Windows AccessKit 暴露文本。04R 在 `kv_a11y` / `metric_a11y` 中同时设置 `aria_value`，UIA 结果变为：

```text
Text | name='目标窗口 btc-updown-5m-1797020700 · 12-12 04:25 CST'
Text | name='范围 04:25:00 → 04:30:00 CST（300 秒）'
Text | name='来自 Shadow 账本第 532 行 · signal 04:29:20 CST · side Up'
```

`uia-research-summary.json` 的 `key_checks`：

```text
research_target=true
research_range=true
research_source=true
research_scope=true
```

这不是截图推断，而是真实 Release 进程的 Windows UIA ControlView dump。`research_scope=false` 的旧证据问题已由新的外部 UIA 反证。

## 5. 后台截图方法与真实 Release 证据

`docs/screenshots/desktop-04r/capture.ps1` 只调用已验证的 WGC helper：

- helper：`%TEMP%\dp-wgc\target\release\dp-wgc.exe`
- 353,792 B
- SHA256 `D09E3B8154935DBDBDEF9902686279BD37BB334BBE057511CEDD621CD8796C2A`
- `windows_capture`，`CursorCaptureSettings::WithoutCursor`

脚本没有 `SetForegroundWindow`、`SetFocus`、`SendInput`、`CopyFromScreen`，也没有切换用户虚拟桌面。截图为真实 Release 窗口，2164×1397 左右（窗口客户区），不含鼠标指针。

四张最终截图：

| 截图 | 内容 | 大小 | SHA256 |
| --- | --- | --- | --- |
| `01-shadow-cohort.png` | Legacy 1–531 / Post-Gate 532–571，571 行，离线页 | 250,869 B | `6D8B449A1BDF966DFC827AE6D8339B1B0ED27FFB901416A6D433F304C2EB258D` |
| `02-shadow-inspector.png` | 第 532 行 Inspector、两轨成交、PnL、Open in Replay / Analyze in Research | 306,860 B | `D4113FE3B278EB2194ED2F3B01BACF86DA70BFFC2FB8CFDA8C74A4EA347A5A82` |
| `03-research-scope.png` | Research scope：目标窗口、300 秒范围、Shadow 第 532 行 | 195,995 B | `B24C854B837D0702A72F455970B52548F6AC094685BC9B9B7A58A983B7562FDA` |
| `04-replay-unavailable.png` | 精确窗口不可用的 Replay 状态 | 104,307 B | `A3496877BD823EC44918841096F0D479001DAB4513C1593651E731712F8ED31F` |

截图中的路径只有中性证据根 `C:\dp04r\evidence`；没有本机用户目录、临时目录或仓库路径。

## 6. 测试结果

```text
cargo test --bin deep-prediction-desktop
107 passed; 0 failed; 1 ignored
```

被忽略项是真实 10C 账本专项。用 `DEEP_PREDICTION_SHADOW_LEDGER=<LOCAL_TEMP>/dp10c/shadow_trades.jsonl` 显式运行：

```text
shadow_ledger::tests::shadow_ledger_10c_snapshot_matches_the_report ... ok
1 passed; 0 failed; 107 filtered out
```

真实统计：

```text
legacy=531 post=40 records=40 settled=40 pending=0
up/down=24/16 wins/losses=35/5 agree=32/8
250ms  filled=38 no_match=1 unhealthy=1 wins=33 losses=5 pnl=13.030844
1000ms filled=36 no_match=4 unhealthy=0 wins=31 losses=5 pnl=11.084007
```

账本副本：`<EVIDENCE_ROOT>/shadow_trades.jsonl`，733,811 B，571 行，SHA256 `275ADE9727336A6F9235E00C45AAFF263764095B3E7C71F7719C9631F4F9B344`。

## 7. Git 差异审查

命令输出已保存为：

- `docs/screenshots/desktop-04r/git-status-short.txt`
- `docs/screenshots/desktop-04r/git-diff-stat.txt`
- `docs/screenshots/desktop-04r/git-diff-name-only.txt`
- `docs/screenshots/desktop-04r/git-diff-w-name-only.txt`

结论：

- tracked diff：56 个文件，13,018 insertions，3,171 deletions。
- 其中 Desktop 内 9 个；非 Desktop 47 个。
- `git diff --name-only` 与 `git diff -w --name-only` 都是 56 个文件；**没有任何文件是纯空白/格式化差异**，每个非 Desktop 文件都有 substantive diff。
- 本轮只在 `desktop/` 内运行 `cargo fmt --all`。根 `Cargo.toml` 的 `exclude = ["desktop"]` 使 Desktop 不属于根 workspace，因此本轮 formatter 没有格式化 `crates/core` / `crates/cli`。
- 非 Desktop 的 47 个文件是本轮开始前就存在的用户未提交工作，不是本轮 04R 修改。没有对它们做精确处理，也没有 `git add` / `git commit` / `git push`。
- 上一轮全局 `cargo fmt --all` 的历史格式化范围无法从当前 diff 直接证明；但当前 56 个 tracked 文件全部有非空白 diff，没有可被认定为纯格式化的文件，因此本轮没有需要“精确回退”的纯格式化改动。
- 工作区还有大量用户既有的未跟踪文件与 `?? %TEMP%/` 早期任务遗留目录；未删除、未移动。

非 Desktop tracked 文件清单（47 个）：

```text
AGENTS.md
crates/cli/src/exec_cmd.rs
crates/cli/src/main.rs
crates/core/src/admission.rs
crates/core/src/backtest.rs
crates/core/src/collector.rs
crates/core/src/execution/executor.rs
crates/core/src/execution/live_runner.rs
crates/core/src/execution/mod.rs
crates/core/src/execution/paper.rs
crates/core/src/execution/sdk_submitter.rs
crates/core/src/execution/session_envelope.rs
crates/core/src/execution/session_issue.rs
crates/core/src/execution/session_key/auth.rs
crates/core/src/execution/session_key/batch.rs
crates/core/src/execution/session_key/identity.rs
crates/core/src/execution/session_key/lifecycle.rs
crates/core/src/execution/session_key/mod.rs
crates/core/src/execution/session_key/protocol.rs
crates/core/src/execution/session_key/tests.rs
crates/core/src/execution/session_key/transport.rs
crates/core/src/execution/session_signer_tests.rs
crates/core/src/fidelity.rs
crates/core/src/gamma.rs
crates/core/src/history_query.rs
crates/core/src/http.rs
crates/core/src/http_server.rs
crates/core/src/label_backfill.rs
crates/core/src/labels.rs
crates/core/src/lib.rs
crates/core/src/lineage.rs
crates/core/src/live/history.rs
crates/core/src/recorder.rs
crates/core/src/recording_api.rs
crates/core/src/refdata.rs
crates/core/src/reference.rs
crates/core/src/replay_query.rs
crates/core/src/settlement.rs
crates/core/src/shadow.rs
crates/core/src/storage.rs
crates/core/src/strategy.rs
crates/core/src/strategy_late.rs
crates/core/src/sweep.rs
crates/core/src/synthetic_ref.rs
crates/core/src/vps_monitor.rs
crates/core/src/wallet.rs
crates/core/src/ws.rs
```

## 8. 脱敏后的公开证据、MANIFEST 与 SHA256

公开包只含：

- 本报告（所有本机用户目录、仓库路径改为 `<REPO_ROOT>`、`<LOCAL_TEMP>`、`<EVIDENCE_ROOT>` 占位符）
- 4 张 WGC 截图
- `uia-cohort-tree.txt`、`uia-cohort-summary.json`
- `uia-research-tree.txt`、`uia-research-summary.json`
- `capture.ps1`、`dump-uia.ps1`
- `RELEASE-BINARY.txt`
- `MANIFEST.csv`

SHA256：

```text
01-shadow-cohort.png       6D8B449A1BDF966DFC827AE6D8339B1B0ED27FFB901416A6D433F304C2EB258D
02-shadow-inspector.png    D4113FE3B278EB2194ED2F3B01BACF86DA70BFFC2FB8CFDA8C74A4EA347A5A82
03-research-scope.png      B24C854B837D0702A72F455970B52548F6AC094685BC9B9B7A58A983B7562FDA
04-replay-unavailable.png  A3496877BD823EC44918841096F0D479001DAB4513C1593651E731712F8ED31F
uia-cohort-tree.txt        056104405629CACA47B6FEC5DC321DA281AB2E9C3BA57EA0C642111117D75CD4
uia-cohort-summary.json    9D5E44FEA90425338928E5BF4586EBBE22B222F7B9AEB2CD280875E2980545F1
uia-research-tree.txt      CF7C394BCAC966ECE916B65395B8D4531854A189FBF173C0F011C8341913AA16
uia-research-summary.json  18264B643467D653CA680C17D2A13326301B78D3E096E0B16E29CDDE9795B5BD
capture.ps1                CA43B9A4428BB9D92A7F691425C3EAACA65714EE4D1727841BBC75445E3A9F6D
dump-uia.ps1               1AEC12A6F24D3E58426E6030D45F067126D891F46BC5C2B450D451E2DFC05959
Release binary（未发布）    2E34318351CA12A34D524389A710CA93313DF8141F2FD813D2D0B658D173E6A5
shadow_trades.jsonl（未发布） 275ADE9727336A6F9235E00C45AAFF263764095B3E7C71F7719C9631F4F9B344
```

上表是公开仓库 blob 的逐字节结果（仓库已设 `core.autocrlf=false`，文本按 LF 发布）；`RELEASE-BINARY.txt` 同时记录正式二进制与账本哈希。下载工具 `curl.exe` 在第三次请求时被对端重置，最终核对改用 `Invoke-WebRequest -OutFile` 逐文件下载。使用 commit-pinned raw URL 绕过 `main` 分支 CDN 缓存后，12/12 个公开文件的 SHA256 与大小全部与 `MANIFEST.csv` 一致，`MANIFEST.csv` 自身下载结果也与本地副本一致。

公开仓库：`https://github.com/linx2568/dp-desktop-04r-evidence`。

### 旧公开提交历史

旧仓库 `https://github.com/linx2568/dp-desktop-04-evidence` 仍包含 04 的错误 `Post-Gate 1–571` 截图、报告和本机路径历史。04R 没有向旧仓库追加提交，也没有改写其历史。

**建议**：04R 验收通过后，由仓库所有者删除旧仓库，或将其归档并保留“历史版本仅用于 04 审计”的说明；不要继续在旧历史上追加新证据，否则旧的本机路径仍可被访问。

## 9. 生产隔离声明

- 未 SSH 生产 VPS。
- 未读写生产 Shadow 文件。
- 未停止、重启或重新部署 `dp-shadow`。
- 未启动 `dp-live`。
- 未改变 Kill Switch。
- 未加载交易凭据。
- 未做任何真实订单操作。
- 未修改 Core 策略、Shadow、ws、Gate 或 live execution。
- GUI 只使用本地只读 571 行账本副本和中性数据根；窗口为 Offline 模式。

## 10. 工作区状态

主仓库未提交、未推送，等待主控验收。临时启动快捷方式与 `C:\dp04r\evidence` 仍保留用于复核；未删除用户任何文件。

