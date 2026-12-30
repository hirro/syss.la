extension Records {
    /// Combines changes made on the device and on GitHub since the last sync.
    static func merged(base: Records, local: Records, remote: Records) -> Records {
        Records(
            customers: merge(base.customers, local.customers, remote.customers, canDelete: false),
            projects: merge(base.projects, local.projects, remote.projects, canDelete: false),
            entries: StorageLayout.sorted(
                merge(base.entries, local.entries, remote.entries, canDelete: true)))
    }

    /// With `canDelete` false, a record that is missing on one side is put back. Customers and
    /// projects are only ever archived, but the Expo app leaves archived customers out of the file.
    private static func merge<R: Record>(
        _ base: [R], _ local: [R], _ remote: [R], canDelete: Bool
    ) -> [R] {
        let (baseByID, localByID, remoteByID) = (base.byID, local.byID, remote.byID)
        var seen = Set<String>()
        return (local + remote).compactMap { record in
            let id = record.id
            guard seen.insert(id).inserted else { return nil }
            let (old, mine, theirs) = (baseByID[id], localByID[id], remoteByID[id])

            let result: R? =
                if mine == old { theirs }  // Only GitHub changed, or nothing did.
                else if theirs == old { mine }  // Only the device changed.
                else { mine ?? theirs }  // Both changed: the device wins, but an edit beats a deletion.

            return result ?? (canDelete ? nil : mine ?? theirs)
        }
    }
}
