#if DEBUG
import BowlingCore
import BowlingData
import Foundation

/// The `-uiTesting` launch: an in-memory store whose owner already exists, so UI tests start
/// on Home, and settings that start empty on every run. Debug builds only.
enum UITestLaunch {
    static let argument = "-uiTesting"
    /// With `-uiTesting`: keep the store on disk between launches, so a test can relaunch the
    /// app and find what it saved. Without it the store is in memory and starts fresh.
    /// This writes to the simulator's real app store, not a copy: tests change the owner's
    /// settings and layouts there. On a simulator with no owner it creates "Sam", who then
    /// stays. Run it on a dedicated simulator. A store whose owner is anyone else, or that
    /// holds sessions, is someone's real data: the launch stops with a fatal error instead
    /// (`persistentStoreIsSafe`). The UI tests that pass it skip unless opted in.
    /// TODO: when CloudKit is enabled (BowlingSchema's cloudKitDatabase), this flag must not
    /// sync test writes.
    static let persistentArgument = "-persistentStore"
    static let suiteName = "com.marilynjov.bowling.uitesting"

    static func isActive(_ arguments: [String] = ProcessInfo.processInfo.arguments) -> Bool {
        arguments.contains(argument)
    }

    static func isPersistent(_ arguments: [String] = ProcessInfo.processInfo.arguments) -> Bool {
        arguments.contains(persistentArgument)
    }

    static func openStore() throws -> BowlingStore {
        try openStore(persistent: isPersistent())
    }

    static func openStore(persistent: Bool) throws -> BowlingStore {
        let store = persistent ? try BowlingStore() : try BowlingStore(inMemory: true)
        if persistent {
            let owner = store.bowlers.owner()?.name
            let sessions = store.sessions.sessions().count
            guard persistentStoreIsSafe(ownerName: owner, sessionCount: sessions) else {
                fatalError("""
                    -persistentStore refused: the store's owner is \(owner ?? "missing") with \(sessions) \
                    sessions, which may be real data. Run the persistent UI tests on a dedicated simulator.
                    """)
            }
        }
        if store.bowlers.owner() == nil {
            _ = try store.bowlers.createOwner(name: "Sam", handedness: .right, statsProfile: .league)
        }
        return store
    }

    /// Whether `-persistentStore` may write to an on-disk store: only an empty one (no owner,
    /// no sessions) or the one an earlier UI test run made (owner "Sam", no sessions).
    static func persistentStoreIsSafe(ownerName: String?, sessionCount: Int) -> Bool {
        guard sessionCount == 0 else { return false }
        return ownerName == nil || ownerName == "Sam"
    }

    /// Cleared first, so nothing a previous run remembered carries over.
    static func defaults() -> UserDefaults {
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        return defaults
    }
}
#endif
