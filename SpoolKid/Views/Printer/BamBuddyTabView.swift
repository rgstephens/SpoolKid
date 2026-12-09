//
//  BamBuddyTabView.swift
//  SpoolKid
//
//  Purpose: The Printer tab when the printer is a Bambu Lab one behind
//  BamBuddy: each AMS and external slot, what the printer says it holds, and
//  the location that stands for it. A slot without a location gets one here,
//  ready for a tag to be written on its page (issue #1).
//
//  Read-only towards the printer: loading a spool is Mount, from a scan.
//

//
// Copyright (c) 2026 Greg Stephens. All rights reserved.
// Licensed under the GNU AGPL v3.0 only; commercial licenses: see COMMERCIAL.md.
// See LICENSE in the project root for details.
//

import SwiftUI

struct BamBuddyTabView: View {
    @EnvironmentObject private var store: SpoolDataStore
    @ObservedObject private var bamBuddy = BamBuddyService.shared
    @Environment(\.scenePhase) private var scenePhase
    @State private var showSettings = false
    @State private var refreshError: String?
    /// Bumped after a mapping changes, so rows re-read the mapping store.
    @State private var mappingRevision = 0
    @AppStorage(AppConfig.bamBuddyURLKey) private var address = ""

    var body: some View {
        NavigationStack {
            content
                // Back from a location page, whose slot may have changed.
                .onAppear { mappingRevision += 1 }
                .navigationDestination(isPresented: $showSettings) { BamBuddySettingsView() }
        }
        .task { await connectIfNeeded() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await connectIfNeeded() } }
        }
    }

    @ViewBuilder
    private var content: some View {
        if BamBuddyService.isConfigured(address: address) {
            slotList
        } else {
            BamBuddySettingsView()
        }
    }

    private var slotList: some View {
        List {
            Section {
                statusRow
            }

            if let status = bamBuddy.status, let printerId = bamBuddy.selectedPrinterId {
                ForEach(status.ams.sorted { $0.id < $1.id }, id: \.id) { unit in
                    Section {
                        ForEach(unit.tray.sorted { $0.id < $1.id }, id: \.id) { tray in
                            slotRow(BambuSlot(printerId: printerId, amsId: unit.id, trayId: tray.id), tray: tray, status: status)
                        }
                    } header: {
                        Text(verbatim: unitTitle(unit))
                    }
                }
                let external = status.slots(printerId: printerId).filter(\.isExternal)
                if !external.isEmpty {
                    Section {
                        ForEach(external, id: \.self) { slot in
                            slotRow(slot, tray: status.tray(at: slot), status: status)
                        }
                    } header: {
                        Text("External", comment: "Section header in the Bambu Printer tab for the external spool holders.")
                    }
                }
            }

            if store.capabilities.kind != .spoolman {
                Section {
                    Label(String(localized: "Mount needs Spoolman as SpoolKid's library, because BamBuddy assigns Spoolman spools.", comment: "Warning in BamBuddy settings when SpoolKid's library is not Spoolman."), systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.orange)
                }
            }
        }
        .navigationTitle(Text(verbatim: bamBuddy.selectedPrinter?.name ?? "BamBuddy"))
        .refreshable { await refresh() }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showSettings = true
                } label: {
                    Label {
                        Text("Printer Settings", comment: "Toolbar button in the Bambu Printer tab that opens BamBuddy settings.")
                    } icon: {
                        Image(systemName: "gearshape")
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var statusRow: some View {
        switch bamBuddy.connection {
        case .connecting:
            HStack {
                ProgressView()
                Text("Connecting…", comment: "Shown while SpoolKid connects to BamBuddy.")
            }
        case .offline(let reason):
            Label(reason, systemImage: "exclamationmark.triangle").foregroundStyle(.red)
        case .online, .notConfigured:
            if bamBuddy.selectedPrinterId == nil {
                Button {
                    showSettings = true
                } label: {
                    Text("Choose a printer in BamBuddy settings.", comment: "Bambu Printer tab row when BamBuddy has several printers and none is chosen.")
                }
            } else if let status = bamBuddy.status {
                Label {
                    Text(status.connected
                         ? String(localized: "Printer connected to BamBuddy", comment: "Bambu Printer tab status when BamBuddy is connected to the printer.")
                         : String(localized: "Printer offline in BamBuddy", comment: "Bambu Printer tab status when BamBuddy cannot reach the printer."))
                } icon: {
                    Image(systemName: status.connected ? "checkmark.circle.fill" : "wifi.slash")
                        .foregroundStyle(status.connected ? .green : .orange)
                }
            } else if let refreshError {
                Label(refreshError, systemImage: "exclamationmark.triangle").foregroundStyle(.red)
            } else {
                ProgressView()
            }
        }
    }

    private func unitTitle(_ unit: BamBuddyAMSUnit) -> String {
        // The unit's own name: the first slot's name up to the separator.
        let name = BambuSlot(printerId: 0, amsId: unit.id, trayId: 0).displayName()
        return name.components(separatedBy: " · ").first ?? name
    }

    private func slotRow(_ slot: BambuSlot, tray: BamBuddyTray?, status: BamBuddyPrinterStatus) -> some View {
        let name = slot.displayName(numberExternal: status.hasSeveralExternalHolders)
        let location = locationName(for: slot)
        return HStack(spacing: 12) {
            Circle()
                .fill(tray?.colorHex.flatMap { Color(hex: $0) } ?? Color.secondary.opacity(0.15))
                .overlay(Circle().strokeBorder(.secondary.opacity(0.4), lineWidth: 1))
                .frame(width: 28, height: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: name).font(.body)
                Text(tray?.materialLabel ?? String(localized: "Empty", comment: "What a Bambu printer slot holds when it has no filament set."))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if let location {
                NavigationLink {
                    LocationDetailView(store: store, locationName: location)
                } label: {
                    Text(verbatim: location)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .fixedSize()
            } else if store.capabilities.kind == .spoolman {
                Button {
                    Task { await createLocation(for: slot, named: name) }
                } label: {
                    Text("Create Location", comment: "Button on a Bambu printer slot row that creates a location standing for the slot.")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        }
        .accessibilityIdentifier("bambuddy.slot.\(slot.amsId).\(slot.trayId)")
    }

    private func locationName(for slot: BambuSlot) -> String? {
        // Read so the body re-renders when a mapping changes.
        _ = mappingRevision
        guard let uuid = PrinterSlotMappingStore().location(for: slot) else { return nil }
        return store.registeredLocations.first { $0.uuid == uuid }?.name
    }

    /// "<printer> AMS 1 · Slot 2", mapped to the slot. Its tag is written from
    /// its page, like any location's.
    private func createLocation(for slot: BambuSlot, named slotName: String) async {
        let printer = bamBuddy.selectedPrinter?.name ?? "BamBuddy"
        let name = "\(printer) \(slotName)"
        let outcome = await store.addLocation(name: name)
        guard outcome.isSuccess, let record = store.locationRegistry?.record(named: name) else {
            store.postSaveNotice(
                outcome.note(locationName: name, storage: store.capabilities.storagePlace)
                    ?? String(localized: "The location could not be created.", comment: "Notice when creating a location for a printer slot failed and no reason is known."),
                record: name)
            return
        }
        if let note = outcome.note(locationName: name, storage: store.capabilities.storagePlace) {
            store.postSaveNotice(note, record: name)
        }
        PrinterSlotMappingStore().set(slot, for: record.uuid)
        mappingRevision += 1
    }

    private func connectIfNeeded() async {
        if bamBuddy.connection != .online {
            await bamBuddy.connect()
        } else {
            await refresh()
        }
    }

    private func refresh() async {
        if bamBuddy.connection != .online {
            await bamBuddy.connect()
        } else {
            refreshError = await bamBuddy.refreshStatus()
        }
    }
}
