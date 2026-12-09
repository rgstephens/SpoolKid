//
//  PrinterSlotMappingStoreTests.swift
//  SpoolKidTests
//
//  The location ↔ Bambu slot mapping behind Mount: keyed by location uuid,
//  one location per slot; plus the Printer tab's kind gating.
//

import Foundation
import Testing
@testable import SpoolKid

struct PrinterSlotMappingStoreTests {
    private func store() -> PrinterSlotMappingStore {
        PrinterSlotMappingStore(defaults: UserDefaults(suiteName: UUID().uuidString)!)
    }

    private let slotA = BambuSlot(printerId: 1, amsId: 0, trayId: 0)
    private let slotB = BambuSlot(printerId: 1, amsId: 255, trayId: 0)

    @Test func setsReadsAndClearsASlot() {
        let store = store()
        let shelf = UUID()
        #expect(store.slot(for: shelf) == nil)
        store.set(slotA, for: shelf)
        #expect(store.slot(for: shelf) == slotA)
        #expect(store.location(for: slotA) == shelf)
        store.set(nil, for: shelf)
        #expect(store.slot(for: shelf) == nil)
        #expect(store.all().isEmpty)
    }

    @Test func aSlotBelongsToOneLocation() {
        let store = store()
        let first = UUID(), second = UUID()
        store.set(slotA, for: first)
        store.set(slotA, for: second)
        #expect(store.slot(for: first) == nil)
        #expect(store.slot(for: second) == slotA)
        #expect(store.location(for: slotA) == second)
    }

    @Test func movingALocationToAnotherSlotFreesTheOldOne() {
        let store = store()
        let shelf = UUID()
        store.set(slotA, for: shelf)
        store.set(slotB, for: shelf)
        #expect(store.location(for: slotA) == nil)
        #expect(store.location(for: slotB) == shelf)
        #expect(store.all().count == 1)
    }

    @Test func survivesANewStoreOnTheSameDefaults() {
        let defaults = UserDefaults(suiteName: UUID().uuidString)!
        let shelf = UUID()
        PrinterSlotMappingStore(defaults: defaults).set(slotB, for: shelf)
        #expect(PrinterSlotMappingStore(defaults: defaults).slot(for: shelf) == slotB)
    }
}

struct PrinterKindGatingTests {
    @Test func theTabFollowsTheChosenKind() {
        #expect(ContentView.printerConfigured(kind: .snapmakerU1, u1Address: "http://10.0.0.5", bamBuddyAddress: ""))
        #expect(!ContentView.printerConfigured(kind: .snapmakerU1, u1Address: "", bamBuddyAddress: "http://10.0.0.6:8000"))
        #expect(ContentView.printerConfigured(kind: .bambuddy, u1Address: "", bamBuddyAddress: "http://10.0.0.6:8000"))
        #expect(!ContentView.printerConfigured(kind: .bambuddy, u1Address: "http://10.0.0.5", bamBuddyAddress: ""))
    }

    @Test func u1ReadersAreOffWhileBamBuddyIsChosen() {
        let u1 = ContentView.readerAvailability(
            deviceReadsNFC: false, address: "http://10.0.0.5", plugin: nil, isOnline: false, kind: .snapmakerU1)
        let bambu = ContentView.readerAvailability(
            deviceReadsNFC: false, address: "http://10.0.0.5", plugin: nil, isOnline: false, kind: .bambuddy)
        #expect(u1.printerReadersConfigured)
        #expect(!bambu.printerReadersConfigured)
    }

    @Test func bamBuddyIsActiveOnlyWhenChosenAndSetUp() {
        let defaults = UserDefaults(suiteName: UUID().uuidString)!
        defaults.set("http://10.0.0.6:8000", forKey: AppConfig.bamBuddyURLKey)
        #expect(!BamBuddyService.isActive(defaults: defaults))
        defaults.set(PrinterKind.bambuddy.rawValue, forKey: AppConfig.printerKindKey)
        #expect(BamBuddyService.isActive(defaults: defaults))
        defaults.removeObject(forKey: AppConfig.bamBuddyURLKey)
        #expect(!BamBuddyService.isActive(defaults: defaults))
    }

    @Test func mountProblemsAreReportedButSuccessIsQuiet() {
        func result(_ outcome: BamBuddyMountOutcome) -> SlotMount.Result {
            SlotMount.Result(outcome: outcome, slotName: "AMS 1 · Slot 2", locationName: "P1S AMS 1 · Slot 2")
        }
        #expect(result(.confirmed).problem == nil)
        #expect(result(.savedPrinterOffline).problem?.contains("offline") == true)
        #expect(result(.savedNotConfirmed).problem?.contains("AMS 1 · Slot 2") == true)
        #expect(result(.failed("archived")).problem?.contains("archived") == true)
    }
}
