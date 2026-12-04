import BowlingCore
import BowlingData
import Foundation
import Testing
@testable import Bowling

@Suite struct UITestLaunchTests {
    @Test func activeOnlyWithTheArgument() {
        #expect(UITestLaunch.isActive(["Bowling", "-uiTesting"]))
        #expect(!UITestLaunch.isActive(["Bowling"]))
    }

    @Test func persistentOnlyWithTheArgument() {
        #expect(UITestLaunch.isPersistent(["Bowling", "-uiTesting", "-persistentStore"]))
        #expect(!UITestLaunch.isPersistent(["Bowling", "-uiTesting"]))
    }

    @Test func persistentStoreOnlyForAnEmptyStoreOrTheTestsSam() {
        #expect(UITestLaunch.persistentStoreIsSafe(ownerName: nil, sessionCount: 0))
        #expect(UITestLaunch.persistentStoreIsSafe(ownerName: "Sam", sessionCount: 0))
        #expect(!UITestLaunch.persistentStoreIsSafe(ownerName: "Marilyn", sessionCount: 0))
        #expect(!UITestLaunch.persistentStoreIsSafe(ownerName: "Sam", sessionCount: 1))
        #expect(!UITestLaunch.persistentStoreIsSafe(ownerName: nil, sessionCount: 3))
    }

    @Test func storeHasOwnerSam() throws {
        let store = try UITestLaunch.openStore()
        let owner = try #require(store.bowlers.owner())
        #expect(owner.name == "Sam")
        #expect(owner.statsProfile == .league)
    }

    @Test func defaultsStartEmpty() {
        UITestLaunch.defaults().set(true, forKey: "leftover")
        #expect(UITestLaunch.defaults().object(forKey: "leftover") == nil)
    }
}
