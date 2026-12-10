Connect-ExchangeOnline -Device -ShowBanner:$false
"===== 1. Turn on unified audit log ingestion ====="
Set-AdminAuditLogConfig -UnifiedAuditLogIngestionEnabled $true
Get-AdminAuditLogConfig | Format-List UnifiedAuditLogIngestionEnabled
"===== 2. Remove malicious inbox rule(s) forwarding 'invoice' mail ====="
$bad = Get-InboxRule -Mailbox soc.reader | Where-Object { $_.ForwardTo -or $_.RedirectTo -or $_.ForwardAsAttachmentTo }
$bad | Format-Table Name,Identity,SubjectContainsWords -AutoSize
$bad | ForEach-Object { Remove-InboxRule -Identity $_.Identity -Confirm:$false; "Removed rule: [$($_.Name)]" }
"===== 3. Verify ====="
"Remaining rules: " + @(Get-InboxRule -Mailbox soc.reader).Count
