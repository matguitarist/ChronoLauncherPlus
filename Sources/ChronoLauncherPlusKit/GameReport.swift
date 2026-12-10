import Foundation
import LauncherKit

/// Crash detection, problem report zip creation (never including ROMs or tokens), and log parsing for Egg of Time.
public enum GameReport {
    public static func isFailure(status: Int32, stoppedByUser: Bool) -> Bool {
        if stoppedByUser { return false }
        return status != 0
    }

    public static func files(game: URL, sessionLog: URL?) -> [URL] {
        let fm = FileManager.default
        var files: [URL] = []
        if let sessionLog, fm.fileExists(atPath: sessionLog.path) { files.append(sessionLog) }
        let candidates = [
            "eggoftime.log",
            "eggoftime.ini",
            "controls.ini",
            "game/build.log",
        ]
        for rel in candidates {
            let url = game.appending(path: rel)
            if fm.fileExists(atPath: url.path) { files.append(url) }
        }
        return files.filter { !isSensitive($0) }
    }

    static func isSensitive(_ url: URL) -> Bool {
        let ext = url.pathExtension.lowercased()
        let name = url.lastPathComponent.lowercased()
        if ["nds", "zip", "7z", "dylib", "c", "h", "sav", "state"].contains(ext) { return true }
        if name == "retroachievements.ini" { return true }
        return false
    }

    /// Zips the files (never a ROM, a save, generated code or the RetroAchievements token) with about.txt into
    /// "<port> report <date>.zip" in `folder`, through LauncherKit's ProblemReport.
    public static func makeZip(files: [URL], about: String, in folder: URL, port: String = Game.port, date: Date = .now) async throws(ProblemReport.Failure) -> URL {
        try await report.makeZip(files: files.filter { !isSensitive($0) }, about: about, in: folder, game: port, date: date)
    }

    static let report = ProblemReport(excluded: ProblemReport.standardExcluded.union(["dylib", "c", "sav", "state"]))
}
