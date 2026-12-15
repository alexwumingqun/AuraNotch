import Foundation
import AppKit

public enum ImageConvertFormat: String, CaseIterable, Identifiable, Sendable {
    case jpegCompressed = "JPEG (高压缩比 75%)"
    case pngLossless = "PNG (无损透明)"
    case tiffArchive = "TIFF (印刷归档)"

    public var id: String { rawValue }

    public var fileExtension: String {
        switch self {
        case .jpegCompressed: return "jpg"
        case .pngLossless: return "png"
        case .tiffArchive: return "tiff"
        }
    }
}

public struct FileShelfService: Sendable {
    public init() {}

    public static func makeShelfItem(from url: URL) -> FileShelfItem? {
        let fm = FileManager.default
        let path = url.path
        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: path, isDirectory: &isDir) else { return nil }

        let isDirectory = isDir.boolValue && !path.lowercased().hasSuffix(".app")
        let size: Int64
        if isDir.boolValue {
            size = computeDirectorySize(at: url, maxEntries: 500)
        } else {
            let attrs = try? fm.attributesOfItem(atPath: path)
            size = (attrs?[.size] as? NSNumber)?.int64Value ?? 0
        }

        let ext: String
        if isDirectory {
            ext = "folder"
        } else if url.pathExtension.isEmpty {
            ext = "file"
        } else {
            ext = url.pathExtension.lowercased()
        }

        return FileShelfItem(
            filePath: path,
            fileName: url.lastPathComponent,
            fileExtension: ext,
            fileSizeBytes: size,
            isDirectory: isDirectory
        )
    }

    private static func computeDirectorySize(at directoryURL: URL, maxEntries: Int) -> Int64 {
        let fm = FileManager.default
        guard let enumerator = fm.enumerator(
            at: directoryURL,
            includingPropertiesForKeys: [.fileSizeKey, .isRegularFileKey],
            options: [.skipsHiddenFiles]
        ) else {
            return 0
        }
        var total: Int64 = 0
        var count = 0
        for case let fileURL as URL in enumerator {
            if let values = try? fileURL.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey]),
               values.isRegularFile == true,
               let fileSize = values.fileSize {
                total += Int64(fileSize)
            }
            count += 1
            if count >= maxEntries { break }
        }
        return total
    }

    /// Converts an image file in the File Shelf to a target format/compression and returns the newly created `FileShelfItem`.
    public static func convertImageItem(_ item: FileShelfItem, to format: ImageConvertFormat, outputDirectory: URL? = nil) -> FileShelfItem? {
        guard !item.isDirectory else { return nil }
        let sourceURL = URL(fileURLWithPath: item.filePath)
        guard let image = NSImage(contentsOf: sourceURL),
              let tiffData = image.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiffData) else {
            return nil
        }

        let outData: Data?
        switch format {
        case .jpegCompressed:
            outData = bitmap.representation(using: .jpeg, properties: [.compressionFactor: 0.75])
        case .pngLossless:
            outData = bitmap.representation(using: .png, properties: [:])
        case .tiffArchive:
            outData = bitmap.representation(using: .tiff, properties: [:])
        }

        guard let validData = outData else { return nil }

        let targetDir = outputDirectory ?? FileManager.default.temporaryDirectory.appendingPathComponent("AuraNotchShelfConverted", isDirectory: true)
        try? FileManager.default.createDirectory(at: targetDir, withIntermediateDirectories: true)

        let baseName = sourceURL.deletingPathExtension().lastPathComponent
        var destURL = targetDir.appendingPathComponent("\(baseName)_auranotch.\(format.fileExtension)")
        if FileManager.default.fileExists(atPath: destURL.path) {
            var suffix = 2
            while FileManager.default.fileExists(atPath: destURL.path) {
                destURL = targetDir.appendingPathComponent("\(baseName)_auranotch_\(suffix).\(format.fileExtension)")
                suffix += 1
            }
        }
        do {
            try validData.write(to: destURL, options: .atomic)
            return makeShelfItem(from: destURL)
        } catch {
            return nil
        }
    }

    /// Compresses multiple shelf items into a single `.zip` archive using macOS native `/usr/bin/ditto`.
    /// Preserves all files even when multiple items from different folders share the same filename.
    public static func compressItemsToZip(_ items: [FileShelfItem], outputDirectory: URL? = nil) -> FileShelfItem? {
        let validItems = items.filter { FileManager.default.fileExists(atPath: $0.filePath) }
        guard !validItems.isEmpty else { return nil }

        let fm = FileManager.default
        let stagingDir = fm.temporaryDirectory.appendingPathComponent("AuraNotchZipStaging_\(UUID().uuidString.prefix(8))", isDirectory: true)
        let targetDir = outputDirectory ?? fm.temporaryDirectory.appendingPathComponent("AuraNotchShelfArchives", isDirectory: true)

        do {
            try fm.createDirectory(at: stagingDir, withIntermediateDirectories: true)
            try fm.createDirectory(at: targetDir, withIntermediateDirectories: true)

            var usedNames = Set<String>()
            for item in validItems {
                let srcURL = URL(fileURLWithPath: item.filePath)
                let candidateName = uniqueStagingFileName(for: srcURL, usedNames: &usedNames)
                let dstURL = stagingDir.appendingPathComponent(candidateName)
                try fm.copyItem(at: srcURL, to: dstURL)
            }

            let timestamp = Int(Date().timeIntervalSince1970)
            let zipURL = targetDir.appendingPathComponent("AuraNotch_暂存归档_\(timestamp)_\(UUID().uuidString.prefix(4)).zip")

            var archiveSuccess = false
            let coordinator = NSFileCoordinator()
            var coordError: NSError?
            coordinator.coordinate(readingItemAt: stagingDir, options: .forUploading, error: &coordError) { tempZip in
                do {
                    if fm.fileExists(atPath: zipURL.path) {
                        try fm.removeItem(at: zipURL)
                    }
                    try fm.copyItem(at: tempZip, to: zipURL)
                    archiveSuccess = true
                } catch {
                    archiveSuccess = false
                }
            }

            if !archiveSuccess {
                let proc = Process()
                proc.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
                proc.arguments = ["-c", "-k", "--sequesterRsrc", stagingDir.path, zipURL.path]
                do {
                    try proc.run()
                    proc.waitUntilExit()
                    archiveSuccess = (proc.terminationStatus == 0)
                } catch {
                    archiveSuccess = false
                }
            }

            try? fm.removeItem(at: stagingDir)

            if archiveSuccess && fm.fileExists(atPath: zipURL.path) {
                return makeShelfItem(from: zipURL)
            }
        } catch {
            try? fm.removeItem(at: stagingDir)
        }
        return nil
    }

    private static func uniqueStagingFileName(for url: URL, usedNames: inout Set<String>) -> String {
        let rawName = url.lastPathComponent
        if !usedNames.contains(rawName) {
            usedNames.insert(rawName)
            return rawName
        }
        let ext = url.pathExtension
        let stem = url.deletingPathExtension().lastPathComponent
        var counter = 2
        while true {
            let candidate = ext.isEmpty ? "\(stem)_\(counter)" : "\(stem)_\(counter).\(ext)"
            if !usedNames.contains(candidate) {
                usedNames.insert(candidate)
                return candidate
            }
            counter += 1
        }
    }
}
