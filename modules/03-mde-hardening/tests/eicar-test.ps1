$a='X5O!P%@AP[4\PZX54(P^)7CC)7}$EIC'
$b='AR-STANDARD-ANTIVIRUS-TEST-FILE!$H+H*'
$f='C:\Users\Public\eicar-lab34.txt'
try { [IO.File]::WriteAllText($f, $a+$b); 'written' } catch { "write blocked: $($_.Exception.Message)" }
Start-Sleep 10
"File still exists: $(Test-Path $f)"
Get-MpThreatDetection | Sort-Object InitialDetectionTime | Select-Object -Last 2 InitialDetectionTime, ThreatID, ActionSuccess, Resources | Format-List
