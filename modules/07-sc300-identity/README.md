# Module 07: SC-300 Identity and Access (Entra ID P2 / Governance)

**SC-300 objectives:** Implement and manage user identities · authentication and access management (Conditional Access, Identity Protection) · workload identities / app access · identity governance (PIM, access reviews, entitlement management)
**Licensing:** these labs use **Entra ID P2** features from the M365 E5 trial (ends **Dec 10, 2026**). Labs are ordered so that P2-only features come first.
**Tenant:** `edd024.onmicrosoft.com` (lab tenant) · Admin center: https://entra.microsoft.com

> **Safety rules for this module**
> - Every Conditional Access policy starts in **Report-only**, excludes the break-glass account, and is switched **On** only after reviewing its impact.
> - Privileged role assignments and passwords are done **by Leon**, never by automation.

## Lab 7.1: Emergency access (break-glass) accounts
1. Create `bg-admin01@edd024.onmicrosoft.com`: cloud-only, long random password stored offline, **no MFA method tied to a single person's phone** (FIDO2 key or a separately secured method).
2. Assign **Global Administrator**, as a *permanent active* assignment (break-glass must not depend on PIM activation).
3. Create group **CA-Exclude-BreakGlass** and add the account. Every CA policy excludes this group.
4. Sentinel analytics rule: alert on **any** sign-in by the break-glass account (`SigninLogs | where UserPrincipalName startswith "bg-admin"`).
5. Use it for the Module 03 Lab 3.6 **attack disruption identity exclusion**.

**Result (Dec 8, 2026): complete**

| Step | What was done | Evidence |
|---|---|---|
| Account | `bg-admin01` (Break Glass 01), cloud-only. Leon set the password himself and stores it offline. | — |
| Role | Global Administrator, **active + permanent** (assigned by Leon) | `evidence/lab71-bg-admin01-global-admin-active.jpg` |
| Exclusion group | Security group **CA-Exclude-BreakGlass** created; `bg-admin01` is the only member | `evidence/lab71-bg-admin01-group-membership.jpg` |
| Detection | Two Sentinel scheduled rules (High, every 10 min, one incident per result), deployed as code via `az rest`: **Break-glass account sign-in** (`SigninLogs` + `AADNonInteractiveUserSignInLogs`, success *or* failure, T1078) and **CA-Exclude-BreakGlass membership changed** (`AuditLogs` add/remove member, T1098). Adding an account to this group silently exempts it from every CA policy, so it gets its own alert. | [`sentinel/`](sentinel/), `evidence/lab71-sentinel-rules-deployed.jpg` |
| Attack disruption | `Break Glass 01` added under XDR Settings → Automated response → **Identities** so automatic attack disruption can never disable the emergency account | `evidence/lab71-attack-disruption-user-exclusion.jpg` |

**Detections fired (checked Dec 9):** `evidence/lab71-detections-fired.jpg`
- Incident 9: **SC300-7.1 CA-Exclude-BreakGlass membership changed** (High), from adding bg-admin01 to the group at 5:42 PM. The new rule caught the very change that set it up.
- Incidents 8 and 10: the Module 02 NRT rule **Privileged Entra role assigned** fired for the bg-admin01 Global Admin assignment (5:37 PM) and for soc.engineer's PIM eligible assignment (6:19 PM, Lab 7.3). Automation rule AR02 assigned both to soc.responder automatically. Detections built in earlier modules covered this module's admin work without changes.

Notes:
- Entra sign-in and audit logs were already streaming to `law-secops-lab` through diagnostic setting `sentinel-entra-id`, so no connector work was needed.
- The XDR user-exclusion picker did not find the account by UPN minutes after creation, but did find it by display name.

