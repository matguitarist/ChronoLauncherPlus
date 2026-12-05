import Foundation

/// Rules for profile names.
public enum ProfileName {
    public static func clean(_ text: String, fallback: String) -> String {
        let words = text.split(whereSeparator: \.isWhitespace)
        return words.isEmpty ? fallback : words.joined(separator: " ")
    }

    public static func copy(of name: String, existing: [String], suffix: String) -> String {
        let taken = Set(existing)
        let first = "\(name) \(suffix)"
        if !taken.contains(first) { return first }
        var number = 2
        while taken.contains("\(first) \(number)") { number += 1 }
        return "\(first) \(number)"
    }

    public static func dated(_ name: String, date: Date, timeZone: TimeZone = .current) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let c = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        let stamp = String(format: "%04d-%02d-%02d %02d-%02d", c.year!, c.month!, c.day!, c.hour!, c.minute!)
        let safe = name.replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: ":", with: "-")
        return "\(safe) – \(stamp)"
    }
}

/// Copying a profile and keeping its saves when it is deleted.
public enum ProfileFiles {
    static let notCopied: Set<String> = ["previous", "rebuild.partial"]
    /// Per-profile settings preserved beside the saves (never retroachievements.ini, which holds a token).
    public static let settings = ["eggoftime.ini", "controls.ini", "local_achievements.ini"]

    /// Copies `profile` to `copy` (which must not exist), preserving symlinks (Frameworks, kit) and never copying a ROM.
    public static func duplicate(_ profile: URL, to copy: URL) throws {
        let fm = FileManager.default
        do {
            try fm.createDirectory(at: copy, withIntermediateDirectories: true)
            for item in try fm.contentsOfDirectory(at: profile, includingPropertiesForKeys: nil) where !notCopied.contains(item.lastPathComponent) {
                try fm.copyItem(at: item, to: copy.appending(path: item.lastPathComponent))
            }
            // Never duplicate any temporary ROM symlink or copy.
            let rom = copy.appending(path: "game/rom/\(Game.romFileName)")
            if fm.fileExists(atPath: rom.path) || ((try? fm.attributesOfItem(atPath: rom.path)[.type] as? FileAttributeType) == .typeSymbolicLink) {
                try? fm.removeItem(at: rom)
            }
        } catch {
            try? fm.removeItem(at: copy)
            throw error
        }
    }

    /// True when the profile's `rom/` folder holds `CT.sav` or `CT.state`.
    public static func hasSaves(game: URL) -> Bool {
        let romDir = game.appending(path: "rom", directoryHint: .isDirectory)
        let names = (try? FileManager.default.contentsOfDirectory(atPath: romDir.path)) ?? []
        return names.contains { name in
            let lower = name.lowercased()
            return lower.hasSuffix(".sav") || lower.hasSuffix(".state")
        }
    }

    /// Moves `CT.sav` and `CT.state` from `rom/` into `kept/rom/` and copies settings beside them.
    public static func keepSaves(game: URL, in kept: URL) throws {
        let fm = FileManager.default
        try fm.createDirectory(at: kept, withIntermediateDirectories: true)
        do {
            for path in settings where fm.fileExists(atPath: game.appending(path: path).path) {
                let target = kept.appending(path: path)
                try fm.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
                try fm.copyItem(at: game.appending(path: path), to: target)
            }
            let romDir = game.appending(path: "rom", directoryHint: .isDirectory)
            let keptRom = kept.appending(path: "rom", directoryHint: .isDirectory)
            try fm.createDirectory(at: keptRom, withIntermediateDirectories: true)
            for name in (try? fm.contentsOfDirectory(atPath: romDir.path)) ?? [] {
                let lower = name.lowercased()
                guard lower.hasSuffix(".sav") || lower.hasSuffix(".state") else { continue }
                try fm.moveItem(at: romDir.appending(path: name), to: keptRom.appending(path: name))
            }
        } catch {
            try? fm.removeItem(at: kept)
            throw error
        }
    }
}
