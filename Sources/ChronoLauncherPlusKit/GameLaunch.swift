import ArchiveKit
import Foundation

/// Prepares a profile to run Egg of Time without leaving a permanent copy of the player's ROM behind.
///
/// Egg of Time checks `strcmp(rt_rom.path, "<data_dir>/rom/CT.nds") == 0`; when equal, it reads
/// the ROM directly without copying 128 MiB. We point `<profile>/game/rom/CT.nds` via a symlink to:
/// - the player's `.nds` in place (for plain `.nds`), or
/// - a private temp folder (mode 700) unpacked for this session (for `.zip` / `.7z`).
/// On exit, `cleanup()` removes the symlink and temp folder while keeping `CT.sav` and `CT.state`.
public enum GameLaunch {
    public struct Prepared: Sendable {
        public var executable: URL
        public var arguments: [String]
        public var workingDirectory: URL
        public var romSymlink: URL
        public var tempFolder: URL?

        public func cleanup() {
            let fm = FileManager.default
            if fm.fileExists(atPath: romSymlink.path) || ((try? fm.attributesOfItem(atPath: romSymlink.path)[.type] as? FileAttributeType) == .typeSymbolicLink) {
                try? fm.removeItem(at: romSymlink)
            }
            if let tempFolder {
                try? fm.removeItem(at: tempFolder)
            }
        }
    }

    public enum Problem: Error, Equatable, Sendable {
        case missingExecutable
        case romMissing
        case unpackFailed(String)
    }

    public static func prepare(
        profileGameFolder: URL,
        rom: ROMCheck.ROM,
        runROMRoot: URL,
        retroAchievements: (username: String, token: String)? = nil
    ) async throws(Problem) -> Prepared {
        let fm = FileManager.default
        let executable = profileGameFolder.appending(path: Game.executableName)
        guard fm.isExecutableFile(atPath: executable.path) else { throw .missingExecutable }
        guard fm.fileExists(atPath: rom.url.path) else { throw .romMissing }

        let targetROM: URL
        var tempFolder: URL?
        switch rom.kind {
        case .file:
            targetROM = rom.url
        case .zip, .sevenZip:
            let dir = runROMRoot.appending(path: UUID().uuidString, directoryHint: .isDirectory)
            do {
                try fm.createDirectory(at: dir, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
                let data = try await ROMCheck.readMember(rom.member, in: rom.url, kind: rom.kind)
                let unpacked = dir.appending(path: Game.romFileName)
                try data.write(to: unpacked, options: .atomic)
                targetROM = unpacked
                tempFolder = dir
            } catch {
                try? fm.removeItem(at: dir)
                throw .unpackFailed("\(error)")
            }
        }

        let romDir = profileGameFolder.appending(path: "rom", directoryHint: .isDirectory)
        let romSymlink = romDir.appending(path: Game.romFileName)
        do {
            try fm.createDirectory(at: romDir, withIntermediateDirectories: true)
            if fm.fileExists(atPath: romSymlink.path) || ((try? fm.attributesOfItem(atPath: romSymlink.path)[.type] as? FileAttributeType) == .typeSymbolicLink) {
                try fm.removeItem(at: romSymlink)
            }
            try fm.createSymbolicLink(at: romSymlink, withDestinationURL: targetROM)
        } catch {
            if let tempFolder { try? fm.removeItem(at: tempFolder) }
            throw .unpackFailed("\(error)")
        }

        // Sync RetroAchievements login token into `retroachievements.ini` so Egg of Time earns achievements in-game.
        let raFile = profileGameFolder.appending(path: "retroachievements.ini")
        if let ra = retroAchievements, !ra.username.isEmpty, !ra.token.isEmpty {
            let text = "username = \(ra.username)\ntoken = \(ra.token)\n"
            try? Data(text.utf8).write(to: raFile, options: .atomic)
        }

        return Prepared(
            executable: executable,
            arguments: [romSymlink.path],
            workingDirectory: profileGameFolder,
            romSymlink: romSymlink,
            tempFolder: tempFolder
        )
    }

    /// Removes any leftover temporary ROM folders from an interrupted run.
    public static func removeLeftoverROMs(in runROMRoot: URL) {
        let fm = FileManager.default
        guard let items = try? fm.contentsOfDirectory(at: runROMRoot, includingPropertiesForKeys: nil) else { return }
        for item in items { try? fm.removeItem(at: item) }
    }

    /// True if Egg of Time has already compiled `game/eggoftime_game.dylib` for this profile.
    public static func isCompiled(gameFolder: URL) -> Bool {
        let dylib = gameFolder.appending(path: "game/eggoftime_game.dylib")
        return FileManager.default.fileExists(atPath: dylib.path)
    }
}
