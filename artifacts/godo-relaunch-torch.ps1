$ErrorActionPreference = 'Continue'
# M13l-G (t_897290ff) live launch: GoDot from the wt-torch WORKTREE on MIKE's
# interactive desktop (session 1). Same recipe as artifacts/godo-relaunch.ps1
# (godot-engine skill) but pointed at C:\Users\Mike6\source\wt-torch.
$wt = 'C:\Users\Mike6\source\wt-torch'
Register-ScheduledTask -TaskName GoDotPlayTorchOnce `
  -Action (New-ScheduledTaskAction -Execute 'wscript.exe' -Argument "$wt\artifacts\godo-play-torch.vbs") `
  -Principal (New-ScheduledTaskPrincipal -UserId 'Mike6' -LogonType Interactive) `
  -Settings (New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries) -Force | Out-Null

Get-Process | Where-Object { $_.ProcessName -like '*Godot*' } | ForEach-Object { "PREEXISTING $($_.ProcessName) pid=$($_.Id)" }
Get-Process | Where-Object { $_.ProcessName -like '*Godot*' } | Stop-Process -Force
Start-Sleep -Seconds 2
New-Item -ItemType Directory -Force -Path "$wt\scripts\logs" | Out-Null
Start-ScheduledTask -TaskName GoDotPlayTorchOnce
Start-Sleep -Seconds 40

Get-Process | Where-Object { $_.ProcessName -like '*Godot*' } | ForEach-Object {
  $s = (Get-CimInstance Win32_Process -Filter "ProcessId=$($_.Id)").SessionId
  "{0} pid={1} session={2}" -f $_.ProcessName, $_.Id, $s
}
Unregister-ScheduledTask -TaskName GoDotPlayTorchOnce -Confirm:$false
"TASK_CLEANED"
