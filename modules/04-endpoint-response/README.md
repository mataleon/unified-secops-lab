# Module 04 — Endpoint response & case management

**SC-200 objectives:** Respond to alerts and incidents in Defender for Endpoint (device timeline, live response, investigation packages, evidence & entities, attack disruption) · Investigate complex attacks · Manage incidents with case management
**Time:** 2 evenings

## Scenario
`attacker.sim` runs a benign "attack chain" on `win11-ep-01`: encoded PowerShell → discovery commands → scheduled task persistence → EICAR drop. You investigate and respond like a Tier 2 analyst.

Emulation (run in an elevated PowerShell on the lab VM only):
```powershell
$cmd = 'whoami; hostname; net user; nltest /dclist:'
powershell.exe -NoProfile -EncodedCommand ([Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($cmd)))
schtasks /create /tn "VCBHN-Lab-Updater" /tr "cmd.exe /c echo lab" /sc daily /st 23:00 /f
'X5O!P%@AP[4\PZX54(P^)7CC)7}$EICAR-STANDARD-ANTIVIRUS-TEST-FILE!$H+H*' | Out-File "$env:TEMP\eicar-lab.txt" -Encoding ascii
```

## Lab 4.1 — Investigate
1. Open the incident: **attack story**, incident graph, alerts, evidence.
2. Device page → **Timeline**: filter to the attack window, **flag** each step, note the MITRE techniques shown.
3. Fill in [investigation-report.md](investigation-report.md).

## Lab 4.2 — Respond
1. **Isolate device → Selective** (Outlook/Teams keep working). Release afterwards.
2. **Collect investigation package**; open the zip and list what you found in each folder in the report.
3. **Live response**: upload [live-response/Get-LabTriage.ps1](live-response/Get-LabTriage.ps1) to the library, then:
   ```
   connect
   processes
   scheduledtasks
   run Get-LabTriage.ps1
   getfile C:\ProgramData\VCBHN-Triage\triage.txt
   remediate scheduledtask "VCBHN-Lab-Updater"
   ```
4. File page for the EICAR file: **Stop and quarantine**, add a **block indicator**.

## Lab 4.3 — Case management
1. Open the incident as an **incident case**: assign to yourself, add tasks (Contain, Eradicate, Recover, Lessons learned) with due dates, add a comment and attach the triage file.
2. Create a **generic case** "Q4 hunt – scheduled task persistence" and link it.
3. Query `SecurityCaseEvent` to show the audit trail.

## Lab 4.4 — Attack disruption review (read-only in the lab)
Attack disruption needs real high-confidence multi-stage attacks, so it may not trigger in a small lab. Document instead:
- Settings → Microsoft Defender XDR → **Automated response** exclusions you configured (Module 03)
- How you would **release** a contained device/user
- The hunting query `DisruptionAndResponseEvents | where Timestamp > ago(30d)` and what it would show

## Results (Dec 1, 2026, lab VM `vm-win-01`, Windows Server 2022)

| Lab | What happened | Evidence |
|---|---|---|
| Emulation | [emulation/attack-chain.ps1](emulation/attack-chain.ps1) pushed with `az vm run-command` at 01:44:24 UTC. Persistence re-created with [emulation/register-schtask.ps1](emulation/register-schtask.ps1) because `schtasks /tr` quoting failed through Run Command. | `evidence/lab42-schtask-registered.png` |
| 4.1 Investigate | Full timeline and MITRE mapping built from Advanced hunting ([queries/attack-window.kql](queries/attack-window.kql)) → [investigation-report.md](investigation-report.md) | `evidence/lab41-hunting-attack-window.jpg` |
| 4.2 Live response | `connect` → `scheduledtasks` → `remediate scheduledtask VCBHN-Lab-Updater` → **Quarantined / Cleared**. All three commands are audited in Action center → History. | `evidence/lab42-live-response-*.jpg`, `evidence/lab42-action-center-history.jpg` |
| 4.2 Investigation package | Collected 02:03 UTC Dec 2, analysed Dec 7: task absent from ScheduledTasks.csv, and Security.evtx shows **4698 create → 4699 delete**; Prefetch empty (disabled on Server). Full table in the report. | [investigation-report.md](investigation-report.md) |
| 4.2 Isolation | Dec 7: **selective isolation** (Outlook/Teams/Skype allowed) → device shows *Isolated* → **released** ~2 min later, both with comments, tracked in Action center. Skipped a Run Command test while isolated to avoid hanging Cloud Shell. | `evidence/lab42-isolation-submitted.jpg`, `evidence/lab42-device-isolated.jpg`, `evidence/lab42-device-released.png` |
| 4.2 File actions | File page shows the existing **Block and remediate** indicator (Lab 3.3). **Stop and Quarantine** is refused: it only works on files seen on Windows 10/11 *client* devices, not Windows Server. | `evidence/lab42-eicar-file-page.jpg`, `evidence/lab42-stop-quarantine-client-only.jpg` |
| 4.3 Incident case | Case 6: assigned to me, status Open, 4 tasks (Contain / Remediate ×2 / Prevent) with due dates, triage comment | `evidence/lab43-case6-*.jpg` |
| 4.3 Generic case | Case 7 "Q4 hunt - scheduled task persistence" (tag `threat-hunt`) **linked to incident 6** | `evidence/lab43-generic-case7-linked.jpg` |
| 4.4 Attack disruption | Documented settings, release procedures and hunting ([attack-disruption.md](attack-disruption.md)). `DisruptionAndResponseEvents` returned 0 rows (expected in a one-VM lab). | `evidence/lab44-*.jpg` |
| 4.3 Audit trail | `SecurityCaseEvent` ([queries/case-audit-trail.kql](queries/case-audit-trail.kql)) returned 14 events, below | — |

**SecurityCaseEvent audit trail (UTC−8):**

| Time | Case | Entity | Operation | What changed | By |
|---|---|---|---|---|---|
| 5:15 PM | 6 | Case | Create | Incident case from "'EICAR_Test_File' malware was prevented", Informational | IncidentCreation (system) |
| 5:15 / 5:46 PM | 6 | Case | Update | priorityScore → 1 → 2 | CaseManagement (system) |
| 5:46 PM | 6 | Case | Update | systemTags → `Security Testing` (auto) | CaseManagement (system) |
| 6:05 PM | 6 | Case | Update | assignedTo → me; status New → Open | me |
| 6:06–6:08 PM | 6 | CaseTask | Create ×4 | contain / remediate / remediate / prevent, with due dates | me |
| 6:08 PM | 6 | CaseComment | Create | Triage comment | me |
| 6:09 PM | 7 | Case | Create | Generic case "Q4 hunt …", tag `threat-hunt` | me |
| 6:09 PM | 7 | CaseRelation | Link | linkedEntity → Incident 6 | me |

**Lessons:**
- The default **Priority score 15–100** filter in Cases hides Informational incidents (score 1–2). Reset filters before saying "no incident".
- `SecurityCaseEvent` uses `TimeGenerated`/`EventTime`, not `Timestamp`.
- The Live Response console is a terminal that reads real keystrokes: pasted text doesn't register, so type the commands.

## Done when
- [x] Investigation report complete with timeline and MITRE mapping
- [x] Isolation, investigation package, live response and file actions done (screenshots)
- [x] Incident case with tasks + generic case
- [x] Attack disruption section documented
