# Module 03 — Defender for Endpoint hardening & Defender XDR settings

**SC-200 objectives:** Configure email/alert notifications · MDE advanced features · rules settings · custom data collection · security policies incl. ASR · AIR · attack disruption · device groups, permissions and automation levels
**Time:** 2–3 evenings · **Prereq:** `win11-ep-01` onboarded

## Lab 3.1 — Advanced features
Settings → Endpoints → General → **Advanced features**. Turn on: Automated investigation, Live response, Live response for servers, EDR in block mode, Allow or block file, **Custom network indicators**, Tamper protection, Web content filtering, Device discovery, Microsoft Defender for Cloud Apps, Download quarantined files.
Record each one and *why* in [advanced-features.md](advanced-features.md).

## Lab 3.2 — ASR rules: audit → review → block
1. Apply the rules in [asr/asr-rules.md](asr/asr-rules.md) in **Audit** mode with [asr/set-asr-audit.ps1](asr/set-asr-audit.ps1) (lab VM) or an Intune/security settings management ASR policy.
2. Generate test activity (e.g. Office macro spawning `cmd.exe` in a test doc).
3. Review with [queries/asr-and-indicators.kql](queries/asr-and-indicators.kql) and the **ASR rules report**.
4. Switch the three "standard protection" rules to **Block**.

## Lab 3.3 — Indicators
1. Import [indicators/lab-indicators.csv](indicators/lab-indicators.csv) (Settings → Endpoints → Indicators → Import). Download Microsoft's current CSV template first and match its headers.
2. Test the **IP block** from `win11-ep-01` (`Test-NetConnection <ip> -Port 443`). It only works when network protection is in **block mode** and **custom network indicators** is on. Prove both.

## Lab 3.4 — Device groups and automation levels
Create two device groups:

| Rank | Group | Rule | Automation level |
|---|---|---|---|
| 1 | VCBHN-Finance | Tag = `Finance` | Semi – require approval for any remediation |
| 2 | VCBHN-Workstations | OS = Windows 11 | Full – remediate threats automatically |
| last | Ungrouped devices | — | Full |

Tag `win11-ep-01` with `Finance`, trigger an EICAR test file, and show the action waiting in **Action center → Pending**. Remove the tag and repeat: it should remediate automatically.

## Lab 3.5 — Custom data collection
1. Settings → Endpoints → Rules → **Asset rule management** → dynamic tag `CDC-Pilot` for `win11-ep-01`.
2. Rules → **Custom Data Collection** → select the Sentinel workspace → new rule: table `DeviceCustomNetworkEvents`, outbound connections, condition `RemotePort equals 3389`, scope = tag `CDC-Pilot`.
3. Wait up to 1 hour, generate RDP attempts, then run the validation query in [queries/asr-and-indicators.kql](queries/asr-and-indicators.kql).

## Lab 3.6 — Defender XDR notifications and alert tuning
1. Settings → Microsoft Defender XDR → **Email notifications**: one rule each for Incidents (High), Actions, Threat analytics.
2. **Alert tuning**: hide alerts for a known lab admin script by command line; document the conditions.
3. **Automated response** (attack disruption): add your break-glass account as an excluded identity and document why.

## Results so far (lab VM `vm-win-01`, Windows Server 2022)

| Lab | What I did | Evidence |
|---|---|---|
| 3.1 | 7 advanced features turned on, each with a reason | [advanced-features.md](advanced-features.md), `evidence/lab31-advanced-features-saved.jpg` |
| 3.2 | 9 ASR rules set to **Audit** with `set-asr-audit.ps1` (pushed by `az vm run-command`). Network protection set to block (`EnableNetworkProtection=1`; on Server this also needs `AllowNetworkProtectionOnWinServer`). Triggered by creating 3 processes through WMI `Win32_Process.Create`. | `evidence/lab32-asr-wmi-trigger.png`, `evidence/lab32-asr-audit-events-hunting.jpg` |
| 3.2b | Moved the 3 standard-protection rules (LSASS, vulnerable signed drivers, WMI event persistence) to **Block** with [asr/set-asr-standard-block.ps1](asr/set-asr-standard-block.ps1); the other 6 stay in Audit | `evidence/lab32-asr-standard-rules-block.png` |
| 3.3 | Added IP `203.0.113.66` (Block), domain `malicious-lab-test.example` (Block), and the EICAR SHA256 (Block and remediate), each with an alert | `evidence/lab33-indicator-*.jpg`, `evidence/lab33-ip-connect-test.png` |

