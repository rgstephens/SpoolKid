//
//  PrinterSlotSection.swift
//  SpoolKid
//
//  Purpose: A location page's "Printer Slot" section, where a location is
//  made to stand for a Bambu AMS or external slot. Scanning a spool and then
//  this location's tag mounts the spool there through BamBuddy (issue #1).
//
//  Shown only when Mount can work: BamBuddy is the printer, the library is
//  Spoolman, and the location is registered (its uuid is what tags carry).
//

//
// Copyright (c) 2026 Greg Stephens. All rights reserved.
// Licensed under the GNU AGPL v3.0 only; commercial licenses: see COMMERCIAL.md.
// See LICENSE in the project root for details.
//

import SwiftUI

struct PrinterSlotSection: View {
    @ObservedObject var store: SpoolDataStore
    let locationName: String

    @ObservedObject private var bamBuddy = BamBuddyService.shared
    @AppStorage(AppConfig.printerKindKey) private var printerKind = PrinterKind.snapmakerU1.rawValue
    @AppStorage(AppConfig.bamBuddyURLKey) private var bamBuddyURL = ""
    /// Re-read from the store on change; the store itself is not observable.
    @State private var mapped: BambuSlot?

    private var mappings: PrinterSlotMappingStore { PrinterSlotMappingStore() }
    private var record: LocationRecord? { store.locationRegistry?.record(named: locationName) }

    private var isShown: Bool {
        printerKind == PrinterKind.bambuddy.rawValue
            && BamBuddyService.isConfigured(address: bamBuddyURL)
            && store.capabilities.kind == .spoolman
            && record != nil
    }

    /// The chosen printer's slots, plus the mapped one if it belongs to
    /// another printer, so the picker can always show the current value.
    private var choices: [BambuSlot] {
        var slots = bamBuddy.selectedPrinterId.flatMap { id in bamBuddy.status?.slots(printerId: id) } ?? []
        if let mapped, !slots.contains(mapped) { slots.append(mapped) }
        return slots
    }

    var body: some View {
        if isShown {
            Section {
                Picker(selection: Binding(get: { mapped }, set: choose)) {
                    Text("None", comment: "Printer slot picker choice for a location that is not a printer slot.")
                        .tag(BambuSlot?.none)
                    ForEach(choices, id: \.self) { slot in
                        Text(label(for: slot)).tag(Optional(slot))
                    }
                } label: {
                    Text("Slot", comment: "Label of the picker on a location's page that makes the location stand for a Bambu printer slot.")
                }
                .accessibilityIdentifier("location.printerSlot")

                if let mapped, let tray = bamBuddy.status?.tray(at: mapped) {
                    LabeledContent {
                        Text(tray.materialLabel ?? String(localized: "Empty", comment: "What a Bambu printer slot holds when it has no filament set."))
                    } label: {
                        Text("On the Printer", comment: "Label on a location's page for what the mapped printer slot currently holds.")
                    }
                }
            } header: {
                Text("Printer Slot", comment: "Section header on a location's page for mapping it to a Bambu printer slot.")
            } footer: {
                Text("Scanning a spool and then this location's tag mounts the spool in the slot through BamBuddy.", comment: "Footer of the Printer Slot section on a location's page.")
            }
            .task(id: locationName) { await load() }
        }
    }

    private func label(for slot: BambuSlot) -> String {
        let name = slot.displayName(numberExternal: bamBuddy.status?.hasSeveralExternalHolders ?? false)
        guard slot != mapped, let owner = mappings.location(for: slot),
              let ownerName = store.registeredLocations.first(where: { $0.uuid == owner })?.name else { return name }
        return String(localized: "\(name) (now \(ownerName))", comment: "Printer slot picker choice already taken by another location. First %@ is the slot name, second that location's name.")
    }

    private func choose(_ slot: BambuSlot?) {
        guard let record else { return }
        mappings.set(slot, for: record.uuid)
        mapped = mappings.slot(for: record.uuid)
    }

    private func load() async {
        mapped = record.flatMap { mappings.slot(for: $0.uuid) }
        if bamBuddy.connection != .online {
            await bamBuddy.connect()
        } else {
            await bamBuddy.refreshStatus()
        }
    }
}
