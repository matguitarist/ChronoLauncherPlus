import Foundation

/// Finds and imports Nintendo DS emulator saves (`.sav`, `.srm`, or DeSmuME `.dsv`) into a profile's `rom/CT.sav`.
public enum SaveImport {
    /// Chrono Trigger DS uses 64 KiB (512 Kbit) EEPROM/Flash save memory.
    public static let size = 65_536
    /// DeSmuME `.dsv` files append a 122-byte footer after the raw save bytes.
    static let desmumeFooterMarker = Data("|-DESMUME SAVE-|".utf8)

    public struct Found: Equatable, Identifiable, Sendable {
        public var url: URL
        public var source: String
        public var modified: Date?

        public var id: String { url.path }

        public init(url: URL, source: String, modified: Date? = nil) {
            self.url = url
            self.source = source
            self.modified = modified
        }
    }

    public enum Problem: Error, Equatable, Sendable {
        case unreadable
        case wrongSize(Int)
        case empty
        case failed(String)
    }

    /// Standard emulator save folders on macOS for Nintendo DS.
    public static func standardRoots(home: URL = FileManager.default.homeDirectoryForCurrentUser) -> [(String, URL)] {
        [
            ("Emulation", home.appending(path: "Emulation/Saves/nds", directoryHint: .isDirectory)),
            ("melonDS", home.appending(path: "Library/Application Support/melonDS", directoryHint: .isDirectory)),
            ("OpenEmu", home.appending(path: "Library/Application Support/OpenEmu/DeSmuME/Battery Saves", directoryHint: .isDirectory)),
            ("RetroArch", home.appending(path: "Library/Application Support/RetroArch/saves", directoryHint: .isDirectory)),
            ("Egg of Time", home.appending(path: "Library/Application Support/EggOfTime/rom", directoryHint: .isDirectory)),
        ]
    }

    public static func discover(in roots: [(String, URL)] = standardRoots()) -> [Found] {
        let fm = FileManager.default
        let exts = Set(["sav", "srm", "dsv"])
        var results: [Found] = []
        var seen = Set<String>()
        for (source, root) in roots where fm.fileExists(atPath: root.path) {
            guard let items = try? fm.contentsOfDirectory(at: root, includingPropertiesForKeys: [.contentModificationDateKey, .fileSizeKey]) else { continue }
            for item in items where exts.contains(item.pathExtension.lowercased()) {
                let lower = item.deletingPathExtension().lastPathComponent.lowercased()
                let matchesName = lower == "ct" || lower.contains("chrono")
                guard matchesName else { continue }
                guard (try? normalize(data: Data(contentsOf: item))) != nil else { continue }
                if seen.insert(item.path).inserted {
                    let mod = (try? item.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
                    results.append(Found(url: item, source: source, modified: mod))
                }
            }
        }
        return results.sorted { ($0.modified ?? .distantPast) > ($1.modified ?? .distantPast) }
    }

    /// Validates and normalizes raw `.sav`/`.srm` or DeSmuME `.dsv` bytes to a 64 KiB raw save.
    public static func normalize(data: Data) throws(Problem) -> Data {
        var raw = data
        if raw.count > size, let range = raw.range(of: desmumeFooterMarker), range.lowerBound >= size {
            raw = raw.prefix(size)
        }
        guard raw.count == size else { throw .wrongSize(data.count) }
        guard raw.contains(where: { $0 != 0x00 && $0 != 0xFF }) else { throw .empty }
        return Data(raw)
    }

    /// Copies a validated save into `<game>/rom/CT.sav`.
    public static func importSave(from source: URL, into gameFolder: URL) throws(Problem) {
        let data: Data
        do { data = try Data(contentsOf: source) } catch { throw .unreadable }
        let normalized = try normalize(data: data)
        let target = gameFolder.appending(path: "rom/\(Game.saveFileName)")
        do {
            try FileManager.default.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
            try normalized.write(to: target, options: .atomic)
        } catch {
            throw .failed("\(error)")
        }
    }
}
