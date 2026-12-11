# GemLatch 托盘包装程序（重写版，功能与实际部署一致）
# 右键菜单：启动 / 停止 / 重启 / 复制地址 / 换文件夹 / 日志 / 开机自启 / 退出
# 与 gemlatch.exe 放在同一目录；配置在 %LOCALAPPDATA%\GemLatch\
# 本文件须为 UTF-8 BOM 编码，否则 PowerShell 5.1 中文菜单乱码。

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$exe       = Join-Path $scriptDir "gemlatch.exe"
$cfgDir    = Join-Path $env:LOCALAPPDATA "GemLatch"
$rootFile  = Join-Path $cfgDir "root.txt"
$keyFile   = Join-Path $cfgDir "secret.key"
$logFile   = Join-Path $cfgDir "gemlatch.log"
$taskName  = "GemLatchTray"
New-Item -ItemType Directory -Force -Path $cfgDir | Out-Null

# 单实例
$mutex = New-Object System.Threading.Mutex($false, "GemLatchTrayMutex")
if (-not $mutex.WaitOne(0)) { exit }

function Get-GemLatch { Get-Process gemlatch -ErrorAction SilentlyContinue }
function Start-GemLatch {
    if (Get-GemLatch) { return }
    Start-Process -FilePath $exe -ArgumentList "--enable-shell-exec", "--unrestricted-fs" `
        -WorkingDirectory $scriptDir -WindowStyle Hidden `
        -RedirectStandardOutput $logFile -RedirectStandardError "$logFile.err"
}
function Stop-GemLatch { Get-GemLatch | Stop-Process -Force -ErrorAction SilentlyContinue }
function Get-McpUrl {
    $domain = $null
    try {
        $st = tailscale status --json | ConvertFrom-Json
        $domain = $st.Self.DNSName.TrimEnd('.')
    } catch {}
    if (-not $domain) { return $null }
    if (-not (Test-Path $keyFile)) { return $null }
    $key = (Get-Content $keyFile -Raw).Trim()
    return "https://$domain/mcp/$key"
}
function Test-Autostart {
    $t = Get-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue
    return ($t -and $t.State -ne 'Disabled')
}

$notify = New-Object System.Windows.Forms.NotifyIcon
$notify.Icon = [System.Drawing.SystemIcons]::Application
$notify.Text = "GemLatch"
$notify.Visible = $true

$menu = New-Object System.Windows.Forms.ContextMenuStrip
$itemStart   = $menu.Items.Add("启动")
$itemStop    = $menu.Items.Add("停止")
$itemRestart = $menu.Items.Add("重启")
$itemCopy    = $menu.Items.Add("复制地址")
$itemFolder  = $menu.Items.Add("换文件夹")
$itemLog     = $menu.Items.Add("日志")
$itemAuto    = $menu.Items.Add("开机自启")
$itemExit    = $menu.Items.Add("退出")
$notify.ContextMenuStrip = $menu

$itemStart.Add_Click({ Start-GemLatch })
$itemStop.Add_Click({ Stop-GemLatch })
$itemRestart.Add_Click({ Stop-GemLatch; Start-Sleep -Milliseconds 500; Start-GemLatch })
$itemCopy.Add_Click({
    $url = Get-McpUrl
    if ($url) { [System.Windows.Forms.Clipboard]::SetText($url) }
    else { $notify.ShowBalloonTip(3000, "GemLatch", "地址还没生成，先启动服务", 'Warning') }
})
$itemFolder.Add_Click({
    $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
    if ($dlg.ShowDialog() -eq 'OK') {
        Set-Content -Path $rootFile -Value $dlg.SelectedPath -Encoding ASCII
        Stop-GemLatch; Start-Sleep -Milliseconds 500; Start-GemLatch
    }
})
$itemLog.Add_Click({ if (Test-Path $logFile) { Start-Process notepad $logFile } })
$itemAuto.Add_Click({
    if (Test-Autostart) { Disable-ScheduledTask -TaskName $taskName | Out-Null }
    else { Enable-ScheduledTask -TaskName $taskName | Out-Null }
})
$itemExit.Add_Click({
    Stop-GemLatch
    $notify.Visible = $false
    [System.Windows.Forms.Application]::Exit()
})
$menu.Add_Opening({ $itemAuto.Checked = Test-Autostart })

Start-GemLatch
[System.Windows.Forms.Application]::Run()
