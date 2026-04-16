# WSL Auto-Monitor

A lightweight PowerShell watchdog that ensures WSL2 is always running on your Windows machine. It monitors for the `vmmemWSL` process every 10 seconds and automatically relaunches WSL if it disappears, with a Windows toast notification on every restart.

## Why

WSL2 doesn't always start reliably from Task Scheduler or startup scripts. The common approaches (scheduled tasks, `shell:startup` batch files) tend to fail silently due to:

- **Timing issues** — the task fires before the WSL service / Hyper-V infrastructure is ready at login
- **Session context** — scheduled tasks may run in a different session than the interactive user
- **Silent failures** — the launcher exits, WSL never starts, and you never hear about it

This tool takes a different approach: instead of trying to launch WSL once and hoping it works, it **continuously monitors** whether WSL is actually running and retries whenever it's not. This handles login timing issues, unexpected WSL crashes, and manual shutdowns.

## How It Works

- **`wsl-monitor.ps1`** — PowerShell script that loops every 10 seconds, checks if `vmmemWSL` is running, and launches `wsl.exe` (hidden) if not. Fires a Windows Action Center toast notification on every restart. Logs all activity to `wsl-monitor.log`.
- **`wsl-monitor.vbs`** — A tiny VBScript wrapper that launches the PowerShell script with **no visible window**.
- A **Windows Startup shortcut** points to the VBS wrapper so the monitor starts automatically at login.

```
Login → Startup shortcut → wsl-monitor.vbs → wsl-monitor.ps1 (hidden)
                                                    │
                                          every 10 seconds:
                                          vmmemWSL running? → loop
                                          vmmemWSL missing? → launch wsl.exe + notify
```

## Install

1. Copy `wsl-monitor.ps1` and `wsl-monitor.vbs` to `%APPDATA%\WSLMonitor\`

2. Create a shortcut in your Startup folder:

```powershell
$WshShell = New-Object -ComObject WScript.Shell
$startupFolder = [Environment]::GetFolderPath("Startup")
$shortcut = $WshShell.CreateShortcut("$startupFolder\WSL Monitor.lnk")
$shortcut.TargetPath = "$env:APPDATA\WSLMonitor\wsl-monitor.vbs"
$shortcut.WindowStyle = 7
$shortcut.Description = "WSL Monitor - auto-restarts WSL if vmmemWSL is not running"
$shortcut.Save()
```

3. Either restart Windows, or launch it now:

```
wscript "%APPDATA%\WSLMonitor\wsl-monitor.vbs"
```

## Uninstall

Delete the shortcut from your Startup folder and remove `%APPDATA%\WSLMonitor\`:

```powershell
Remove-Item "$([Environment]::GetFolderPath('Startup'))\WSL Monitor.lnk" -ErrorAction SilentlyContinue
Remove-Item "$env:APPDATA\WSLMonitor" -Recurse -Force
```

Kill the running monitor process:

```powershell
Get-WmiObject Win32_Process -Filter "Name='powershell.exe'" |
  Where-Object { $_.CommandLine -like '*wsl-monitor.ps1*' } |
  ForEach-Object { Stop-Process -Id $_.ProcessId -Force }
```

## Configuration

Edit `wsl-monitor.ps1` to adjust:

| Variable | Default | Description |
|---|---|---|
| `$checkInterval` | `10` | Seconds between checks for `vmmemWSL` |
| Launch wait | `15` | Seconds to wait after launching `wsl.exe` before verifying (in the `Start-Sleep` after `Start-Process`) |

## Log File

All activity is logged to `%APPDATA%\WSLMonitor\wsl-monitor.log`:

```
2026-04-16 22:07:07 - WSL Monitor started (PID: 29752)
2026-04-16 22:07:07 - vmmemWSL not found, launching WSL...
2026-04-16 22:07:22 - WSL relaunched successfully
2026-04-16 22:42:01 - vmmemWSL not found, launching WSL...
2026-04-16 22:42:17 - WSL relaunched successfully
```

## Requirements

- Windows 10/11 with WSL2 enabled
- PowerShell 5.1+ (built into Windows)
- No additional modules or dependencies