| 3.4 | Created **VCBHN-Finance** (rank 1, Tag equals `Finance`, Semi: approval for all folders) and **VCBHN-Servers** (rank 2, OS in Windows Server 2019/2022/2025, Full remediation). The preview matched `vm-win-01`. Tagged the VM `Finance`, so rank 1 should win. The EICAR test is next. | `evidence/lab34-device-groups.jpg` |
| 3.4 (EICAR) | Wrote EICAR to `C:\Users\Public` with Run Command ([tests/eicar-test.ps1](tests/eicar-test.ps1)), with the VM in the Finance (approval-required) group. Defender AV detected it (`Virus:DOS/EICAR_Test_File`) and removed it on its own. The alert was **Informational / Malware**. Nothing went to Action center. | `evidence/lab34-eicar-*.png/jpg`, `evidence/lab34-vm-in-finance-group.jpg` |
| 3.4 (AIR) | Manual "Initiate Automated Investigation" isn't on the device page anymore. Microsoft retired manual AIR for MDE on **Sept 1, 2026**; on-demand investigation is now an antivirus scan. Ran a Quick scan from the device page, and it went to Action center. The remediation levels now sit under XDR settings → **Devices automated response** and cover attack disruption and AIR. | `evidence/lab34-av-scan-action-center.jpg`, `evidence/lab34-automated-response-levels-xdr.jpg` |
| 3.5 | Linked custom data collection to `law-secops-lab`. Rule **CDC-Outbound-RDP-3389**: Network event, `ConnectionAttempt`, `RemotePort == 3389`. Added a `CDC-Pilot` tag to the VM, but the rule's tag picker didn't list any tags yet, so the scope is "All eligible devices" (only one Windows device in the tenant). Deployment can take hours; validation pending. | `evidence/lab35-cdc-rule-*.jpg` |
| 3.6 (email) | Three rules, all sent to the lab admin account. **SOC - High severity cases**: MDE sources, High only, one email per case. **SOC - Response actions**: automated and manual, all MDE action types, Completed and Failed. **SOC Threat analytics**: Ransomware and Zero day tags only. The threat analytics wizard accepts only letters and numbers in the name and description. | `evidence/lab36-email-*.jpg` |
| 3.3b | Added a domain indicator for `example.com` (resolves, IANA-reserved), because a domain that never resolves can't prove a block. **Before** propagation the VM got HTTP 200 (01:41 UTC). Re-test after the indicator syncs, then **delete this indicator**. Also made an RDP attempt to 10.0.0.250:3389 for the Lab 3.5 rule. | `evidence/lab33-example-com-before-block.png`, `evidence/lab33-indicator-example-com.jpg` |
| 3.6 (tuning) | Tuning rule **LAB-Resolve-RunCommand-LogClear-vm-win-01**, built from the real "Attempt to clear event log" alert. Only that alert type, scoped to `vm-win-01`, matching the exact Run Command PowerShell line and the wevtutil/powershell hashes. Action **Resolve**, not Hide. **Skipped** the "add evidence to allow list" prompt. | `evidence/lab36-*.jpg` |

> Adapted: the lab VM runs Windows Server 2022, not Windows 11, so the second group matches on server OS instead of `VCBHN-Workstations`.

**What the hunting query showed (Lab 3.2):** two `AsrPsexecWmiChildProcessAudited` events, one with `WmiPrvSE.exe → cmd.exe` and one with `cmd.exe → conhost.exe`, about one minute after the trigger. Audit mode logs the event and lets the process run. That's how you check a rule against real activity before you switch it to Block.

**Alert tuning decisions (Lab 3.6):**
- **Tuned from the alert, not a blank rule.** "Tune alert" on the alert auto-filled 5 conditions from its evidence, which is much tighter than anything I'd type by hand.
- **Resolve, not Hide.** Resolved alerts stay searchable and countable. Hidden alerts vanish from the queue, which is worse for audits.
- **Allow list skipped.** After saving, Defender offered to allow `powershell.exe` and `wevtutil.exe`. Accepting would stop Defender from blocking those binaries on the scoped devices. Tuning an alert and allowing a file are different decisions.
- **Detection still happens elsewhere.** The Sentinel NRT rule on Security EventID 1102 (Module 02) still raises an incident if anyone clears the log. The tuning rule only quiets the duplicate Defender alert for my known test.
- Defender already ships 22 built-in tuning rules ("Set-As-Behavior" for Low/Informational MDE categories). That's one reason the alert queue can look empty while AlertInfo still has rows.

