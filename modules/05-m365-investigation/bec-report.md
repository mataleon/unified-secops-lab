# BEC Incident Report: "Invoice 4471" (lab exercise)

**Type:** Business email compromise, inbox-rule persistence
**Victim account:** `soc.reader` (lab user, M365 E5)
**Dates:** Dec 9–10, 2026 · **Status:** Contained and remediated
**Analyst:** Leon Kiyonga

## Summary
A user signed in through Tor and was flagged by Entra ID Protection as an anonymous-IP risk. Forty-five minutes later an invoice-themed phishing email from an external consumer mailbox was delivered to the inbox, passing SPF, DKIM and DMARC. From the Tor session the attacker created a hidden inbox rule (named ".") that forwarded any mail with "invoice" in the subject to an external address. The analyst removed the lure, disabled the account and revoked sessions, deleted the rule, reset the password and scoped the campaign with a tenant-wide content search. External forwarding was most likely blocked by the default outbound spam policy.

## Timeline (PT)
| When | What |
|---|---|
| Dec 9, 7:07 PM | Tor sign-in; Identity Protection: Anonymous IP address. CA003 (Report-only) would have required MFA |
| 7:53 PM | Lure delivered to Inbox; SPF/DKIM/DMARC pass; 1 URL |
| ~8:05 PM | Inbox rule "." created: subject contains "invoice" → forward externally, stop processing |
| 8:15 PM | Unified audit log found OFF; enabled |
| 8:16 PM | Lure soft-deleted via Explorer (approved action) |
| 8:20 PM | Account disabled; sign-in sessions revoked |
| 8:22 PM | Rule removed; 0 rules remain; no mailbox forwarding set |
| Dec 10, ~6:45 PM | Audit ingestion confirmed True |
| 6:50 PM | Password reset; account re-enabled |
| 6:56 PM | Content search: 4 items in 2 of 12 mailboxes |

## Indicators
- Subject: `Invoice 4471 overdue - action required`
- Sender: external consumer (Gmail) address *(redacted, belongs to the lab owner)*
- Inbox rule name: `.`, condition subject contains `invoice`, action forward to the same external address
- Sign-in: Tor exit nodes (IPv6 2620:7:6003::/48 range; a later circuit via Hungary)

## Detection: what worked and what didn't
| Signal | Result |
|---|---|
| Entra ID Protection | ✅ Flagged the Tor sign-in in real time |
| Defender for Office 365 | ⚠️ Delivered the lure; authentication passed |
| `EmailEvents` hunting | ✅ Found the lure, delivery location and URL count |
| Purview Audit / `CloudAppEvents` | ❌ Nothing: unified audit log was off |
| Mailbox query (`Get-InboxRule`) | ✅ Only source that showed the rule |
| Graph activity logs | ❌ Enabled but empty |

## Root causes
1. Unified audit logging was not enabled in the tenant.
2. The risk-based Conditional Access policies (CA003, CA004) were in Report-only.
3. Users can create inbox rules that forward externally; only the outbound policy default stood in the way.

## Recommendations
1. Keep unified audit logging on and alert if it is turned off (a Sentinel rule on `Set-AdminAuditLogConfig`).
2. Move CA003 to On after a report-only review; then CA004.
3. Set the outbound spam policy to `AutoForwardingMode Off` explicitly instead of relying on the default.
4. Add a Sentinel analytic for `New-InboxRule`/`Set-InboxRule` with forward or redirect to an external domain, or with a name of only punctuation.
5. Use a purge (`New-ComplianceSearchAction -Purge`) when every copy must be removed; soft delete leaves the lure in Recoverable Items.
6. Investigate why `MicrosoftGraphActivityLogs` is not arriving.

## Evidence
See [`evidence/`](evidence/) and the [module README](README.md). All screenshots are redacted (no addresses, tenant IDs or public IPs).
