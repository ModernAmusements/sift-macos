import CoreGraphics
import CryptoKit
import Foundation
import ImageIO
import UniformTypeIdentifiers
import Vision

enum DuplicateMode: String, CaseIterable, Identifiable, Sendable {
    case exact
    case similar
    var id: String { rawValue }
    var title: String { self == .exact ? "Exakte Kopien" : "Ähnliche Bilder" }
}

struct DuplicateScanResult: Sendable {
    let groups: [DuplicateGroup]
    let candidateCount: Int
    let wasTruncated: Bool
}

enum DuplicateScanActivity: Equatable, Sendable {
    case listing
    case hashing(done: Int, total: Int)
    case analyzingImages(done: Int, total: Int)
    case comparing(done: Int, total: Int)
    case finishing

    var title: String {
        switch self {
        case .listing: "Ordner wird gelesen …"
        case .hashing(let done, let total): "Inhalte werden verglichen · \(done.formatted()) von \(total.formatted())"
        case .analyzingImages(let done, let total): "Bildmerkmale werden berechnet · \(done.formatted()) von \(total.formatted())"
        case .comparing(let done, let total): "Bilder werden verglichen · \(done.formatted()) von \(total.formatted())"
        case .finishing: "Ergebnisse werden sortiert …"
        }
    }
}

