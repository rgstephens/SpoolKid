//
//  PrinterSlotMappingStore.swift
//  SpoolKid
//
//  Purpose: Which location stands for which Bambu printer slot. Keyed by the
//  location's uuid — the identity its tags carry — so a tag never has to be
//  rewritten to point at another slot, and renaming the location keeps it
//  (issue #1, "map the location uuid to a slot inside SpoolKid").
//
//  One location per slot: giving a slot to a location takes it from any other,
//  so a scan of a slot tag can only ever mean one slot.
//

//
// Copyright (c) 2026 Greg Stephens. All rights reserved.
// Licensed under the GNU AGPL v3.0 only; commercial licenses: see COMMERCIAL.md.
// See LICENSE in the project root for details.
//

import Foundation

nonisolated struct PrinterSlotMappingStore: Sendable {
    nonisolated(unsafe) private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func all() -> [UUID: BambuSlot] {
        guard let data = defaults.data(forKey: AppConfig.printerSlotMappingsKey),
              let raw = try? JSONDecoder().decode([String: BambuSlot].self, from: data) else { return [:] }
        var result: [UUID: BambuSlot] = [:]
        for (key, slot) in raw {
            if let uuid = UUID(uuidString: key) { result[uuid] = slot }
        }
        return result
    }

    func slot(for location: UUID) -> BambuSlot? {
        all()[location]
    }

    func location(for slot: BambuSlot) -> UUID? {
        all().first { $0.value == slot }?.key
    }

    /// Nil clears the location's slot.
    func set(_ slot: BambuSlot?, for location: UUID) {
        var mappings = all()
        if let slot {
            for (key, value) in mappings where value == slot { mappings[key] = nil }
        }
        mappings[location] = slot
        write(mappings)
    }

    private func write(_ mappings: [UUID: BambuSlot]) {
        let raw = Dictionary(uniqueKeysWithValues: mappings.map { ($0.key.uuidString, $0.value) })
        if raw.isEmpty {
            defaults.removeObject(forKey: AppConfig.printerSlotMappingsKey)
        } else if let data = try? JSONEncoder().encode(raw) {
            defaults.set(data, forKey: AppConfig.printerSlotMappingsKey)
        }
    }
}
