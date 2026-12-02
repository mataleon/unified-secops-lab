# Advanced features: decisions

Configured 2026-12-01 in **Defender portal → System → Settings → Endpoints → Advanced features** for tenant `edd024` (lab). Seven features were off and were turned on; all others were already set as shown.

![Preferences saved](evidence/lab31-advanced-features-saved.jpg)

| Feature | Before → After | Why | Dependency / caveat |
|---|---|---|---|
| Enable EDR in block mode | Off → **On** | Lets EDR block malicious artifacts found after the fact, even if Defender Antivirus is in passive mode behind another AV | Doesn't change detection or alerting, only adds blocking |
| Allow or block file | Off → **On** | Needed for **file hash indicators** (Lab 3.3) | Defender Antivirus on + cloud-delivered protection |
| Custom network indicators | Off → **On** | Needed for **IP/URL/domain indicators** (Lab 3.3) and for MDCA to block unsanctioned apps | Devices need **network protection in block mode**, otherwise indicators only audit |
| Microsoft Defender for Cloud Apps | Off → **On** | Sends endpoint traffic signals to MDCA for shadow-IT discovery and app blocking | E5 / EMS E5 licence |
| Web content filtering | Off → **On** | Category-based web blocking via policy | Network protection in block mode |
| Live Response | Off → **On** | Remote shell for investigation (Module 04) | RBAC: needs a Live Response role permission |
| Live Response for Servers | Off → **On** | `vm-win-01` is **Windows Server 2022**, so without this, Live Response won't connect to it | Separate switch from workstation Live Response, a common exam trap |
| Live Response unsigned script execution | Off (kept) | Unsigned scripts would let anyone with Live Response run arbitrary code; sign scripts instead | — |
| Tamper protection | On (already) | Stops malware or admins switching off AV, real-time protection or cloud protection locally | — |
| Device discovery | On (already) | Finds unmanaged devices; needed for attack-disruption coverage | — |
| Download quarantined files | On (already) | Analysts can retrieve quarantined samples for analysis | Files stored in the MDE data location |
| Restrict correlation to scoped device groups | Off (kept) | One SOC team sees everything; restricting would split related alerts into separate incidents | Only useful when different teams own different device groups |
| Isolation exclusion rules | Off (kept) | Not needed yet; revisit in Module 04 if isolation blocks the tools I need | — |
| Share endpoint alerts with Microsoft Compliance Center | Off (kept) | No insider-risk policies in this lab | — |
| Microsoft Intune connection | Off | No Intune licence in this tenant | Intune is needed for device-compliance Conditional Access |

**Automated investigation (AIR)** isn't a switch on this page in the current portal. The automation level is set per device group under **Settings → Endpoints → Auto remediation / Device groups** (Lab 3.4).
