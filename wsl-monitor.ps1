# WSL Monitor - watches for vmmemWSL and relaunches WSL if it disappears
# Logs to wsl-monitor.log in the same directory

$checkInterval = 10
$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Definition
if (-not $scriptDir) { $scriptDir = "$env:APPDATA\WSLMonitor" }
$logFile = Join-Path $scriptDir "wsl-monitor.log"

function Write-Log {
    param([string]$Message)
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    "$timestamp - $Message" | Out-File -Append -FilePath $logFile -Encoding UTF8
}

function Show-Notification {
    param([string]$Title, [string]$Message)

    try {
        [Windows.UI.Notifications.ToastNotificationManager, Windows.UI.Notifications, ContentType = WindowsRuntime] | Out-Null
        [Windows.Data.Xml.Dom.XmlDocument, Windows.Data.Xml.Dom, ContentType = WindowsRuntime] | Out-Null

        $template = @"
<toast>
  <visual>
    <binding template="ToastGeneric">
      <text>$Title</text>
      <text>$Message</text>
    </binding>
  </visual>
</toast>
"@
        $xml = New-Object Windows.Data.Xml.Dom.XmlDocument
        $xml.LoadXml($template)
        $toast = [Windows.UI.Notifications.ToastNotification]::new($xml)
        $appId = '{1AC14E77-02E7-4E5D-B744-2EB1AE5198B7}\WindowsPowerShell\v1.0\powershell.exe'
        [Windows.UI.Notifications.ToastNotificationManager]::CreateToastNotifier($appId).Show($toast)
    }
    catch {
        # Fallback to balloon tip
        Add-Type -AssemblyName System.Windows.Forms
        $notify = New-Object System.Windows.Forms.NotifyIcon
        $notify.Icon = [System.Drawing.SystemIcons]::Information
        $notify.BalloonTipTitle = $Title
        $notify.BalloonTipText = $Message
        $notify.Visible = $true
        $notify.ShowBalloonTip(5000)
        Start-Sleep -Seconds 5
        $notify.Dispose()
    }
}

try {
    Write-Log "WSL Monitor started (PID: $PID)"

    while ($true) {
        $process = Get-Process -Name "vmmemWSL" -ErrorAction SilentlyContinue

        if (-not $process) {
            Write-Log "vmmemWSL not found, launching WSL..."
            Start-Process "wsl.exe" -WindowStyle Hidden
            Start-Sleep -Seconds 15

            $check = Get-Process -Name "vmmemWSL" -ErrorAction SilentlyContinue
            if ($check) {
                Write-Log "WSL relaunched successfully"
                Show-Notification -Title "WSL Monitor" -Message "WSL was not running and has been relaunched."
            }
            else {
                Write-Log "WSL launch attempted but vmmemWSL still not found"
            }
        }

        Start-Sleep -Seconds $checkInterval
    }
}
catch {
    Write-Log "FATAL ERROR: $_"
}
