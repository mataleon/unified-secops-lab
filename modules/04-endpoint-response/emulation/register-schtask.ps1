$a = New-ScheduledTaskAction -Execute 'cmd.exe' -Argument '/c echo lab'
$t = New-ScheduledTaskTrigger -Daily -At 23:00
try { Register-ScheduledTask -TaskName 'VCBHN-Lab-Updater' -Action $a -Trigger $t -User 'SYSTEM' -Force -ErrorAction Stop | Out-Null; "registered" } catch { "register failed: $($_.Exception.Message)" }
Get-ScheduledTask -TaskName 'VCBHN-Lab-Updater' -ErrorAction SilentlyContinue | Select-Object TaskName, State | Format-List | Out-String
