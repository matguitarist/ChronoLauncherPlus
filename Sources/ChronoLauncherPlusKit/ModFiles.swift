import Foundation

/// Per-profile mods under `<profile>/game/mods/<category>/`.
public enum ModFiles {
    public enum Category: String, CaseIterable, Identifiable, Sendable {
        case translation, music, sounds, cutscenes, shaders, graphics
        public var id: String { rawValue }
    }

    public struct Item: Equatable, Identifiable, Sendable {
        public var category: Category
        public var url: URL
        public var size: Int64

        public var id: String { url.path }
        public var name: String { url.lastPathComponent }

        public init(category: Category, url: URL, size: Int64) {
            self.category = category
            self.url = url
            self.size = size
        }
    }

    public static func folder(for category: Category, in gameFolder: URL) -> URL {
        gameFolder.appending(path: "mods/\(category.rawValue)", directoryHint: .isDirectory)
    }

    public static func list(in gameFolder: URL) -> [Item] {
        let fm = FileManager.default
        var items: [Item] = []
        for category in Category.allCases {
            let dir = folder(for: category, in: gameFolder)
            guard let files = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.fileSizeKey, .isDirectoryKey]) else { continue }
            for file in files.sorted(by: { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }) {
                let name = file.lastPathComponent
                if name.hasPrefix(".") || name.lowercased() == "readme.txt" { continue }
                let values = try? file.resourceValues(forKeys: [.fileSizeKey])
                items.append(Item(category: category, url: file, size: Int64(values?.fileSize ?? 0)))
            }
        }
        return items
    }

    public static func add(_ source: URL, to category: Category, in gameFolder: URL) throws -> URL {
        let fm = FileManager.default
        let dir = folder(for: category, in: gameFolder)
        try fm.createDirectory(at: dir, withIntermediateDirectories: true)
        let dst = dir.appending(path: source.lastPathComponent)
        // Copied beside it and swapped in one step, so a copy that fails keeps the mod that was there; never remove
        // it first. The dot names keep the copy and the old mod out of the list and away from the game.
        let incoming = dir.appending(path: ".\(source.lastPathComponent).incoming-\(UUID().uuidString)")
        do {
            try fm.copyItem(at: source, to: incoming)
            if fm.fileExists(atPath: dst.path) {
                let old = dir.appending(path: ".\(source.lastPathComponent).old")
                try? fm.removeItem(at: old)
                _ = try fm.replaceItemAt(dst, withItemAt: incoming, backupItemName: old.lastPathComponent, options: .withoutDeletingBackupItem)
                try? fm.removeItem(at: old)
            } else {
                try fm.moveItem(at: incoming, to: dst)
            }
        } catch {
            try? fm.removeItem(at: incoming)
            throw error
        }
        return dst
    }

    public static func remove(_ item: Item) throws {
        try FileManager.default.removeItem(at: item.url)
    }
}
