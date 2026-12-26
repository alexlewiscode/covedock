import Foundation

package enum FolderBookmark {
    package static func make(_ url: URL) throws -> Data {
        guard url.isFileURL, try url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory == true
        else { throw CocoaError(.fileReadUnsupportedScheme) }
        return try url.bookmarkData(options: [.withSecurityScope, .securityScopeAllowOnlyReadAccess],
                                    includingResourceValuesForKeys: nil, relativeTo: nil)
    }

    package static func access(_ data: Data, renew: (Data) -> Void, open: (URL) -> Bool) throws {
        var stale = false
        let url = try URL(resolvingBookmarkData: data, options: [.withSecurityScope, .withoutUI, .withoutMounting],
                          relativeTo: nil, bookmarkDataIsStale: &stale)
        guard url.startAccessingSecurityScopedResource() else { throw CocoaError(.fileReadNoPermission) }
        defer { url.stopAccessingSecurityScopedResource() }
        guard try url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory == true
        else { throw CocoaError(.fileNoSuchFile) }
        if stale { renew(try make(url)) }
        guard open(url) else { throw CocoaError(.fileReadUnknown) }
    }
}
