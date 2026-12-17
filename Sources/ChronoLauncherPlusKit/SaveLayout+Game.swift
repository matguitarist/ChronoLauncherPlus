@_exported import LauncherKit

// Profile names, copying a profile, keeping its saves, and save backups come from LauncherKit.

public extension SaveLayout {
    /// Chrono Trigger's saves (`CT.sav`, `CT.state`) sit beside the ROM in `rom/`: only those are saves, never the
    /// ROM. Settings are kept beside the saves (never retroachievements.ini, which holds a token). A copy never holds
    /// the temporary ROM.
    static let chronoTrigger = SaveLayout(
        folder: "rom",
        settings: ["eggoftime.ini", "controls.ini", "controllers.json", "local_achievements.ini"],
        files: .matching { $0.hasSuffix(".sav") || $0.hasSuffix(".state") },
        removedFromCopy: ["game/rom/\(Game.romFileName)"])
}
