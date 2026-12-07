# Lab 4.4: Automatic attack disruption review

Attack disruption only fires on **high-confidence, multi-stage attacks** that Microsoft's correlation engine links across signals (for example human-operated ransomware, BEC, AiTM phishing). A single benign lab VM won't trigger it, so this lab documents configuration, release procedure and the hunting evidence instead.

## 1. Where it's configured (unified Defender portal, Dec 2026)

Settings → Microsoft Defender XDR → **Automated response** (the old Endpoints → "Auto remediation" page now redirects here).

| Tab | What it controls | Lab state |
|---|---|---|
| **Device groups** | Automation level per device group, applied to *both* attack disruption and the built-in AIR engine | VCBHN-Finance = Semi (approval for all folders), VCBHN-Servers = Full, Ungrouped = Full (`evidence/lab44-automated-response-device-groups.jpg`) |
| **IPs** | IPs excluded from automatic containment (for example scanners, jump boxes) | None |
| **Identities** (Defender for Identity) | Accounts excluded from automatic **user containment / disable** | **Planned:** break-glass account (created in the SC-300 labs). If disruption disables the emergency access account during an incident, nobody can sign in to fix the tenant. |

> Exclusions are a trade-off: an excluded device or account will *not* be contained even if it's the one being attacked. Keep the list to accounts and devices whose loss would block recovery.

## 2. How disruption acts, and how to release

| Disruption action | What it does | How to release |
|---|---|---|
| **Contain device** | Blocks inbound/outbound traffic from the compromised device to other onboarded devices | Device page → **Release from containment** (or Action center → History → Undo) |
| **Contain user** (Defender for Identity / Endpoint) | Blocks the user's lateral movement and remote access on onboarded devices | Action center → History → select the action → **Undo**, or user page → Release |
| **Disable user** (Entra ID / AD via Defender for Identity) | Disables the account in AD/Entra ID | Re-enable from the user page or Action center → Undo; reset credentials first if compromised |
| **Contain IP / cloud app session revoke** | Blocks a malicious IP / revokes sessions | Action center → Undo |

All disruption actions are tagged **"Attack Disruption"** on the incident and show up in Action center → History with *Action source = Automatic attack disruption*.

## 3. Hunting evidence

```kusto
DisruptionAndResponseEvents
| where Timestamp > ago(30d)
| summarize Events = count(), Last = max(Timestamp) by ActionType
```

**Result on Dec 7, 2026: 0 rows** (`evidence/lab44-disruption-events-query.jpg`). The table exists and the query is valid; nothing in the lab met the confidence bar. In a real tenant this table shows, per action, the contained/disabled entity, the incident it came from, and the before/after state, so it's the audit source for "what did automation do to us last month?"

## 4. Exam notes (SC-200)
- Attack disruption is **automatic, not configurable per rule**. You control it only through device-group automation levels and the exclusion lists.
- It needs Defender XDR with the relevant workloads onboarded (MDE for device containment; MDI for user containment and disable).
- Device groups with **No automated response** still get alerts, but disruption won't contain those devices.
