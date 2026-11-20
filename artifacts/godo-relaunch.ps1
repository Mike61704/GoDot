$ErrorActionPreference = 'Continue'
# Launch GoDot on MIKE's interactive desktop (session 1) from a session-0
# gateway. Recipe (godot-engine skill): one-shot Scheduled Task, principal
# (Mike6, Interactive), action wscript + VBS wrapper running play.bat.
# Lives in artifacts/ (NOT scratch/) — scratch 24h pruning ate the last one
# mid-session (11-20 16:25, cost a relaunch cycle).
Register-ScheduledTask -TaskName GoDotPlayOnce `
  -Action (New-ScheduledTaskAction -Execute 'wscript.exe' -Argument 'C:\Users\Mike6\source\voxelgodot\artifacts\godo-play.vbs') `
  -Principal (New-ScheduledTaskPrincipal -UserId 'Mike6' -LogonType Interactive) `
  -Settings (New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries) -Force | Out-Null

Get-Process | Where-Object { $_.ProcessName -like '*Godot*' } | Stop-Process -Force
Start-Sleep -Seconds 2
New-Item -ItemType Directory -Force -Path 'C:\Users\Mike6\source\voxelgodot\scripts\logs' | Out-Null
Start-ScheduledTask -TaskName GoDotPlayOnce
Start-Sleep -Seconds 35

Get-Process | Where-Object { $_.ProcessName -like '*Godot*' } | ForEach-Object {
  $s = (Get-CimInstance Win32_Process -Filter "ProcessId=$($_.Id)").SessionId
  "{0} pid={1} session={2}" -f $_.ProcessName, $_.Id, $s
}
Unregister-ScheduledTask -TaskName GoDotPlayOnce -Confirm:$false
"TASK_CLEANED"
