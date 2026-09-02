import Foundation
import SwiftData

@MainActor
final class PersistenceController {
    let container: ModelContainer
    let cloudEnabled: Bool
    let startupMessage: String?

    init(inMemory: Bool = false) {
        let schema = Schema([RecipeRecord.self, RecipeCollection.self])
        let isRunningTests = NSClassFromString("XCTestCase") != nil
            || ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
            || ProcessInfo.processInfo.arguments.contains("-ui-testing")
        #if TABLEKEEP_ICLOUD_AVAILABLE
        let iCloudCapabilityAvailable = true
        #else
        let iCloudCapabilityAvailable = false
        #endif
        let requestedCloud = iCloudCapabilityAvailable
            && !inMemory
            && !isRunningTests
            && UserDefaults.standard.bool(forKey: "settings.iCloudSync")
        #if TABLEKEEP_ICLOUD_AVAILABLE && !targetEnvironment(simulator)
        let hasICloudAccount = FileManager.default.ubiquityIdentityToken != nil
        #else
        let hasICloudAccount = false
        #endif
        let wantsCloud = requestedCloud && hasICloudAccount
        if wantsCloud {
            do {
                let config = ModelConfiguration("Tablekeep", schema: schema, isStoredInMemoryOnly: false,
                                                cloudKitDatabase: .private("iCloud.com.issacfriedman.tablekeep"))
                container = try ModelContainer(for: schema, configurations: [config])
                cloudEnabled = true
                startupMessage = nil
                return
            } catch {
                startupMessage = "iCloud sync is unavailable, so Tablekeep opened your local library. \(error.localizedDescription)"
            }
        } else if requestedCloud {
            startupMessage = "iCloud sync is requested, but no iCloud account is available. Tablekeep opened your local library instead. Sign in to iCloud and relaunch to enable sync."
        } else { startupMessage = nil }
        do {
            let storeName = isRunningTests ? "TablekeepUITest" : "Tablekeep"
            let config = ModelConfiguration(storeName, schema: schema, isStoredInMemoryOnly: inMemory, cloudKitDatabase: .none)
            container = try ModelContainer(for: schema, configurations: [config])
            cloudEnabled = false
        } catch {
            fatalError("Unable to open Tablekeep storage: \(error)")
        }
    }
}
