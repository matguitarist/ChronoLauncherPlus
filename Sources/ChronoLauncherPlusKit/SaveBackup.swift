import ArchiveKit
import Foundation

/// Zipped backups of a profile's `rom/` saves (`CT.sav`, `CT.state`), never including `.nds` ROMs.
public enum SaveBackup {
    public typealias Backup = BackupFolder.Backup

    public enum Failure: Error, Equatable, Sendable {
        case noSaves
        case notABackup
        case failed(String)
    }

    public static func savesFolder(game: URL) -> URL {
        game.appending(path: "rom", directoryHint: .isDirectory)
    }

    static func backups(in folder: URL) -> BackupFolder {
        BackupFolder(root: folder, disposal: .delete)
    }

    /// Backs up only `.sav` and `.state` files from `saves` (never `.nds` ROMs).
    @discardableResult
    public static func backup(saves: URL, into folder: URL, profileName: String, label: String? = nil, date: Date = .now) async throws(Failure) -> URL {
        let fm = FileManager.default
        let saveFiles = ((try? fm.contentsOfDirectory(at: saves, includingPropertiesForKeys: nil)) ?? []).filter {
            let ext = $0.pathExtension.lowercased()
            return ext == "sav" || ext == "state"
        }
        guard !saveFiles.isEmpty else { throw .noSaves }

        // Stage only the save files so a ROM symlink or file can never enter a backup zip.
        let staging = fm.temporaryDirectory.appending(path: "ChronoSaveBackup-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? fm.removeItem(at: staging) }
        do {
            try fm.createDirectory(at: staging, withIntermediateDirectories: true)
            for file in saveFiles {
                try fm.copyItem(at: file, to: staging.appending(path: file.lastPathComponent))
            }
            var name = ProfileName.dated(profileName, date: date)
            if let label { name += " (\(label))" }
            return try await backups(in: folder).backUp(from: staging, name: name, date: date, macMetadata: false).url
        } catch ArchiveError.nothingToBackUp {
            throw .noSaves
        } catch {
            throw .failed("\(error)")
        }
    }

    public static func list(in folder: URL) -> [Backup] {
        backups(in: folder).list()
    }

    /// Restores `.sav` / `.state` files from `zip` into `saves` without touching anything else.
    public static func restore(_ zip: URL, into saves: URL) async throws(Failure) {
        let backups = backups(in: zip.deletingLastPathComponent())
        guard let backup = try? backups.backup(at: zip) else { throw .notABackup }
        let fm = FileManager.default
        let staging = fm.temporaryDirectory.appending(path: "ChronoSaveRestore-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? fm.removeItem(at: staging) }
        do {
            try await backups.restore(backup, into: staging, accept: { isSaveFolder($0) })
            try fm.createDirectory(at: saves, withIntermediateDirectories: true)
            for item in try fm.contentsOfDirectory(at: staging, includingPropertiesForKeys: nil) {
                let ext = item.pathExtension.lowercased()
                guard ext == "sav" || ext == "state" else { continue }
                let dst = saves.appending(path: item.lastPathComponent)
                if fm.fileExists(atPath: dst.path) { try fm.removeItem(at: dst) }
                try fm.copyItem(at: item, to: dst)
            }
        } catch ArchiveError.notABackup, ArchiveError.unsafeEntry {
            throw .notABackup
        } catch {
            throw .failed("\(error)")
        }
    }

    static func isSaveFolder(_ folder: URL) -> Bool {
        let names = ((try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []).map { $0.lowercased() }
        return names.contains { $0.hasSuffix(".sav") || $0.hasSuffix(".state") }
    }
}
