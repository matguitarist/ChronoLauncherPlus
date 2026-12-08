import AppShellUpdates
import ChronoLauncherPlusKit
import FileKit
import Foundation
import SwiftData

/// One isolated portable Egg of Time profile with its own saves, settings, and mods.
@Model
final class Profile {
    var name: String
    var gameVersion: String
    var installedAt: Date = Date.now
    var lastPlayedAt: Date?
    var playTime: Double = 0
    var uuid: UUID = UUID()

    init(name: String, gameVersion: String) {
        self.name = name
        self.gameVersion = gameVersion
    }

    var folder: URL { DataFolder.profiles.appending(path: uuid.uuidString, directoryHint: .isDirectory) }
    var gameFolder: URL { folder.appending(path: "game", directoryHint: .isDirectory) }
    var executable: URL { gameFolder.appending(path: Game.executableName) }
    var savesFolder: URL { gameFolder.appending(path: "rom", directoryHint: .isDirectory) }
    var saveFile: URL { savesFolder.appending(path: Game.saveFileName) }
}

/// The player's own Chrono Trigger DS `.nds` ROM, checked and remembered where it is. Never copied permanently.
@Model
final class RomSource {
    var path: String
    var bookmark: Data?
    var kindRaw: String
    var member: String
    var sha1: String
    var regionRaw: String = RomRegion.usa.rawValue
    var checkedAt: Date = Date.now

    init(rom: ROMCheck.ROM) {
        path = rom.url.path
        bookmark = try? rom.url.bookmarkData(options: .minimalBookmark)
        kindRaw = rom.kind.rawValue
        member = rom.member
        sha1 = rom.sha1
        regionRaw = rom.region.rawValue
    }

    var url: URL {
        if let bookmark {
            var stale = false
            if let resolved = try? URL(resolvingBookmarkData: bookmark, bookmarkDataIsStale: &stale) { return resolved }
        }
        return URL(fileURLWithPath: path)
    }

    var name: String { url.lastPathComponent }
    var region: RomRegion { RomRegion(rawValue: regionRaw) ?? .usa }
    var rom: ROMCheck.ROM {
        ROMCheck.ROM(url: url, region: region, kind: ROMCheck.Kind(rawValue: kindRaw) ?? .file, member: member, sha1: sha1)
    }
}

extension FolderMove.Failure {
    @MainActor var message: String {
        switch self {
        case .destinationExists(let name):
            String(localized: "That folder already has an item named “\(name)”. Choose another folder.")
        case .insideItself:
            String(localized: "Choose a folder outside the current data folder.")
        case .notEnoughSpace(let needed, let available):
            String(localized: "Not enough space: the data needs \(needed.formatted(.byteCount(style: .file).locale(.app))), the disk has \(available.formatted(.byteCount(style: .file).locale(.app))) free.")
        case .copyFailed:
            String(localized: "Unable to move the data. The old folder is unchanged.")
        case .verifyFailed(let path):
            String(localized: "The copy doesn't match the original (\(path)). The old folder is unchanged.")
        }
    }
}

enum WelcomeState: Equatable {
    case empty
    case checking(String)
    case failed(ROMCheck.Problem, String)
    case ready
}

extension ROMCheck.Problem {
    var message: String {
        switch self {
        case .notROM: String(localized: "This isn't a Nintendo DS ROM. Choose a .nds, .zip or .7z file.")
        case .unreadable: String(localized: "Unable to read this file. It may be damaged.")
        case .archiveWithoutROM: String(localized: "This archive has no .nds file in it.")
        case .archiveWithSeveralROMs: String(localized: "This archive holds more than one ROM. Choose an archive with only Chrono Trigger.")
        case .wrongSize: String(localized: "This file is the wrong size for Chrono Trigger (Nintendo DS).")
        case .otherGame(let title): String(localized: "This is the ROM of “\(title)”, not Chrono Trigger.")
        case .patched: String(localized: "This ROM has been modified. Egg of Time needs an unmodified Chrono Trigger (USA, Europe, or Japan) dump.")
        }
    }
}
