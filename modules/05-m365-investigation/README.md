# Module 05 — Microsoft 365 investigation: business email compromise (BEC)

**SC-200 objectives:** Investigate and remediate threats with Defender for Office 365 · compromised identities (Entra ID) · Purview Audit · Content search (eDiscovery) · Microsoft Graph activity logs · Defender for Cloud Apps
**Time:** 2–3 evenings

## Scenario
`victim.user` receives a phishing email, "signs in" from an unfamiliar IP (use a VPN or a cloud VM browser), creates an inbox rule forwarding mail containing "invoice" to an external address, and reads several messages. You scope and remediate.

## Prep
- Turn on **Audit** (Purview) if it isn't on; it's on by default for new tenants.
- Entra diagnostic settings → send `SignInLogs`, `AuditLogs`, `NonInteractiveUserSignInLogs`, `MicrosoftGraphActivityLogs` to the Sentinel workspace.
- Office 365 connector in Sentinel (Exchange) → `OfficeActivity`.

## Lab 5.1 — Email
1. Send a lab "phish" from an external mailbox to `victim.user`.
2. **Threat Explorer**: find it by sender/subject → check delivery location, URLs, authentication results → **Soft delete** from all mailboxes. Submit it to Microsoft as phish.
3. Hunt: [queries/bec-hunting.kql](queries/bec-hunting.kql) (EmailEvents, UrlClickEvents).

## Lab 5.2 — Identity
1. Find the risky sign-in (Entra ID Protection → Risky sign-ins) and correlate in `SigninLogs`.
2. Remediate in order: **disable account → revoke sessions → reset password → review MFA methods**.

## Lab 5.3 — Mailbox activity
1. **Purview Audit** search: `New-InboxRule`, `Set-InboxRule`, `MailItemsAccessed` for `victim.user` (MailItemsAccessed requires Audit Premium / E5).
2. Or run [scripts/Search-BecAudit.ps1](scripts/Search-BecAudit.ps1).
3. Remove the inbox rule; check mailbox forwarding (`Get-Mailbox | fl ForwardingSmtpAddress`).

## Lab 5.4 — Content search
Purview → eDiscovery → **Content search** with `subject:"invoice" AND received>=2026-11-01`. Export the report. Note: this uses **Keyword Query Language**, not Kusto.

## Lab 5.5 — Graph activity logs
Run the Graph section of [queries/bec-hunting.kql](queries/bec-hunting.kql) to see which Graph API calls the user's sessions made, joined to sign-ins by token ID.

## Lab 5.6 — Write-up
Complete [bec-report.md](bec-report.md): timeline, scope (how many mailboxes/messages), actions, and the preventive controls you'd add (Conditional Access, phishing-resistant MFA, outbound forwarding policy).

## Results (Dec 9, 2026)

**Victim:** `soc.reader`, standing in for `victim.user`. It was given an M365 E5 license so it had a mailbox, and it already had a real **Anonymous IP** risky sign-in from Module 07 Lab 7.4. **Attacker infrastructure:** an external Gmail sender, plus Tor Browser for the mailbox session.

### Timeline (PT)
| Time | Event | Source |
|---|---|---|
| 7:07 PM | soc.reader signs in over Tor; Identity Protection flags **Anonymous IP address** (At risk) | Entra ID Protection (Lab 7.4) |
| 7:53:21 PM | Lure **"Invoice 4471 overdue - action required"** from an external Gmail address. SPF/DKIM/DMARC/CompAuth all **pass**, 1 URL, **Delivered → Inbox** | `EmailEvents` |
| ~8:05 PM | Over Tor, the "attacker" opens mail in OWA and creates inbox rule **"."**: *subject contains "invoice" → forward to external Gmail, stop processing more rules* | `Get-InboxRule` |
| 8:15 PM | Analyst finds **unified audit logging OFF** in Purview and turns it on (org customization completes) | Purview Audit |
| 8:16 PM | Lure **soft-deleted** from the mailbox (Explorer, action *BEC-Lab5.1-SoftDelete-Invoice4471*, Approval ID 78e505) | Action center |
| 8:20 PM | Identity contained: **account disabled**, `revokeSignInSessions` = True | `az ad user update` / Graph |
| 8:22 PM | Persistence removed: rule "." deleted. Remaining inbox rules: **0**. No mailbox-level forwarding (`ForwardingSmtpAddress` empty) | [`scripts/Remove-BecPersistence.ps1`](scripts/Remove-BecPersistence.ps1) |

### Findings
1. **No audit trail before 8:15 PM.** Purview showed recording off, and `Get-AdminAuditLogConfig` still returned `UnifiedAuditLogIngestionEnabled : False` at 8:22 PM (`Set-AdminAuditLogConfig` threw while org customization was still provisioning). **The inbox-rule creation predates logging, so Purview Audit has no `New-InboxRule` record of it.** The rule was only found by querying the mailbox directly. This is the single biggest gap in the tenant, and the first thing to check in any real BEC engagement.
2. **Defender for Cloud Apps depends on the same audit pipeline.** The M365 app connector was connected at ~8:05 PM, but `CloudAppEvents` stayed empty, because its Exchange activity comes from the unified audit log.
3. **Exfiltration was probably blocked by default.** The outbound spam policy is `AutoForwardingMode : Automatic` (Microsoft's default, which blocks external auto-forwarding). The rule existed, but forwarding to Gmail should have been stopped. Confirm with the "attacker" mailbox and the outbound message trace.
4. **Authentication passing is not trust.** The lure passed SPF, DKIM and DMARC because it came from a real consumer mailbox, which is typical of BEC. Detection has to come from content, the sender's first-contact status and user reports, not from authentication results.
5. **The pre-attack controls would have helped:** CA003 (risky sign-in → MFA) was Report-only and showed *"User action required"* for the Tor sign-in. Switched On, it would have stopped the session that created the rule.

### Evidence
`evidence/lab51-emailevents-phish.jpg`, `evidence/lab51-explorer-soft-delete-submitted.jpg`, `evidence/lab52-account-disabled-sessions-revoked.jpg`, `evidence/lab53-inbox-rule-getinboxrule.jpg`, `evidence/lab53-inbox-rule-removed.jpg`. Scripts: [`Get-BecMailboxState.ps1`](scripts/Get-BecMailboxState.ps1), [`Remove-BecPersistence.ps1`](scripts/Remove-BecPersistence.ps1)

### Still open
- Lab 5.2: password reset for soc.reader (done by Leon) and MFA method review, then re-enable.
- Lab 5.3: Purview Audit search once ingestion shows `True` (`MailItemsAccessed` from 8:15 PM on).
- Lab 5.4 Content search; Lab 5.5 Graph activity log correlation (enabled 8:00 PM).
- "Submit to Microsoft" was deliberately skipped: the sender is the lab owner's real personal address, and submitting it would add it to block lists.

## Done when
- [x] Phish removed with Explorer
- [x] Inbox rule found (mailbox query) and removed; audit evidence **not available**, logging was off (finding 1)
- [x] Identity contained (disabled + sessions revoked)
- [ ] Password reset + MFA review
- [ ] Content search report
- [ ] Graph log correlation
- [ ] bec-report.md written
