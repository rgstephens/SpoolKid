//
//  SlotMount.swift
//  SpoolKid
//
//  Purpose: Mount — what happens after a spool is moved to a location that
//  stands for a Bambu printer slot. The library move (the Spoolman location)
//  has already happened; this tells BamBuddy, which records the spool in the
//  slot and configures the printer (issue #1).
//
//  Called from every single-spool move into a location: the guided scan flow
//  and the location page's "Assign a Spool".
//

//
// Copyright (c) 2026 Greg Stephens. All rights reserved.
// Licensed under the GNU AGPL v3.0 only; commercial licenses: see COMMERCIAL.md.
// See LICENSE in the project root for details.
//

import Foundation

@MainActor
enum SlotMount {
    /// The slot a location stands for, when Mount applies at all: BamBuddy is
    /// the printer, and the library is Spoolman (BamBuddy assigns Spoolman
    /// spool ids, which no other backend's ids are).
    static func slot(
        forLocationNamed name: String, store: SpoolDataStore,
        defaults: UserDefaults = .standard
    ) -> BambuSlot? {
        guard store.capabilities.kind == .spoolman, BamBuddyService.isActive(defaults: defaults),
              let record = store.locationRegistry?.record(named: name) else { return nil }
        return PrinterSlotMappingStore(defaults: defaults).slot(for: record.uuid)
    }

    /// Mounts the spool when the location is a slot. Returns what to tell the
    /// user, or nil when nothing needs saying (not a slot).
    static func mountIfSlot(
        spoolId: Int, locationName: String, store: SpoolDataStore,
        bamBuddy: BamBuddyService? = nil
    ) async -> Result? {
        let bamBuddy = bamBuddy ?? .shared
        guard let slot = slot(forLocationNamed: locationName, store: store) else { return nil }
        let filament = store.spools.first { $0.id == spoolId }?.filament
        let outcome = await bamBuddy.mount(
            spoolId: spoolId, at: slot,
            expectedMaterial: filament?.material, expectedColorHex: filament?.colorHex)
        return Result(outcome: outcome, slotName: slot.displayName(), locationName: locationName)
    }

    struct Result: Equatable {
        let outcome: BamBuddyMountOutcome
        let slotName: String
        let locationName: String

        /// Something the user must act on or know about. Nil when it worked.
        var problem: String? {
            switch outcome {
            case .confirmed:
                return nil
            case .savedPrinterOffline:
                return String(localized: "BamBuddy saved the spool in \(slotName), but the printer is offline. BamBuddy sets up the slot when the printer reconnects.", comment: "Notice after mounting a spool while the printer was not connected to BamBuddy. %@ is the slot name, like AMS 1 · Slot 2.")
            case .savedNotConfirmed:
                return String(localized: "BamBuddy saved the spool in \(slotName), but the printer has not confirmed it yet. Check the slot on the printer.", comment: "Notice after mounting a spool when the printer did not report the new filament in time. %@ is the slot name.")
            case .failed(let reason):
                return String(localized: "Moved to \(locationName), but BamBuddy did not mount it: \(reason)", comment: "Notice when the spool's location was set but BamBuddy refused the slot assignment. First %@ is the location, second BamBuddy's reason.")
            }
        }

        /// A short line for the guided session's status.
        var summary: String {
            switch outcome {
            case .confirmed:
                return String(localized: "Mounted in \(slotName). The printer confirmed it.", comment: "Status after BamBuddy mounted a spool and the printer confirmed it. %@ is the slot name.")
            case .savedPrinterOffline, .savedNotConfirmed:
                return String(localized: "Saved in BamBuddy for \(slotName); waiting for the printer.", comment: "Status after BamBuddy saved a mount the printer has not confirmed yet. %@ is the slot name.")
            case .failed:
                return String(localized: "BamBuddy did not mount it.", comment: "Status after BamBuddy refused to mount a spool.")
            }
        }
    }
}
