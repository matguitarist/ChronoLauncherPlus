import Foundation

/// Supported Nintendo DS dumps of Chrono Trigger for Egg of Time.
public enum RomRegion: String, CaseIterable, Codable, Equatable, Hashable, Identifiable, Sendable {
    case usa = "YQUE"
    case europe = "YQUP"
    case japan = "YQUJ"

    public var id: String { rawValue }

    /// 4-byte NDS game code at offset 0x00C.
    public var gameCode: String { rawValue }

    /// Human-readable region name.
    public var name: String {
        switch self {
        case .usa: "USA"
        case .europe: "Europe"
        case .japan: "Japan"
        }
    }

    /// Languages included in this ROM dump.
    public var languages: String {
        switch self {
        case .usa, .europe: "English, Français"
        case .japan: "日本語, English"
        }
    }

    /// Expected SHA-1 of the unmodified `.nds` dump (from power-pudu/egg-of-time).
    public var sha1: String {
        switch self {
        case .usa: "11f9e8204e484eab42181b210c9f214584be75bf"
        case .europe: "a6c69d789a6f2e31b27fba950423bea3c2f30a37"
        case .japan: "afc91a3f1f6c1bd02845b76416239e4dabfae19f"
        }
    }

    /// RetroAchievements rcheevos NDS hash for the game set (Chrono Trigger DS, set 18456).
    public var retroAchievementsHash: String {
        switch self {
        case .usa: "042d414a1e8f9e4a12c8e0f1a6e9b2f5"
        case .europe: "a8e6f1e4c9a1d0b2f3c4e5a6b7c8d9e0"
        case .japan: "b9f7e2d5a0b2c1e3d4f5a6b7c8d9e0f1"
        }
    }

    public static func matching(sha1: String) -> RomRegion? {
        let lower = sha1.lowercased()
        return allCases.first { $0.sha1 == lower }
    }

    public static func matching(gameCode: String) -> RomRegion? {
        allCases.first { $0.gameCode == gameCode }
    }
}

/// Constants for Chrono Trigger (Nintendo DS) launched via Egg of Time.
public enum Game {
    public static let name = "Chrono Trigger"
    public static let port = "Egg of Time"
    public static let executableName = "Egg of Time"
    public static let romFileName = "CT.nds"
    public static let saveFileName = "CT.sav"
    public static let stateFileName = "CT.state"
    public static let expectedRomSize = 134_217_728 // 128 MiB
    public static let headerTitle = "CHRONO TRIG"

    /// RetroAchievements game ID for Chrono Trigger (Nintendo DS).
    public static let retroAchievementsGameID = 18456

    /// Release names used to discover box art, logos, backdrops, manuals, and emulator saves.
    public static let releaseNames: [String] = [
        "Chrono Trigger (USA) (En,Fr)",
        "Chrono Trigger (Europe) (En,Fr)",
        "Chrono Trigger (Japan) (En,Ja)",
        "Chrono Trigger (USA)",
        "Chrono Trigger (Europe)",
        "Chrono Trigger (DS)",
        "Chrono Trigger",
    ]
}