actor DuplicateScanner {
    static let exactCandidateLimit = 50_000

    private struct ExactScanLimitReached: Error {}

    func scan(
        root: URL,
        mode: DuplicateMode,
        candidateLimit: Int = DuplicateScanner.exactCandidateLimit,
        onActivity: (@Sendable (DuplicateScanActivity) -> Void)? = nil
    ) async throws -> DuplicateScanResult {
        switch mode {
        case .exact: try await exactDuplicates(root: root, candidateLimit: candidateLimit, onActivity: onActivity)
        case .similar: try await similarImages(root: root, onActivity: onActivity)
        }
    }

    private func exactDuplicates(
        root: URL,
        candidateLimit: Int,
        onActivity: (@Sendable (DuplicateScanActivity) -> Void)?
    ) async throws -> DuplicateScanResult {
        onActivity?(.listing)
        let limit = max(1, candidateLimit)
        var bySize: [Int64: [FileEntry]] = [:]
        var count = 0
        var wasTruncated = false
        do {
            try FileSystem.files(at: root) { url in
                guard let entry = FileSystem.entry(for: url), entry.sizeBytes > 0 else { return }
                if count >= limit { throw ExactScanLimitReached() }
                bySize[entry.sizeBytes, default: []].append(entry)
                count += 1
            }
        } catch is ExactScanLimitReached {
            wasTruncated = true
        }
        try Task.checkCancellation()

        let candidateGroups = bySize.values.filter { $0.count > 1 }
        let totalToHash = candidateGroups.reduce(0) { $0 + $1.count }
        var hashed = 0
        var groups: [DuplicateGroup] = []
        for candidates in candidateGroups {
            var byHash: [String: [FileEntry]] = [:]
            for entry in candidates {
                try Task.checkCancellation()
                guard let digest = try sha256(of: entry.url) else { continue }
                byHash[digest, default: []].append(entry)
                hashed += 1
                if hashed.isMultiple(of: 50) || hashed == totalToHash {
                    onActivity?(.hashing(done: hashed, total: totalToHash))
                }
            }
            for (hash, files) in byHash where files.count > 1 {
                groups.append(DuplicateGroup(id: hash, files: files.sorted {
                    $0.modifiedAt < $1.modifiedAt || ($0.modifiedAt == $1.modifiedAt && $0.url.path < $1.url.path)
                }))
            }
        }
        onActivity?(.finishing)
        return DuplicateScanResult(
            groups: groups.sorted { $0.redundantBytes > $1.redundantBytes },
            candidateCount: count,
            wasTruncated: wasTruncated
        )
    }

    private func similarImages(
        root: URL,
        onActivity: (@Sendable (DuplicateScanActivity) -> Void)?
    ) async throws -> DuplicateScanResult {
        onActivity?(.listing)
        let imageTypes: Set<String> = ["jpg", "jpeg", "png", "heic", "heif", "tif", "tiff", "bmp", "gif", "webp"]
        var entries: [FileEntry] = []
        var total = 0
        try FileSystem.files(at: root) { url in
            guard imageTypes.contains(url.pathExtension.lowercased()),
                  let entry = FileSystem.entry(for: url), entry.sizeBytes > 16_384 else { return }
            total += 1
            if entries.count < 400 { entries.append(entry) }
        }
        try Task.checkCancellation()

        var prints: [(entry: FileEntry, print: VNFeaturePrintObservation)] = []
        for (index, entry) in entries.enumerated() {
            try Task.checkCancellation()
            if index.isMultiple(of: 10) || index == entries.count - 1 {
                onActivity?(.analyzingImages(done: index + 1, total: entries.count))
            }
            guard let image = thumbnail(for: entry.url),
                  let observation = featurePrint(for: image) else { continue }
            prints.append((entry, observation))
        }

        var parents = Array(prints.indices)
        func componentRoot(of index: Int) -> Int {
            var current = index
            while parents[current] != current {
                current = parents[current]
            }
            return current
        }
        func join(_ lhs: Int, _ rhs: Int) {
            let a = componentRoot(of: lhs)
            let b = componentRoot(of: rhs)
            if a != b { parents[b] = a }
        }

        if prints.count > 1 {
            let totalPairs = prints.count * (prints.count - 1) / 2
            var compared = 0
            for lhs in 0..<(prints.count - 1) {
                try Task.checkCancellation()
                for rhs in (lhs + 1)..<prints.count {
                    compared += 1
                    if compared.isMultiple(of: 1_000) {
                        onActivity?(.comparing(done: compared, total: totalPairs))
                    }
                    guard Calendar.current.isDate(prints[lhs].entry.modifiedAt, inSameDayAs: prints[rhs].entry.modifiedAt) else { continue }
                    var distance = Float(0)
                    try prints[lhs].print.computeDistance(&distance, to: prints[rhs].print)
                    if distance < 8 { join(lhs, rhs) }
                }
            }
            onActivity?(.comparing(done: totalPairs, total: totalPairs))
        }

        var grouped: [Int: [FileEntry]] = [:]
        for index in prints.indices {
            grouped[componentRoot(of: index), default: []].append(prints[index].entry)
        }
        let groups = grouped.values.filter { $0.count > 1 }.map { files in
            let sorted = files.sorted { $0.modifiedAt < $1.modifiedAt }
            return DuplicateGroup(id: "similar-" + (sorted.first?.id ?? UUID().uuidString), files: sorted)
        }.sorted { $0.redundantBytes > $1.redundantBytes }
        onActivity?(.finishing)
        return DuplicateScanResult(groups: groups, candidateCount: total, wasTruncated: total > entries.count)
    }

    private func sha256(of url: URL) throws -> String? {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }
        var hash = SHA256()
        while true {
            try Task.checkCancellation()
            let data = try handle.read(upToCount: 1024 * 1024) ?? Data()
            if data.isEmpty { break }
            hash.update(data: data)
        }
        return hash.finalize().map { String(format: "%02x", $0) }.joined()
    }

    private func thumbnail(for url: URL) -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 256,
            kCGImageSourceShouldCacheImmediately: true
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }

    private func featurePrint(for image: CGImage) -> VNFeaturePrintObservation? {
        let request = VNGenerateImageFeaturePrintRequest()
        let handler = VNImageRequestHandler(cgImage: image, options: [:])
        do {
            try handler.perform([request])
            return request.results?.first as? VNFeaturePrintObservation
        } catch {
            return nil
        }
    }
}
