## 本 fork 的修改说明

这是 [DicSeek/gemlatch](https://github.com/DicSeek/gemlatch) 的 fork，记录我自己的部署方式和外围更改。完整版见 [修改说明.md](修改说明.md)，托盘程序见 [windows-tray/](windows-tray/)。以下为上游 README 原文。

- **本体未改**：GemLatch 源码没有改，用官方 Release **v0.6.4** 现成程序；本 fork 只新增文件，许可证沿用上游 GPLv3。
- **Windows 托盘包装程序**（新增 `windows-tray/tray.ps1`）：上游没有托盘图标，写了个 WinForms NotifyIcon 托盘包着它管启停，右键菜单：启动 / 停止 / 重启 / 复制地址 / 换文件夹 / 日志 / 开机自启 / 退出；由托盘拉起 `gemlatch.exe`，启动参数 `--enable-shell-exec --unrestricted-fs`。
- **开机自启**：计划任务 `GemLatchTray`，登录触发启动托盘，托盘再拉起 GemLatch（登录后启动，不是开机未登录就跑）。
- **配置口径**（`%LOCALAPPDATA%\GemLatch\`）：只用**默认模式**，不开子代理（delegate）模式；权限全开放——`root.txt` 起始目录指向用户目录（Gemini 自己用 shell 定位项目），`allowlist.toml` 里 `allow_shell_exec = true`、`allow_unrestricted_fs = true`、`allowed_write_globs = ["**"]`，redaction 敏感文件拦截保持开启，默认 presets 为 `cargo_check` / `cargo_test` / `git_readonly`。踩过的坑：`allowlist.toml` 带 UTF-8 BOM 且缺必填 `presets` 时 TOML 解析报错退出，重写为无 BOM 并补 presets 后正常；`tray.ps1` 则需要 UTF-8 BOM，否则 PowerShell 5.1 读中文菜单乱码。
- **网络入口**：Tailscale Funnel 固定域名指向本机 `127.0.0.1:3006`，不用 cloudflared / ngrok；Gemini「关联应用 → 自定义」填完整 MCP 地址，客户端 ID / 客户端密码留空。
- **部署位置**：笔记本（Windows）桌面 `cchh\gemini-local-mcp`；手机服务器（Linux arm64，Termux + proot Debian）`/root/gemlatch`，同样默认模式 + 全开放，nohup + 启动脚本常驻。
- **风险提醒**：全开放意味着 Gemini 连上就能在电脑上跑任意命令、读写任意文件，唯一的门是 MCP 地址里的密钥；完整地址绝不要外传、不要提交到仓库（这里只有占位写法）。

---

[简体中文](README.zh-CN.md) | **English**

# GemLatch

[![CI](https://github.com/DicSeek/gemlatch/actions/workflows/ci.yml/badge.svg)](https://github.com/DicSeek/gemlatch/actions/workflows/ci.yml)
[![Latest Release](https://img.shields.io/github/v/release/DicSeek/gemlatch?sort=semver)](https://github.com/DicSeek/gemlatch/releases/latest)
[![License: GPL v3](https://img.shields.io/badge/License-GPLv3-blue.svg)](LICENSE)

Let Claude Code, Cursor, or Antigravity delegate heavy repo work to Gemini Web while spending `0` host tokens waiting — or use Gemini Web directly as your local Coding Agent via official MCP Developer Mode.

<p align="center">
  <img src="docs/images/demo-2-subagent-split.gif" alt="GemLatch subagent delegation demo" width="820">
</p>
<p align="center">
  <img src="docs/images/quota-comparison.png" alt="GemLatch quota comparison and dual-mode architecture" width="820">
</p>

## Prerequisites

GemLatch relies on Google's official Custom MCP Apps / Gemini Apps Developer Mode ([gemini.google.com/devmode](https://gemini.google.com/devmode)). Per Google's requirements, **all four** are mandatory or the Developer Mode entry stays hidden:

1. **Gemini / Google Account UI language set to English** (`English` / `United States`).
2. **Account and network in the US region, age 18+.**
3. **Personal Google account only** (Google Workspace business/education accounts are not supported).
4. **Gemini Apps Activity / History enabled.**

Google also requires a **public HTTPS Streamable HTTP** endpoint (MCP `2025-03-26`–`2025-11-25`) — direct `localhost` URLs and legacy SSE are not accepted, so pair GemLatch with an HTTPS tunnel (`ngrok` recommended, or `cloudflared`). Optional `delegate` mode additionally requires Chrome launched with `--remote-debugging-port=9222` and a separate `--user-data-dir` (required since Chrome 136).

## Installation

Download the archive for your platform from [GitHub Releases](https://github.com/DicSeek/gemlatch/releases/latest), extract it, and run:

```bash
# Linux / macOS — auto-creates ./secret.key (0600) on first run; Windows users can double-click start.bat
./gemlatch --root /path/to/your/project --allowlist ./allowlist.toml --key-file ./secret.key
```

For Windows PowerShell scripts (`start.ps1` / `stop.ps1` / `rotate-key.ps1`), building from source (`Rust 1.96+`), and tunnel setup, see [docs/setup.md](docs/setup.md).

## Quick Start

1. **Expose the gateway over HTTPS**: start `gemlatch` (port `3006`) and run `ngrok http 127.0.0.1:3006` (or `cloudflared tunnel --url http://127.0.0.1:3006`), then combine your domain with the auto-generated 43-char key in `./secret.key` (or `.runtime/secret.key` when using Windows `start.bat` / `scripts/start.ps1`): `https://<your-domain>/mcp/<key>`.
2. **Open Developer Mode in Gemini Web**: switch your Google account language to English (US), open [gemini.google.com](https://gemini.google.com), and click `</> Developer Mode` in the sidebar under **Preferences**.
3. **Register the Custom MCP App**: paste your full `https://.../mcp/<key>` URL, select `Streamable HTTP`, and save — confirm **8 tools** appear by default (`9` with `--enable-shell-exec`, `10` with `--enable-delegate`, up to `12` with `--enable-read-image`).
4. **Run your first local Coding Agent task**: open a new Gemini Web chat, mention `@<Your App Name>` once (not needed on follow-up turns in the same chat), and ask Gemini to inspect your repo with `workspace_snapshot` or `code_outline`. Mutating tools trigger Gemini's native **Allow / Deny** card.
5. **Run your first subagent task (optional)**: start with `--enable-delegate`, launch Chrome with `--remote-debugging-port=9222 --user-data-dir=<dir>` (signed in to Gemini), and run `gemlatch delegate --task-file task.md --mention <AppName> --new-chat --format json`.
6. **Wire up your host agent for automatic delegation**: run `gemlatch install-rule --agent antigravity --mention <AppName>` (also supports `claude` / `cursor` — writes the rule file with resolved absolute paths and app name), then **start a new chat** in your host agent so it loads the rule automatically. On Windows, double-click `start-delegate.bat` to start Mode 2 and auto-launch debug Chrome (the first time you switch from 8 to 10 tools, refresh/save the app once in Developer Mode).

> [!IMPORTANT]
> - **You must mention `@<Your App Name>` to invoke MCP tools**: in Gemini Web, include `@<Your App Name>` (the exact Custom MCP App name you registered in Developer Mode) in the **first message of every new chat** to activate GemLatch tools; follow-up turns in the same chat do not need `@`. In `delegate` / `install-rule`, pass the same name without `@` via `--mention <AppName>`.
> - **Host-agent auto-delegation requires installing the rule + opening a new chat**: after running Step 6 (`gemlatch install-rule`), open a new conversation in Antigravity, Claude Code, or Cursor for automatic delegation to take effect.

> **Troubleshooting**: For Mode 1 (Local Coding Agent), run `gemlatch doctor --skip-cdp` to check the local gateway (on Windows, run `.\scripts\verify-public.ps1 -FullSmoke` to verify the public HTTPS tunnel); for Mode 2 (`--enable-delegate`), run `gemlatch doctor` for an end-to-end check.

## Two Modes

### Local Coding Agent (Default Safe Mode)

Chat with Gemini Web about your local repo over official Streamable HTTP MCP with zero browser automation. The default mode exposes **8 sandboxed tools** under `--root`, including file creation with `safe_patch` (`create: true`), allowlisted commands with `scoped_exec`, and atomic snapshot restoration with `rollback_last`. Use `gemlatch workspace set <dir>` to switch projects without a restart. See [docs/reference.md](docs/reference.md).

- **Protocol-safe secret redaction** runs by default in v0.6.0 and is configured under `[redaction]` in `allowlist.toml`. Read tools refuse to open sensitive files such as `.env*`, `id_rsa*`, `*.pem`, and `*.key` by default. `safe_patch` rejects writes that introduce `[REDACTED` placeholders.
- **Write fences** in `safe_patch` enforce `allowed_write_globs` and `forbidden_paths`. For **optimistic concurrency**, pass the 16 hex digits from a `batch_read` `sha256:<16hex>` header as `expected_sha256` to reject stale edits before the batch writes.
- **External read-only roots** configured with `--read-root <alias=DIR>` now cover `workspace_snapshot`, `code_outline`, `code_search`, and `batch_read`. Clients that render MCP `ImageContent` can also use `--enable-read-image` to opt in to `read_image` for these roots.
- **Declaration ranges** in `code_outline` show 1-based `Lstart-Lend` lines for Rust and TS/TSX using pure Rust parsers with zero C dependencies. `git_diff` adds a budgeted **`[SYMBOL SUMMARY]`** that flags public API changes.
- **Deterministic preflight** with `workspace_snapshot(include_preflight=true)` checks Git state, project manifests and lockfiles, and CI workflow triggers without invoking a shell.

### Subagent Delegation (`--enable-delegate`)

This mode adds `get_pending_task`, `report_task_done`, and loopback Chrome CDP for single-command delegation from Claude Code, Cursor, or Antigravity. `gemlatch delegate --attach <FILE>` sends local images, PDFs, or documents directly to Gemini Web. Tool calls use official MCP, and the host receives a JSON report of up to 3 KiB while spending `0` tokens waiting. The signed-in browser handles credentials. Sign-in blocks, CAPTCHA, and Allow/Deny timeouts return `needs_human` (exit code `4`). Run `gemlatch doctor` to check the gateway, delegation, Chrome CDP, and Gemini Web readiness. See [docs/delegate-guide.md](docs/delegate-guide.md).

- **Worktree isolation** in v0.6.0 uses `--isolate` to create a clean `git worktree` outside the repository from `HEAD` or `--base-ref`. Use `--export-patch-only` to export a patch or `--share-cargo-target` to reuse the original Cargo build directory. When the task commits changes, the report includes `isolation_branch`, `commit_sha`, and a `git cherry-pick` command. Failed-task patches are saved under `.runtime/<port>/reports/`.
- **Detached execution** with `--detach` returns a task ID and worker PID. `gemlatch wait <task_id>` reads the report over loopback with `0` host tokens spent waiting. The gateway recovers orphaned leases after a crash.
- **Per-task write fences** from `--allow-write` and `--forbid-write` further constrain `safe_patch` alongside the gateway's write fences.
- **Global model cooldowns** persist across workspaces. A rate-limited dispatch returns `rate_limited` (exit code `15`) with `retry_after_sec`.

## Documentation

| Document | Description |
|---|---|
| [docs/setup.md](docs/setup.md) | Prebuilt archives, source builds, Windows scripts, ngrok/cloudflared, Gemini Web connection, testing, and troubleshooting |
| [docs/reference.md](docs/reference.md) | Dual-mode architecture, 8 default and 4 opt-in tools, `allowlist.toml` and `extra_read_roots`, secret redaction, write fences, compare-and-swap (CAS), symbol summaries, and preflight |
| [docs/delegate-guide.md](docs/delegate-guide.md) | Chrome 136 CDP setup, `--ui-mode` and `--web-model` gates, acceptance, cross-review, batch queues, `--isolate`, `--detach` and `wait`, exit codes including `15`, and `selectors.toml` |
| [docs/internal/cdp-findings.md](docs/internal/cdp-findings.md) | Internal developer reference: Chrome CDP contract and DOM selector baseline |
| [examples/README.md](examples/README.md) | Multi-language `allowlist` variants, host-agent rules, and dispatch script templates |
| [CHANGELOG.md](CHANGELOG.md) | Release history and version-by-version changes |

## Ecosystem

| Project | Role |
|---|---|
| GemLatch | Single-binary MCP gateway for local coding and multimodal Gemini Web delegation. |
| OrchRuntime | SQLite-backed DAG scheduling for concurrent Codex and GemLatch tasks. [DicSeek/orch-runtime](https://github.com/DicSeek/orch-runtime) |
| tracejit | Deterministic repository preflight, encrypted traces, and release compliance gates. [DicSeek/tracejit](https://github.com/DicSeek/tracejit) |
| mergetx | Rust declaration-level three-way merges, Cargo validation, and atomic Git ref updates. [DicSeek/mergetx](https://github.com/DicSeek/mergetx) |

## License

GNU GPLv3 (`GPL-3.0-only`) — see [LICENSE](LICENSE).
