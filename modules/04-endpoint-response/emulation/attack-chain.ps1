# Module 04 benign attack chain (lab VM only). Pushed via az vm run-command.
$start = Get-Date -Format o
"Start: $start"
# 1. Encoded PowerShell running discovery
$cmd = 'whoami; hostname; net user; net localgroup administrators; nltest /dclist: 2>$null; ipconfig /all | Select-String IPv4'
$enc = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($cmd))
powershell.exe -NoProfile -EncodedCommand $enc | Out-Null
"1. encoded discovery done"
# 2. Scheduled task persistence
schtasks /create /tn "VCBHN-Lab-Updater" /tr "cmd.exe /c echo lab" /sc daily /st 23:00 /f | Out-Null
"2. schtask created: $((schtasks /query /tn VCBHN-Lab-Updater 2>$null) -ne $null)"
# 3. EICAR drop (string split so this script is not itself detected)
$a='X5O!P%@AP[4\PZX54(P^)7CC)7}$EIC'; $b='AR-STANDARD-ANTIVIRUS-TEST-FILE!$H+H*'
try { [IO.File]::WriteAllText("$env:TEMP\eicar-lab.txt", $a+$b); "3. eicar written to $env:TEMP" } catch { "3. eicar write blocked: $($_.Exception.Message)" }
"End: $(Get-Date -Format o)"
