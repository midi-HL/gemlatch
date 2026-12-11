# Windows 托盘包装程序

上游 GemLatch 没有托盘图标，`tray.ps1` 是我写的托盘包装：右键菜单管启停，不动 GemLatch 本体，升级时换 `gemlatch.exe` 即可。

> 注：仓库里这份是按实际部署的菜单功能重写的等效版（原件在部署机器上），功能与菜单一致。

## 菜单

启动 / 停止 / 重启 / 复制地址 / 换文件夹 / 日志 / 开机自启 / 退出

- 启动参数固定带 `--enable-shell-exec --unrestricted-fs`（全开放口径，见仓库根目录《修改说明.md》）
- 「复制地址」复制 `https://<Tailscale Funnel 域名>/mcp/<密钥>`；域名从 `tailscale status` 自动取，密钥读 `%LOCALAPPDATA%\GemLatch\secret.key`
- 「换文件夹」把新目录写进 `%LOCALAPPDATA%\GemLatch\root.txt` 并重启服务
- 「日志」打开 `%LOCALAPPDATA%\GemLatch\gemlatch.log`
- 「开机自启」开关计划任务 `GemLatchTray`（带勾选状态）

## 安装

1. 把官方 Release 的 `gemlatch.exe` 和本目录的 `tray.ps1` 放在同一文件夹。
2. 配置放在 `%LOCALAPPDATA%\GemLatch\`（`root.txt`、`allowlist.toml`；注意 allowlist 要无 BOM 且带 `presets`）。
3. 启动托盘：

   ```powershell
   powershell -WindowStyle Hidden -ExecutionPolicy Bypass -File .\tray.ps1
   ```

4. 开机自启（登录触发）建计划任务：

   ```powershell
   $action  = New-ScheduledTaskAction -Execute "powershell.exe" -Argument "-WindowStyle Hidden -ExecutionPolicy Bypass -File `"$PWD\tray.ps1`""
   $trigger = New-ScheduledTaskTrigger -AtLogOn
   Register-ScheduledTask -TaskName "GemLatchTray" -Action $action -Trigger $trigger
   ```

5. 公网入口用 Tailscale Funnel 指向本机 3006 端口：

   ```powershell
   tailscale funnel --bg 3006
   ```

## 注意

- `tray.ps1` 必须是 UTF-8 BOM 编码，否则 PowerShell 5.1 中文菜单乱码。
- 全开放权限下 MCP 地址（含密钥）不要外传。
