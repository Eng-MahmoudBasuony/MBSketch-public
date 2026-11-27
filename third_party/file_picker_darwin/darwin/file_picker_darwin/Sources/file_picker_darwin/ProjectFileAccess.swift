#if os(macOS)
import Foundation

/// Kept separate from Flutter so the actual file replacement is regression tested.
enum ProjectFileAccess {
    static let bookmarkKey = "mbsketch.projectFileBookmarks.v1"
    static func remember(_ url: URL) throws {
        let data = try url.bookmarkData(options: .withSecurityScope, includingResourceValuesForKeys: nil, relativeTo: nil)
        var bookmarks = UserDefaults.standard.dictionary(forKey: bookmarkKey) ?? [:]
        bookmarks[url.path] = data
        UserDefaults.standard.set(bookmarks, forKey: bookmarkKey)
    }

    static func resolve(_ path: String) -> URL {
        guard let data = UserDefaults.standard.dictionary(forKey: bookmarkKey)?[path] as? Data else {
            return URL(fileURLWithPath: path)
        }
        var stale = false
        guard let url = try? URL(resolvingBookmarkData: data, options: [.withSecurityScope, .withoutUI], relativeTo: nil, bookmarkDataIsStale: &stale) else {
            return URL(fileURLWithPath: path)
        }
        return url
    }

    static func update(_ url: URL, expected: String, contents: String) throws {
        var coordinationError: NSError?
        var writeError: Error?
        NSFileCoordinator().coordinate(writingItemAt: url, options: .forReplacing, error: &coordinationError) { target in
            do {
                guard try String(contentsOf: target, encoding: .utf8) == expected else {
                    throw NSError(domain: "MBSketch.ProjectFile", code: 1, userInfo: [NSLocalizedDescriptionKey: "Project file changed outside MBSketch. Reopen it or save a new copy."])
                }
                // Foundation supports atomic replacement of sandbox-selected
                // documents without requiring access to the entire parent folder.
                try Data(contents.utf8).write(to: target, options: .atomic)
            } catch { writeError = error }
        }
        if let error = coordinationError ?? (writeError as NSError?) { throw error }
    }
}
#endif
