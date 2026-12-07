# Investigation report — VCBHN-INC-001

| Field | Value |
|---|---|
| Incident ID | Incident / case **6** (EICAR alert; the discovery chain alone raised no Medium+ alert), hunt case **7** linked |
| Severity / classification | True positive, **authorized lab emulation** |
| Affected assets | `vm-win-01` (Windows Server 2022, Azure, Defender for Servers P2) |
| Detection sources | Defender Antivirus (EICAR), EDR telemetry (process / named pipe / AV report events) |
| Emulation | [emulation/attack-chain.ps1](emulation/attack-chain.ps1), pushed via `az vm run-command` at **2026-12-02 01:44:24 UTC** |
| Analyst | Leon Kiyonga |

## Timeline (from Advanced hunting, attack window 01:44–01:46 UTC)
| Time (UTC) | Event | Evidence (table / page) | MITRE |
|---|---|---|---|
| 01:44:23 | Azure Run Command extension starts `powershell -ExecutionPolicy Unrestricted -File script8.ps1` (initial execution vector) | DeviceProcessEvents (`RunCommandExtension.exe` → `cmd.exe` → `powershell.exe`) | T1651 Cloud Administration Command |
| 01:44:24 | `powershell.exe -NoProfile -EncodedCommand dwBoAG8A...` | DeviceProcessEvents | T1059.001, T1027 |
| 01:44:24 | `whoami.exe`, `HOSTNAME.EXE` | DeviceProcessEvents | T1033, T1082 |
| 01:44:24 | `net user` → `net1 user`, plus named-pipe opens to `\wkssvc` and `\lsass` | DeviceProcessEvents, DeviceEvents `NamedPipeEvent` | T1087.001 |
| 01:44:24 | `net localgroup administrators` | DeviceProcessEvents | T1069.001 |
| 01:44:24 | `nltest /dclist:` (fails, as expected on a workgroup host) | DeviceProcessEvents | T1482 |
| 01:44:24 | `ipconfig /all` | DeviceProcessEvents | T1016 |
| 01:44:25 | `schtasks /create /tn VCBHN-Lab-Updater ...` ran but **no task was registered** (argument quoting under Run Command, not a Defender block; see notes) | DeviceProcessEvents | T1053.005 (attempted) |
| ~02:02 | Persistence re-created with `Register-ScheduledTask` ([emulation/register-schtask.ps1](emulation/register-schtask.ps1)), state **Ready** | Run Command output | T1053.005 |
| 01:44:25 | EICAR written to `C:\Windows\TEMP\eicar-lab.txt` → **detected and quarantined** (`Virus:DOS/EICAR_Test_File`, `WasRemediated: true`, `Action: 2`) | DeviceEvents `AntivirusDetection`, `OtherAlertRelatedActivity` | — (test malware) |
| 01:44:25–26 | Defender AV re-scans the discovery binaries (`AntivirusReport` on net.exe, whoami.exe, schtasks.exe, powershell.exe) | DeviceEvents `AntivirusReport` | — |

Query used: [queries/attack-window.kql](queries/attack-window.kql). Screenshot: `evidence/lab41-hunting-attack-window.jpg`.

### Analyst notes
- **Parent chain is the key pivot.** Every step descends from `RunCommandExtension.exe`. In a real case, the next question is *who* called Run Command: Azure Activity log `Microsoft.Compute/virtualMachines/runCommand/action` (Module 01 ingests it into `AzureActivity`).
- **No incident yet.** As of 01:58 UTC only the EICAR AV alert exists (Informational, so built-in tuning treats it as a behavior). Benign discovery commands alone don't trip a Medium+ EDR alert on a single host. Re-check in the morning before filling in the incident ID.
- **Scheduled task: emulation bug, not a Defender block.** `schtasks.exe` ran twice with no task created. Re-running it with stderr captured showed `ERROR: Invalid argument/option`: the quoted `/tr` value doesn't survive being passed from PowerShell through Run Command. Telemetry still recorded the *attempt* in DeviceProcessEvents, which is what a detection on `schtasks /create` keys on. I re-created the task with `Register-ScheduledTask` and then removed it with Live Response.

## Investigation package findings
Collected 2026-12-02 **02:03:31 UTC** (two minutes after the Live Response cleanup), downloaded Dec 7 as `MDE_Investigation_Package.zip` (6.1 MB). The `Forensics Collection Summary.csv` inside lists every command Defender ran on the device to build it (`schtasks /query /v`, `netstat -abno`, `wevtutil epl Security`, `reg query ...Run`, and so on), which makes the package itself auditable.

| Folder | What I checked | Finding |
|---|---|---|
| Scheduled Tasks | `ScheduledTasks.csv` (199 rows) for `VCBHN*` | **Not present.** Confirms the Live Response `remediate scheduledtask` removal (02:01) held. |
| Security Event Log | `Security.evtx` (events since Nov 25) parsed for task events | **4698 (task created) `\VCBHN-Lab-Updater` at 02:00:15** → **4699 (task deleted) at 02:01:10**: the full persistence lifecycle. **No 4698 at 01:44**, which independently proves the original `schtasks /create` never registered a task. Top IDs: 4688 ×679, 4674 ×284, 4663 ×209, **4673 ×158** (the noisy event Module 01's DCR transform drops before Sentinel). |
| Autoruns | `Autoruns.txt` for `VCBHN` / unknown Run keys | No lab persistence in Run keys, services or startup. |
| Processes | `Processes.csv` (108 processes) | Expected security and agent stack only: MsSense, MsMpEng, NisSrv, SenseNDR, MpDefenderCoreService, MonAgentCore (AMA), WindowsAzureGuestAgent. No lingering encoded PowerShell. |
| Network connections | `ActiveNetConnections.txt` (`netstat -abno`), DNS cache | Established sessions only from the Azure guest agents. Listening ports are standard Server roles: 135/139/445 (SMB/RPC), **3389 (RDP, JIT-gated at the NSG)**, 5985/47001 (WinRM). DNS cache shows only Microsoft telemetry, Defender and Log Analytics endpoints. |
| Users and groups | `LocalGroups.txt` | Administrators = `labadmin` only (no attacker-added account, T1136 not observed). |
| Prefetch | `PrefetchFilesList.txt` | **0 files.** Windows Server disables Prefetch by default (`EnablePrefetcher = 0`), so this artifact is useless on servers unless enabled. A good reason to rely on EDR process telemetry instead. |
| Temp directories | `labadmin_TempDirFiles.txt` | Empty; the EICAR drop went to `C:\Windows\TEMP` (SYSTEM) and was already quarantined. |

## Response actions
| Action | Time | Result |
|---|---|---|
| Antivirus (automatic) | 01:44:25 | EICAR quarantined |
| Live Response `connect` + `scheduledtasks` | ~02:00 | Session established; full task inventory listed (`evidence/lab42-live-response-scheduledtasks.jpg`) |
| Live Response `remediate scheduledtask VCBHN-Lab-Updater` | ~02:03 | `remediation_status: Quarantined`, `remediation_state: Cleared`, no errors (`evidence/lab42-live-response-remediate-schtask.jpg`) |

## Root cause and recommendations
- Initial access in this emulation is a privileged Azure control-plane action (Run Command). Recommendation: alert on `runCommand/action` by anyone other than the automation identity; limit `Virtual Machine Contributor` to just-in-time access through PIM (SC-300 lab).
