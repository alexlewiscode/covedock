import Foundation

@MainActor
final class LocalSearch {
    private var task: Task<Void, Never>?
    private var query: NSMetadataQuery?
    private var generation = 0
    private(set) var results: [URL] = []

    func cancel() {
        generation += 1
        task?.cancel()
        task = nil
        query?.stop()
        query = nil
        results = []
    }

    func search(_ input: String, in folder: URL) {
        cancel()
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard folder.isFileURL, (2...100).contains(text.count) else { return }
        let ticket = generation
        task = Task { [weak self] in
            do {
                try await Task.sleep(for: .milliseconds(150))
                guard let request = self?.start(text, folder, ticket) else { return }
                for _ in 0..<40 {
                    try await Task.sleep(for: .milliseconds(50))
                    if !request.isGathering || request.resultCount >= 20 { break }
                }
                self?.finish(request, ticket)
            } catch { return }
        }
    }

    private func start(_ text: String, _ folder: URL, _ ticket: Int) -> NSMetadataQuery? {
        guard ticket == generation else { return nil }
        let request = NSMetadataQuery()
        request.searchScopes = [folder]
        request.predicate = NSPredicate(format: "%K CONTAINS[cd] %@", NSMetadataItemFSNameKey, text)
        guard request.start() else { return nil }
        query = request
        return request
    }

    private func finish(_ request: NSMetadataQuery, _ ticket: Int) {
        guard ticket == generation, query === request else { return }
        request.stop()
        query = nil
        results = (0..<min(request.resultCount, 20)).compactMap {
            let item = request.result(at: $0) as? NSMetadataItem
            guard let path = item?.value(forAttribute: NSMetadataItemPathKey) as? String else { return nil }
            return URL(fileURLWithPath: path)
        }
    }

    isolated deinit { cancel() }
}