## Lab 7.2: Conditional Access
| Policy | Target | Conditions | Grant | Mode |
|---|---|---|---|---|
| CA001-Admins-RequireMFA | Directory roles (Global/Security/Privileged Role admins) | All apps | Require MFA (authentication strength *Multifactor*; phishing-resistant only once a FIDO2/passkey is registered, to avoid lock-out) | Report-only → On |
| CA002-Block-LegacyAuth | All users | Client apps: Exchange ActiveSync + other clients | Block | Report-only → On |
| CA003-SignInRisk-High | All users | Sign-in risk High | Require MFA | Report-only (P2) |
| CA004-UserRisk-High | All users | User risk High | Require password change (+ MFA) | Report-only (P2) |
Validate with **What If** and the **sign-in log → Conditional Access / Report-only** tabs.


**Result (Dec 8, 2026)**

| Policy | Built from | Target | Grant | State |
|---|---|---|---|---|
| CA001 - Admins - Require MFA | Template "Require MFA for selected admins" (16 admin roles, same set as security defaults) | 16 directory roles | Require MFA | **On** |
| CA002 - All users - Block legacy authentication | Template "Block legacy authentication" | All users | Block (Exchange ActiveSync + other clients) | **On** |
| CA003 - All users - Risky sign-in - Require MFA | Template "Require MFA for risky sign-ins" | All users | MFA, sign-in frequency every time; sign-in risk **medium + high** | Report-only |
| CA004 - All users - High user risk - Risk remediation | Template "Require risk remediation for high-risk users" | All users | Risk remediation (secure password change / session revocation) | Report-only |

Every policy excludes **CA-Exclude-BreakGlass** only. The templates exclude the signed-in admin ("Current user") by default; that exclusion was removed from all four, so the admin account is covered like everyone else and the break-glass account is the only way around CA.

Evidence: `evidence/lab72-ca-policy-names.jpg`, `evidence/lab72-ca-policy-states.jpg`

**How it went (and what changed from the plan)**
- **Security defaults had to go first.** Entra will not enable a CA policy while security defaults are on, and turning them off removes tenant-wide MFA. To keep the unprotected window to minutes, the two baseline policies (admin MFA, legacy auth block) were created directly **On**, right after security defaults were disabled. The risk-based policies stay Report-only, as planned.
- **Deploy-as-code was blocked by consent, on purpose.** `az rest` against Graph failed (the Azure CLI token has no `Policy.ReadWrite.ConditionalAccess`), and `Connect-MgGraph` needed tenant-wide admin consent for Microsoft Graph Command Line Tools. Rather than grant a broad delegated permission to a first-party tool for one lab, the policies were built in the portal from Microsoft's templates. The JSON in [`conditional-access/`](conditional-access/) is the as-designed version (it uses MFA *authentication strength* for admins and **high**-only risk), kept for a future pipeline with a dedicated app registration.
- **Template drift to note:** CA003 triggers on medium *and* high sign-in risk (the plan said high only); CA001 uses the "Require MFA" grant rather than an authentication strength.

**Correction found Dec 9 (during Lab 7.4): the admin was still excluded**

A Lab 7.4 KQL check of `SigninLogs.ConditionalAccessPolicies` showed **CA001 = `notApplied`** on the lab admin's own Global Admin sign-ins, all single-factor. Cause: when you save a CA policy that would apply to the signed-in admin, Entra shows a **"Don't lock yourself out!"** guard whose *default* option is **"Exclude current user"**. Saving with the default quietly put the admin back on the exclusion list in **all four** policies, so the Dec 8 "removed" claim was wrong.

Fix (Dec 9, ~7:00 PM): removed the account again and chose **"I understand that my account will be impacted. Proceed anyway."** on CA001–CA003; CA004 was already correct. Each policy was reopened to verify **Excluded: 1 group (CA-Exclude-BreakGlass)**.

Lessons:
- Check exclusions after saving: the save itself can change them.
- Verify CA with sign-in data, not the policy screen. Query 2 in [`queries/identity-protection.kql`](queries/identity-protection.kql) flags privileged users whose sign-ins come back `notApplied` for the admin MFA policy. It is a good candidate for a scheduled Sentinel rule.

