# Creates the Lab 7.2 Conditional Access policies in Report-only mode (Microsoft Graph PowerShell).
# The az CLI token lacks Policy.ReadWrite.ConditionalAccess, so this uses delegated Graph scopes instead.
Connect-MgGraph -Scopes "Policy.ReadWrite.ConditionalAccess","Policy.Read.All","Group.Read.All" -UseDeviceCode -NoWelcome
$g = Invoke-MgGraphRequest GET "v1.0/groups?`$filter=displayName eq 'CA-Exclude-BreakGlass'"
$gid = $g.value[0].id
if (-not $gid) { throw "CA-Exclude-BreakGlass not found" }
foreach ($f in Get-ChildItem CA00*.json | Sort-Object Name) {
  $body = (Get-Content $f -Raw).Replace('__BG_GROUP__', $gid)
  $r = Invoke-MgGraphRequest POST "v1.0/identity/conditionalAccess/policies" -Body $body -ContentType 'application/json'
  "{0,-70} {1}" -f $r.displayName, $r.state
}