**Retired feature (Lab 3.4):** the lab guide's "Pending → approve" demo depends on manual AIR, which Microsoft retired for Defender for Endpoint on Sept 1, 2026 ([Microsoft Learn](https://learn.microsoft.com/defender-endpoint/configure-automated-investigations-remediation)). AIR for Defender for Office 365 still exists. Device groups and remediation levels still matter: they now set how attack disruption and the built-in AV/AIR engine act on each group.

**Lesson from the EICAR test (Lab 3.4):** device-group automation levels control **automated investigation and response (AIR)** remediation, not antivirus real-time protection. AV quarantines EICAR whatever the group's level, and an Informational AV alert doesn't start an investigation, so Action center → Pending stays empty. To show the Semi vs Full difference you need an investigation: start one by hand from the device page ("Initiate Automated Investigation") or trigger a Medium+ EDR alert. That's the next step.

**Lab 3.3: network protection block proven (Dec 7).** On Dec 2, tests run as **SYSTEM through Azure Run Command** were not blocked, at 40 min (inside Microsoft's documented ≤2 h indicator latency). Every prerequisite checked out (`EnableNetworkProtection=1`, allowed on Server, behavior monitoring, cloud protection, `WdNisSvc` running). On Dec 7 I signed in over **JIT RDP as `labadmin`** and ran `Invoke-WebRequest https://example.com` in PowerShell:

| Test | Result |
|---|---|
| `example.com` (custom Block indicator) | **Blocked**, twice: `Could not create SSL/TLS secure channel`. Network protection resets the connection at the TLS handshake for non-browser processes. |
| Defender alert | **"Connection to a custom network indicator"** (Informational, 1:24:59 PM PT). Evidence: URL `https://example.com/`, user **labadmin**, process **powershell.exe** |

What I can and can't conclude: the block works now. I can't tell whether Dec 2 failed because of the SYSTEM context or just indicator propagation, since both changed between the tests. Side findings in the same window: **"Azure RunScript used to deploy malicious code"** (Medium) fired on my own Run Command (user `system`, `powershell -ExecutionPolicy Unrestricted -File script16.ps1`), so Defender does flag Run Command abuse. A **"Suspicious 'PShellMal' behavior was blocked"** (Low) alert for labadmin/powershell.exe at 1:22 PM is still under review. Cleanup: the `example.com` indicator was **deleted** after the test.

Evidence: `evidence/lab33-user-context-example-com-blocked.png`, `evidence/lab33-example-com-indicator-deleted.jpg`, plus the Dec 2 troubleshooting shots (`lab33-np-prereqs-and-ms-testsite.png`, `lab33-nis-service-system-context.png`).

**Lab 3.5 finding: action type mismatch.** On Dec 7 the VM made 3 outbound RDP attempts (20:52–20:53 UTC) to hosts that don't answer. Standard `DeviceNetworkEvents` recorded all 3 as **`ConnectionFailed`**, while `DeviceCustomNetworkEvents` stayed empty. The custom rule only collects **`ConnectionAttempt`**, so failed connections to dead hosts never match it. Fix: add `ConnectionFailed` (and `ConnectionSuccess`) as separate custom rules, or test against a host that answers. Lesson: check which ActionType the standard table records before scoping a custom collection rule to one. Evidence: `evidence/lab35-rdp-attempts-dec7.png`, `evidence/lab35-default-telemetry-connectionfailed.jpg`.

**Note on the domain test (Lab 3.3):** `malicious-lab-test.example` never resolves in DNS, so the connection fails before network protection ever sees it. Proving a URL/domain block needs a domain that actually resolves.

**Note on the IP test (Lab 3.3):** `Test-NetConnection` returned `TcpTestSucceeded=False`, but that alone doesn't prove anything: 203.0.113.0/24 is a documentation-only range that never answers. The proof is an `ExploitGuardNetworkProtectionBlocked` event in `DeviceEvents` that names the indicator. New indicators can take up to an hour to reach the device, so I'll re-run the test after that.

## Done when
- [x] Advanced features documented
- [x] ASR audit events found, 3 rules moved to Block
- [x] IP/URL/file indicators proven to block (URL: alert + user-context block; file: EICAR hash Block and remediate)
- [ ] Two device groups showing different remediation behavior
- [ ] Custom data collection events in `DeviceCustom*` tables
- [x] Notifications, alert tuning and attack disruption exclusion configured (exclusion: break-glass account, see [Module 07 Lab 7.1](../07-sc300-identity/README.md#lab-71-emergency-access-break-glass-accounts))
