#if DEBUG && canImport(SwiftData)
import CoreData
import SwiftData

/// Creates the record types and fields in iCloud's development environment.
///
/// iCloud otherwise only creates a field when a record first uses it, so a field that nobody has
/// filled in yet would be missing when the schema is deployed for released versions.
public enum CloudSchema {
    /// Returns what happened, for the developer to read.
    public static func prepare() async -> String {
        // Waits for iCloud, so it must not run on the main thread.
        await Task.detached {
            do {
                try create()
                print("ICLOUD SCHEMA READY")
                return "The iCloud schema is ready to be deployed."
            } catch {
                print("ICLOUD SCHEMA FAILED: \(error)")
                return "The iCloud schema could not be created. \(error)"
            }
        }.value
    }

    private static func create() throws {
        let folder = URL.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }

        let models: [any PersistentModel.Type] = [
            StoredCustomer.self, StoredProject.self, StoredEntry.self, StoredTimer.self,
        ]
        guard let model = NSManagedObjectModel.makeManagedObjectModel(for: models) else {
            throw CocoaError(.coreData)
        }
        let description = NSPersistentStoreDescription(url: folder.appending(path: "schema.store"))
        description.cloudKitContainerOptions = NSPersistentCloudKitContainerOptions(
            containerIdentifier: "iCloud.com.arnellconsulting.syssla")
        description.shouldAddStoreAsynchronously = false
        let container = NSPersistentCloudKitContainer(name: "Syssla", managedObjectModel: model)
        container.persistentStoreDescriptions = [description]
        var problem: (any Error)?
        container.loadPersistentStores { problem = $1 }
        if let problem { throw problem }
        try container.initializeCloudKitSchema()
        for store in container.persistentStoreCoordinator.persistentStores {
            try container.persistentStoreCoordinator.remove(store)
        }
    }
}
#endif
