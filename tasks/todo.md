# Issue #1 — BamBuddy integration (Mount spools to Bambu AMS slots)

Branch: `feat/bambuddy-mount`. Issue: https://github.com/rgstephens/SpoolKid/issues/1 (no comments at start; body is the spec).

## Requirements and sources

| # | Requirement / decision | Source |
|---|---|---|
| R1 | BamBuddy offered as a printer option instead of Snapmaker U1 | Issue body, Summary |
| R2 | Keep Spoolman integration and tag creation unchanged | Issue body, Summary |
| R3 | Location tags for Bambu filament positions (AMS n slots, AMS-HT, External) | Issue body, Summary step 1 |
| R4 | Mount: scan spool tag, then slot tag → BamBuddy assignment | Issue body, Summary step 2–3 |
| R5 | Talk to BamBuddy REST, not printer MQTT | Issue body, Decision |
| R6 | Also set Spoolman `location` on mount | Issue body, "Updating Spoolman's location alone…" |
| R7 | API key auth (`X-API-Key`), check Spoolman mode, min version | Issue body, API table + Scope 2 |
| R8 | Map location UUID → slot inside SpoolKid; tag format unchanged | Issue body, Scope 3 |
| R9 | Offer slots from live AMS layout when mapping | Issue body, Scope 3 |
| R10 | Read-back via `/status`; report printer didn't confirm on timeout | Issue body, Scope 4 |
| R11 | Read-only AMS grid in the Printer tab | Issue body, Scope 5 + owner decision 8 Dec 2026 (chat) |
| R12 | Either/or printer kind (U1 or BamBuddy) | Owner decision 8 Dec 2026 (chat) |
| R13 | U1 PrinterService untouched; no full protocol refactor in this PR | Owner decision 8 Dec 2026 (chat) |

## Tasks
- [x] PrinterKind + AppConfig keys; Settings picker; ContentView tab gating
- [x] BamBuddy models + slot naming + version compare
- [x] BamBuddyClient (injectable transport), BamBuddyError
- [x] BamBuddyService (connect/refresh/remove/mount with read-back)
- [x] PrinterSlotMappingStore (UserDefaults, 1:1)
- [x] SlotMount helper; hook LocationAssignmentView.commit + LocationDetailView.assign
- [x] LocationDetailView "Printer Slot" section + slot picker
- [x] BamBuddySettingsView, BamBuddyTabView (AMS grid, create slot location)
- [x] Localizable.xcstrings: comments + de/sl/zh-Hans for all new strings
- [x] Tests: client, models, mapping store, service, ContentView gating
- [x] Full test suite on simulator: no new failures vs main (12 pre-existing)
- [x] E2E in Simulator vs Spoolman (docker) + fake BamBuddy; screenshots
- [x] PR with traceability table, screenshots (secret gist), attribution

## Review (8 Dec 2026)
- Unit tests: full SpoolKidTests suite on the branch passes 4,490 tests and fails 12; main fails the same 12 (9 Keychain and 2 OIDC token-store tests in an unsigned simulator build, plus the stale "The sign-in page could not be shown." catalog entry already on main). 48 new BamBuddy tests pass.
- E2E in the iPhone 18 Pro simulator against Spoolman 0.27.1 (Docker) and a fake BamBuddy implementing the five endpoints:
  - wrong API key: "BamBuddy refused the API key…"; right key: connected, P1S picked automatically
  - Printer tab lists AMS 1/2 trays; "Create Location" created "P1S AMS 1 · Slot 2" and mapped it
  - Assign a Spool on that location: Spoolman location set; fake received `{ams_id 0, tray_id 1, spoolman_spool_id 1, move true}`; read-back confirmed (no notice); slot shows PLA Basic Orange
  - BamBuddy stopped: notice "Moved to …, but BamBuddy did not mount it: … could not be reached"
- Not exercised in the simulator: NFC scan path (no NFC); it calls the same `SlotMount` helper.
- Follow-ups: when a new spool is mounted into a slot, move the previous spool out of the slot location in Spoolman; bulk assignment and Manage Locations moves don't mount; welcome guide still offers only the U1; full printer-protocol refactor.
