import DownloadKit
import Foundation

/// RetroArch GLSL shader pack (`libretro/glsl-shaders`) downloaded on demand from GitHub and installed into
/// Egg of Time's `mods/shaders/glsl/` folder, plus scanning of any user-added GLSL or Slang shaders.
public struct RetroArchFilter: Equatable, Hashable, Sendable, Identifiable {
    public struct File: Equatable, Hashable, Sendable {
        public var path: String
        public var sha256: String
        public var size: Int
    }

    /// One selectable shader found inside `<game>/mods/shaders/{glsl,slang}/`.
    public struct Installed: Equatable, Hashable, Sendable, Identifiable {
        /// Key written to `eggoftime.ini`, e.g. `glsl/crt/crt-lottes.glslp` or `slang/crt/crt-geom.slangp`.
        public var key: String
        /// Friendly display label.
        public var label: String
        public var isSlang: Bool

        public var id: String { key }

        public init(key: String, label: String, isSlang: Bool) {
            self.key = key
            self.label = label
            self.isSlang = isSlang
        }
    }

    public var id: String
    public var name: String
    public var preset: String
    public var files: [File]

    public static var allFiles: [File] {
        var seen = Set<String>()
        return all.flatMap(\.files).filter { seen.insert($0.path).inserted }
    }

    /// Key written to `eggoftime.ini`'s `shader = ...` line (relative to `mods/shaders/`).
    public var shaderKey: String { "glsl/\(preset)" }

    public static func named(_ id: String) -> RetroArchFilter? { all.first { $0.id == id } }

    public enum Failure: Error, Equatable, Sendable {
        case offline
        case github(Int)
        case damaged(String)
        case failed(String)
    }

    public static func url(of file: File) -> URL {
        URL(string: "https://raw.githubusercontent.com/libretro/glsl-shaders/\(commit)/\(file.path)")!
    }

    public static func isDownloaded(in cache: URL) -> Bool {
        allFiles.allSatisfy { isValid($0, in: cache) }
    }

    public static func isInstalled(in gameFolder: URL) -> Bool {
        let glslDir = gameFolder.appending(path: "mods/shaders/glsl", directoryHint: .isDirectory)
        return allFiles.allSatisfy { isValid($0, in: glslDir) }
    }

    static func isValid(_ file: File, in root: URL) -> Bool {
        guard let data = try? Data(contentsOf: root.appending(path: file.path)), data.count == file.size else { return false }
        return SHA256Hex.of(data) == file.sha256
    }

    /// Downloads any missing files into `cache`, verifying each against its pinned SHA-256.
    public static func download(into cache: URL, session: URLSession = .shared,
                                progress: @Sendable (Double) -> Void = { _ in }) async throws(Failure) {
        let files = allFiles
        let options = DownloadOptions(session: session, userAgent: "ChronoLauncherPlus", retry: .none)
        for (index, file) in files.enumerated() {
            progress(Double(index) / Double(files.count))
            if isValid(file, in: cache) { continue }
            do {
                try await Download.file(url(of: file), to: cache.appending(path: file.path), sha256: file.sha256, options: options)
            } catch let error as DownloadError where error.status != nil {
                throw .github(error.status ?? 0)
            } catch DownloadError.badResponse {
                throw .github(0)
            } catch DownloadError.checksumMismatch {
                throw .damaged(file.path)
            } catch is URLError, is CancellationError {
                throw .offline
            } catch {
                throw .failed(error.localizedDescription)
            }
        }
        progress(1)
    }

    /// Copies the downloaded RetroArch GLSL shaders into `<game>/mods/shaders/glsl/`.
    @discardableResult
    public static func install(from cache: URL, into gameFolder: URL) throws -> [String] {
        guard isDownloaded(in: cache) else { return [] }
        let target = gameFolder.appending(path: "mods/shaders/glsl", directoryHint: .isDirectory)
        var written: [String] = []
        for file in allFiles {
            let data = try Data(contentsOf: cache.appending(path: file.path))
            let to = target.appending(path: file.path)
            if (try? Data(contentsOf: to)) == data { continue }
            try FileManager.default.createDirectory(at: to.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.write(to: to, options: .atomic)
            written.append(file.path)
        }
        return written
    }

    /// Removes only the catalog's downloaded files from `<game>/mods/shaders/glsl/`, keeping user-added shaders.
    public static func uninstall(from gameFolder: URL) {
        let fm = FileManager.default
        let target = gameFolder.appending(path: "mods/shaders/glsl", directoryHint: .isDirectory)
        for file in allFiles {
            try? fm.removeItem(at: target.appending(path: file.path))
        }
    }

    /// Lists all shaders Egg of Time will discover in `<game>/mods/shaders/{glsl,slang}/`.
    public static func installedShaders(in gameFolder: URL) -> [Installed] {
        let fm = FileManager.default
        let base = gameFolder.appending(path: "mods/shaders", directoryHint: .isDirectory)
        var results: [Installed] = []
        let knownLabels = Dictionary(uniqueKeysWithValues: all.map { ($0.shaderKey.lowercased(), $0.name) })

        for (sub, isSlang) in [("glsl", false), ("slang", true)] {
            let root = base.appending(path: sub, directoryHint: .isDirectory)
            guard fm.fileExists(atPath: root.path) else { continue }
            let presetExt = isSlang ? "slangp" : "glslp"
            let singleExt = isSlang ? "slang" : "glsl"
            let rootPath = root.standardizedFileURL.path
            guard let enumerator = fm.enumerator(at: root, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles]) else { continue }
            for case let url as URL in enumerator {
                let isDir = (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
                if isDir { continue }
                let ext = url.pathExtension.lowercased()
                let rel = url.standardizedFileURL.path.replacingOccurrences(of: rootPath + "/", with: "")
                let depth = rel.split(separator: "/").count - 1
                guard ext == presetExt || (depth == 0 && ext == singleExt) else { continue }
                let key = "\(sub)/\(rel)"
                let baseName = url.deletingPathExtension().lastPathComponent
                let label = knownLabels[key.lowercased()] ?? baseName
                results.append(Installed(key: key, label: label, isSlang: isSlang))
            }
        }
        return results.sorted { $0.label.localizedStandardCompare($1.label) == .orderedAscending }
    }
}
