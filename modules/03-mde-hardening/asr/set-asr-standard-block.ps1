<#
.SYNOPSIS  Moves the three "standard protection" ASR rules from Audit to Block on the lab VM.
.NOTES     Microsoft recommends these three for Block in almost every environment because they
           rarely cause false positives. The other six stay in Audit until their events are reviewed.
#>
$standard = @(
  '9e6c4e1f-7d60-472f-ba1a-a39ef669e4b2', # Block credential stealing from LSASS
  '56a863a9-875e-4185-98a7-b882c64b5ce5', # Block abuse of exploited vulnerable signed drivers
  'e6db77e5-3df2-4cf1-b95a-636979351e5b'  # Block persistence through WMI event subscription
)
foreach ($id in $standard) {
  Add-MpPreference -AttackSurfaceReductionRules_Ids $id -AttackSurfaceReductionRules_Actions Enabled
}

# Action codes: 0 = Off, 1 = Block, 2 = Audit, 6 = Warn
$p = Get-MpPreference
for ($i = 0; $i -lt $p.AttackSurfaceReductionRules_Ids.Count; $i++) {
  "{0}  action={1}" -f $p.AttackSurfaceReductionRules_Ids[$i], $p.AttackSurfaceReductionRules_Actions[$i]
}
