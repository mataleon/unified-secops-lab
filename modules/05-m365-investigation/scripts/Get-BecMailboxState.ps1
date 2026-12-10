Connect-ExchangeOnline -Device -ShowBanner:$false
"===== INBOX RULES (soc.reader) ====="
Get-InboxRule -Mailbox soc.reader | Format-List Name,Enabled,Identity,SubjectContainsWords,ForwardTo,ForwardAsAttachmentTo,RedirectTo,DeleteMessage,MoveToFolder,Description
"===== MAILBOX FORWARDING ====="
Get-Mailbox soc.reader | Format-List ForwardingSmtpAddress,ForwardingAddress,DeliverToMailboxAndForward
"===== OUTBOUND SPAM POLICY (auto-forwarding) ====="
Get-HostedOutboundSpamFilterPolicy | Format-List Name,AutoForwardingMode
"===== AUDIT CONFIG ====="
Get-AdminAuditLogConfig | Format-List UnifiedAuditLogIngestionEnabled