## Lab 7.3: Privileged Identity Management (PIM)
1. Convert `soc.engineer`'s permanent **Security Administrator** (left over from Module 02) into an **eligible** assignment, max 4 h activation, justification + MFA required.
2. Require **approval** for Global Administrator activation (approver = Leon).
3. Activate as soc.engineer, approve, and check the PIM audit log and the `AuditLogs` table in Sentinel.
4. PIM for **groups**: eligible membership of `SOC-Tier2`.


**Progress (Dec 8–9, 2026): core flow complete**

JIT timeline, Dec 9 (PIM resource audit):
- 6:39:00 PM: soc.engineer requests activation of Security Administrator, justification "lab testing" (`Add member to role requested (PIM activation)`, success)
- 6:39:36 PM: the time-bound assignment is held: `Add member to role in PIM requested (timebound)`, **Result = failure, ResultReason = PendingRoleAssignmentRequest**. In `AuditLogs` a pending approval appears as a *failure* row. That matters when writing detections: filtering on `Result == "success"` alone hides every request still waiting for approval.
- 6:43:00 PM: the lab admin approves
- 6:43:08 PM: the role activates for soc.engineer (4-hour maximum; 1 hour requested)

`AuditLogs` ingestion lagged the PIM portal by several minutes; the approval and activation rows showed in the portal audit first.


| Step | Status | Evidence |
|---|---|---|
| PIM role settings for **Security Administrator**: activation max 4 h, Azure MFA + justification, **approval required** (approver: lab admin); no permanent eligible (1 year) or permanent active (6 months) assignments; MFA + justification on active assignment | Done | — |
| soc.engineer: permanent **active** Security Administrator replaced with **eligible** (12/8/2026 to 12/8/2027), done by Leon | Done | `evidence/lab73-soc-engineer-eligible.jpg` |
| Activation request as soc.engineer, approval by admin, PIM audit trail | Done (Dec 9) | `evidence/lab73-pim-resource-audit.jpg`, `evidence/lab73-kql-pending-request.jpg`, [`queries/pim-activation-trail.kql`](queries/pim-activation-trail.kql) |
| Approval on Global Administrator activation, PIM for Groups (SOC-Tier2) | To do | — |

## Lab 7.4: Identity Protection
1. Compare the legacy ID Protection user/sign-in risk policies with risk-based CA (CA003/CA004); Microsoft recommends CA. Check the current retirement status on Microsoft Learn before the exam.
2. Generate a risk detection (for example a sign-in from an anonymizing browser, or an admin-confirmed compromise on a test user) and walk the **Risky users → Confirm compromised / Dismiss** flow.
3. Hunt: `AADUserRiskEvents`, `AADRiskyUsers` in Sentinel.

**Result (Dec 9, 2026): anonymous-IP risk detected; CA003 would have enforced MFA**
- Risk logs confirmed flowing to Sentinel (`RiskyUsers`, `UserRiskEvents` enabled in diagnostic setting `sentinel-entra-id`).
- Attempt 1 (phone browser "VPN"): sign-ins came from the home ISP and T-Mobile IPs. Not anonymous, no detection. CA003/CA004 evaluated as `reportOnlyNotApplied`.
- Attempt 2 (Tor Browser): soc.reader signed in to My Apps over Tor. **Identity Protection flagged the 7:07:41 PM sign-in from 2620:7:6003::143 (a Tor exit, geolocated to Almont, Colorado) as _Anonymous IP address_, state At risk** (`evidence/lab74-risk-anonymous-ip.jpg`, `evidence/lab74-risky-signin-basic-info.jpg`). A later circuit exited in Hungary (45.9.168.93). Each Tor circuit changes the exit, so the "location" in the logs means nothing for attribution.
- **Conditional Access outcome for that sign-in** (`evidence/lab74-ca003-report-only-user-action-required.jpg`): CA001/CA002 *Not Applied* (non-admin, modern auth); **CA003 → "Report-only: User action required"**. Had CA003 been On, the Tor sign-in would have been challenged for MFA. CA004 → *Report-only: Not applied* (sign-in risk ≠ user risk).
- The risky sign-in took about 30 minutes to appear in the Identity Protection report and the sign-in log view. Detection is real time, but reporting lags.
- Queries: [`queries/identity-protection.kql`](queries/identity-protection.kql)

