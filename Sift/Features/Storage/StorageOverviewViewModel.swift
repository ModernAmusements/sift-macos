import Combine
import Foundation

@MainActor
final class StorageOverviewViewModel: ObservableObject {
    @Published private(set) var report: StorageOverviewReport?
    @Published private(set) var isAnalyzing = false
    @Published private(set) var activity: StorageAnalysisProgress?
    @Published private(set) var startedAt: Date?
    @Published var errorMessage: String?

    private let service = StorageOverviewService()
    private var task: Task<Void, Never>?
    private var activeScanID: UUID?

    var visibleMeasurements: [StorageMeasurement] {
        report?.measurements.filter { $0.bytes > 0 } ?? []
    }

    func analyzeIfNeeded() {
        guard report == nil, !isAnalyzing else { return }
        analyze()
    }

    func analyze() {
        guard !isAnalyzing else { return }
        isAnalyzing = true
        errorMessage = nil
        activity = nil
        startedAt = Date()

        let scanID = UUID()
        activeScanID = scanID

        task = Task {
            do {
                let report = try await service.analyze { [weak self] progress in
                    Task { @MainActor [weak self] in
                        guard let self, self.isAnalyzing, self.activeScanID == scanID else { return }
                        self.activity = progress
                    }
                }
                guard !Task.isCancelled, activeScanID == scanID else { return }
                self.report = report
            } catch is CancellationError {
                // Keep the last complete overview.
            } catch {
                if activeScanID == scanID {
                    errorMessage = error.localizedDescription
                }
            }

            if activeScanID == scanID {
                isAnalyzing = false
                activity = nil
                startedAt = nil
                activeScanID = nil
                task = nil
            }
        }
    }

    func cancel() {
        task?.cancel()
        task = nil
        activeScanID = nil
        isAnalyzing = false
        activity = nil
        startedAt = nil
    }
}
