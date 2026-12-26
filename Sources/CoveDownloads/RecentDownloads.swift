import Foundation

@MainActor
final class RecentDownloads {
    private var source: DispatchSourceFileSystemObject?
    private var generation = 0
    private(set) var names: [String] = []

    func observe(bookmark: Data) throws {
        revoke()
        var stale = false
        let folder = try URL(resolvingBookmarkData: bookmark,
                             options: [.withSecurityScope, .withoutUI, .withoutMounting],
                             relativeTo: nil, bookmarkDataIsStale: &stale)
        guard !stale, folder.startAccessingSecurityScopedResource() else {
            throw CocoaError(.fileReadNoPermission)
        }
        try watch(folder) { folder.stopAccessingSecurityScopedResource() }
    }

    // Only the provider and isolated directory tests supply a lease.
    func watch(_ folder: URL, release: @escaping @Sendable () -> Void) throws {
        revoke()
        let fd = open(folder.path, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
        guard fd >= 0 else { release(); throw CocoaError(.fileReadNoPermission) }
        let watcher = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: fd, eventMask: [.write, .rename, .delete, .revoke, .attrib], queue: .main)
        source = watcher
        let token = generation
        watcher.setCancelHandler { close(fd); release() }
        watcher.setEventHandler { [weak self] in
            guard let self, self.generation == token, let event = self.source?.data else { return }
            if !event.isDisjoint(with: [.rename, .delete, .revoke]) {
                self.revoke()
            } else {
                self.refresh(fd)
            }
        }
        watcher.activate()
        refresh(fd)
    }

    private func refresh(_ fd: Int32) {
        // Stay anchored to the approved directory even if its path is replaced.
        let copy = openat(fd, ".", O_RDONLY | O_DIRECTORY | O_CLOEXEC)
        guard copy >= 0 else { revoke(); return }
        guard let directory = fdopendir(copy) else { close(copy); revoke(); return }
        defer { closedir(directory) }
        var files: [(String, timespec)] = []
        while true {
            errno = 0
            guard let entry = readdir(directory) else {
                if errno != 0 { revoke(); return }
                break
            }
            let name = withUnsafeBytes(of: entry.pointee.d_name) {
                String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self)
            }
            var info = stat()
            guard !name.hasPrefix("."), fstatat(fd, name, &info, AT_SYMLINK_NOFOLLOW) == 0,
                  info.st_mode & S_IFMT == S_IFREG else { continue }
            files.append((name, info.st_mtimespec))
        }
        names = files.sorted {
            if $0.1.tv_sec != $1.1.tv_sec { return $0.1.tv_sec > $1.1.tv_sec }
            if $0.1.tv_nsec != $1.1.tv_nsec { return $0.1.tv_nsec > $1.1.tv_nsec }
            return $0.0 < $1.0
        }.prefix(10).map { $0.0 }
    }

    func revoke() {
        generation += 1
        source?.cancel()
        source = nil
        names = []
    }

    isolated deinit { revoke() }
}
