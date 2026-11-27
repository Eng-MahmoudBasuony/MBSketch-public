#if os(macOS)
import Foundation

struct ExportFileCopyResult {
    let destination: URL
    let cleanupError: Error?
}

struct ExportFileCopyFailure: Error {
    let operation: Error
    let cleanupError: Error?
}

/// File-backed replacement of one Powerbox-selected document. Foundation's
/// replacement directory avoids requiring write access to its whole parent.
/// The caller retains the selected URL's security-scope lease through this call.
enum ExportFileCopy {
    static func copy(
        source: URL,
        destination: URL,
        files: FileManager = .default
    ) throws -> ExportFileCopyResult {
        let source = source.resolvingSymlinksInPath().standardizedFileURL
        let owned = source.deletingLastPathComponent()
        func validate(_ target: URL) throws {
            // A new destination has no final inode yet. Resolve its existing
            // parent independently so a symlinked directory cannot bypass the
            // owned-session guard when resolving the full new path does not.
            let resolved = target.resolvingSymlinksInPath().standardizedFileURL
            let parentResolved = target.deletingLastPathComponent()
                .resolvingSymlinksInPath().appendingPathComponent(target.lastPathComponent)
                .standardizedFileURL
            let prefix = owned.path.hasSuffix("/") ? owned.path : owned.path + "/"
            guard [resolved, parentResolved].allSatisfy({
                $0.path != owned.path && !$0.path.hasPrefix(prefix)
            }) else {
                throw NSError(domain: "MBSketch.ExportFile", code: 1, userInfo: [
                    NSLocalizedDescriptionKey: "Choose a destination outside the temporary export."
                ])
            }
        }
        try validate(destination)
        guard (try? source.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true else {
            throw NSError(domain: "MBSketch.ExportFile", code: 2, userInfo: [
                NSLocalizedDescriptionKey: "The temporary export file is unavailable."
            ])
        }
        var coordinationError: NSError?
        var operationError: Error?
        var replacement: URL?
        var committed: URL?
        NSFileCoordinator().coordinate(
            writingItemAt: destination, options: .forReplacing, error: &coordinationError
        ) { target in
            do {
                try validate(target)
                var isDirectory: ObjCBool = false
                let existing = files.fileExists(atPath: target.path, isDirectory: &isDirectory)
                guard !isDirectory.boolValue else {
                    throw NSError(domain: "MBSketch.ExportFile", code: 3, userInfo: [
                        NSLocalizedDescriptionKey: "Choose a file destination for the export."
                    ])
                }
                let directory = try files.url(
                    for: .itemReplacementDirectory, in: .userDomainMask,
                    appropriateFor: target, create: true
                )
                replacement = directory
                let staged = directory.appendingPathComponent("encoded-export")
                try files.copyItem(at: source, to: staged)
                // The previous destination is untouched until the staged copy
                // is complete. Replacement preserves its existing metadata.
                if existing {
                    _ = try files.replaceItemAt(target, withItemAt: staged)
                } else {
                    try files.moveItem(at: staged, to: target)
                }
                committed = target
            } catch { operationError = error }
        }
        var cleanupError: Error?
        if let replacement {
            do { try files.removeItem(at: replacement) }
            catch { cleanupError = error }
        }
        if let committed {
            // A saved destination stays successful even if retiring its native
            // replacement directory encounters a separate filesystem failure.
            return ExportFileCopyResult(destination: committed, cleanupError: cleanupError ?? coordinationError)
        }
        throw ExportFileCopyFailure(
            operation: operationError ?? coordinationError ?? NSError(domain: "MBSketch.ExportFile", code: 4),
            cleanupError: cleanupError
        )
    }
}
#endif