## Lab 7.5: Access reviews and entitlement management
1. Access review: members of `SOC-Tier2`, reviewer = group owner, auto-apply "remove access if denied".
2. Access package `SOC-Analyst-Starter`: Sentinel Reader role group + a SharePoint site, approval required, 30-day expiry.

**Result (Dec 9, 2026): access review + access package created**

| Item | Configuration | Evidence |
|---|---|---|
| Access review **AR-Quarterly-CA-Exclude-BreakGlass** | Group CA-Exclude-BreakGlass, all members, reviewer: lab admin, quarterly, 3-day window. **Auto-apply off, "If reviewers don't respond: No change"** | `evidence/lab75-access-review-created.jpg` |
| Group **SOC-Tier1-Analysts** | Security group; membership granted only through the access package | — |
| Access package **SOC-Analyst-Starter** (General catalog) | Resource: SOC-Tier1-Analysts (Member). Who: all member users (no guests), self-request with justification. Approval: 1 stage, lab admin, approver justification, 14-day decision. Lifecycle: **expires after 30 days**, no custom timeline, extensions need approval | `evidence/lab75-access-package-created.jpg` |

**End-to-end test (Dec 9):** soc.reader requested SOC-Analyst-Starter in My Access (through Tor) with a justification. The request showed *Pending approval*, 1 reviewer. The lab admin approved it in **My Access → Approvals**, not in PIM's Approve requests, which only lists role activations. Status **Delivered** at 7:39:52 PM, so soc.reader is now in SOC-Tier1-Analysts. The assignment **ends 1/8/2027, 7:39:52 PM** (30 days). Evidence: `evidence/lab75-access-package-delivered.jpg`

Design notes:
- **Why the break-glass group gets reviewed, but not automatically.** The "No sign-in within 30 days" decision helper will always recommend **Deny** for an emergency account, because it is *supposed* to be idle. With auto-apply on, a quarterly review would quietly remove the account from the CA exclusion group, and nobody would notice until an emergency. So the review runs, but a human applies the results.
- Access packages replace standing group membership with requested, approved, expiring access: the same JIT idea as PIM (Lab 7.3), applied to non-role access.

## Lab 7.6: App access
1. Restrict user consent to verified publishers + low-risk permissions; enable the **admin consent workflow**.
2. Ties to the Module 02 app-consent detection rule.

**Result (Dec 9, 2026)**

| Setting | Before | After | Evidence |
|---|---|---|---|
| User consent for applications | Let Microsoft manage | **Verified publishers only, low-impact permissions only** | `evidence/lab76-user-consent-verified-publishers.jpg` |
| Low-impact classification | none | Microsoft Graph **openid, profile, email** (delegated) | `evidence/lab76-low-impact-classification.jpg` |
| Admin consent workflow | Off | **On.** Reviewer: lab admin, email notifications and expiry reminders, requests expire after 30 days | `evidence/lab76-admin-consent-workflow.jpg` |

Notes:
- `offline_access` was deliberately **not** classified low impact. Refresh tokens let an app keep access long after the user's session ends, which is how illicit-consent (OAuth phishing) attacks persist.
- `User.Read` was rejected by the quick-add ("partially succeeded… only add permissions that don't require admin consent"). The other three applied. Left as is and recorded.
- Result: a user can no longer grant an unverified app access to mail or files. They get a **Request approval** prompt, and the request goes to the admin consent queue (Enterprise apps → Admin consent requests). This closes the consent-phishing path used in Module 02's app-consent detection.

## Done when
- [x] Break-glass account created, excluded from CA, sign-in alert rule deployed
- [x] 4 CA policies created, 2 switched On (coverage proven from `SigninLogs` CA results rather than the What If tool)
- [x] PIM eligible + approval flows proven, audit evidence
- [x] Risky sign-in walked (Tor → Anonymous IP → CA003 report-only "user action required"); `AADUserRiskEvents` query written, run pending ingestion
- [x] Access review + access package created
- [x] Consent settings + admin consent workflow configured
