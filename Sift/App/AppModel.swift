import Combine
import Foundation

@MainActor
final class AppModel: ObservableObject {
    @Published private(set) var storage: StorageSnapshot?

    let cleanup = CleanupViewModel()
    let protection = ProtectionViewModel()
    let storageOverview = StorageOverviewViewModel()
    let duplicates = DuplicatesViewModel()
    let largeFiles = LargeFilesViewModel()
    let documentVersions = DocumentVersionsViewModel()

    func refreshStorage() {
        Task {
            let snapshot = await DiskSpaceService.snapshot()
            storage = snapshot
        }
    }
}
