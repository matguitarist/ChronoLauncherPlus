import AppKit
import ChronoLauncherPlusKit
import ProcessKit
import SwiftData

/// Starts and watches Egg of Time for one profile, cleaning up the temporary ROM symlink/unpack on exit.
@MainActor
final class GameRunner {
    let profileID: UUID
    let startedAt = Date.now
    let log: URL
    private let process: Shell.RunningCommand
    private let prepared: GameLaunch.Prepared
    private(set) var stoppedByUser = false
    let gameFolder: URL
    private(set) var pid: Int32 = 0

    static func logFolder(for profile: Profile) -> URL {
        DataFolder.url.appending(path: "Logs/\(profile.uuid.uuidString)", directoryHint: .isDirectory)
    }

    enum StartError: Error, Equatable {
        case gameMissing, romMissing, unpackFailed(String), couldNotStart(String)

        var needsROM: Bool { self == .romMissing }

        var message: String {
            switch self {
            case .gameMissing: String(localized: "The Egg of Time files of this profile are missing. Reinstall or update the profile.")
            case .romMissing: String(localized: "Your ROM can't be found. If it was moved or deleted, choose it again.")
            case .unpackFailed(let reason): String(localized: "Unable to prepare your ROM: \(reason)")
            case .couldNotStart(let reason): String(localized: "Unable to start Egg of Time: \(reason)")
            }
        }
    }

    init(
        profile: Profile,
        rom: ROMCheck.ROM,
        retroAchievements: (username: String, token: String)?,
        extraArguments: [String] = [],
        environment extra: [String: String] = [:],
        onExit: @escaping @MainActor (Int32) -> Void
    ) async throws(StartError) {
        let fm = FileManager.default
        let profileGameFolder = profile.gameFolder
        let runROMRoot = DataFolder.runROM
        let prep: GameLaunch.Prepared
        do {
            prep = try await Task.detached(priority: .userInitiated) {
                try await GameLaunch.prepare(
                    profileGameFolder: profileGameFolder,
                    rom: rom,
                    runROMRoot: runROMRoot,
                    retroAchievements: retroAchievements
                )
            }.value
        } catch let problem as GameLaunch.Problem {
            switch problem {
            case .missingExecutable: throw .gameMissing
            case .romMissing: throw .romMissing
            case .unpackFailed(let reason): throw .unpackFailed(reason)
            }
        } catch {
            throw .unpackFailed(error.localizedDescription)
        }

        let logs = Self.logFolder(for: profile)
        try? fm.createDirectory(at: logs, withIntermediateDirectories: true)
        Self.pruneLogs(in: logs, keep: 4)
        let stamp = Date.now.formatted(.iso8601.year().month().day().time(includingFractionalSeconds: false)).replacingOccurrences(of: ":", with: "-")
        log = logs.appending(path: "\(stamp).log")
        fm.createFile(atPath: log.path, contents: nil)
        profileID = profile.uuid
        gameFolder = profile.gameFolder
        prepared = prep

        let options = Shell.Options(directory: prep.workingDirectory, environment: extra, stdout: .file(log), stderr: .merged)
        do {
            process = try Shell.start(
                prep.executable.path,
                prep.arguments + extraArguments,
                options: options
            ) { output in
                let status = output.signal ?? output.status
                Task { @MainActor in onExit(status) }
            }
        } catch {
            prep.cleanup()
            throw .couldNotStart(error.localizedDescription)
        }
        pid = process.pid
    }

    var isRunning: Bool { process.isRunning }

    func stop() {
        stoppedByUser = true
        process.stop()
    }

    func cleanup() {
        prepared.cleanup()
    }

    static func pruneLogs(in folder: URL, keep: Int) {
        let fm = FileManager.default
        let logs = ((try? fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? [])
            .filter { $0.pathExtension == "log" }
            .sorted { $0.lastPathComponent > $1.lastPathComponent }
        for old in logs.dropFirst(keep) { try? fm.removeItem(at: old) }
    }
}

extension AppModel {
    var isPlaying: Bool { playStartedAt != nil || startingGame }

    func play(extraArguments: [String] = [], environment: [String: String] = [:]) async {
        guard game == nil, !startingGame, install == nil, let profile = currentProfile else { return }
        guard let romSource = rom else {
            playFailure = .romMissing
            return
        }
        startingGame = true
        defer { startingGame = false }
        playFailure = nil
        lastGameFailure = nil
        if autoBackupBeforePlay, ProfileFiles(.chronoTrigger).hasSaves(game: profile.gameFolder) {
            let saves = profile.savesFolder
            let backups = DataFolder.backups(for: profile.uuid)
            let name = profile.name
            if let zip = try? await SaveBackup(.chronoTrigger).backup(saves: saves, into: backups, profileName: name, label: "before play") {
                log.post(.info, "Backed up saves before play: \(zip.lastPathComponent)", source: "Saves")
            }
        }
        let ra: (username: String, token: String)? = achievements.store.account.map { ($0.username, $0.token) }
        log.post(.info, "Starting \(profile.name) (Egg of Time \(profile.gameVersion))", source: "Play")
        // The buttons of the controller in use. Failing that, the game starts with the last ones.
        do {
            try ControlsConfig.prepareLaunch(in: profile.gameFolder, controller: controllers.current)
        } catch {
            log.post(.error, "Unable to set the controller's buttons: \(error.localizedDescription)", source: "Play")
        }
        do {
            game = try await GameRunner(
                profile: profile,
                rom: romSource.rom,
                retroAchievements: ra,
                extraArguments: extraArguments,
                environment: environment
            ) { [weak self] status in
                self?.gameEnded(status: status)
            }
        } catch {
            log.post(.error, "\(error.message) (\(error))", source: "Play")
            playFailure = error
        }
    }

    func stopGame() {
        if game != nil { log.post(.info, "Stop", source: "Play") }
        game?.stop()
    }

    private func gameEnded(status: Int32) {
        guard let game else { return }
        game.cleanup()
        let profiles = (try? context.fetch(FetchDescriptor<Profile>())) ?? []
        if let profile = profiles.first(where: { $0.uuid == game.profileID }) {
            profile.playTime += Date.now.timeIntervalSince(game.startedAt)
            profile.lastPlayedAt = .now
            try? context.save()
        }
        if GameReport.isFailure(status: status, stoppedByUser: game.stoppedByUser) {
            lastGameFailure = GameFailure(
                profile: game.profileID,
                log: game.log,
                status: status,
                pid: game.pid,
                gameFolder: game.gameFolder
            )
        }
        let seconds = Int(Date.now.timeIntervalSince(game.startedAt))
        log.post(
            status == 0 || game.stoppedByUser ? .info : .error,
            "The game ended after \(seconds) s with status \(status)\(game.stoppedByUser ? " (stopped)" : ""). Log: \(game.log.path)",
            source: "Play"
        )
        self.game = nil
        localAchievementsRevision += 1
    }
}

struct GameFailure: Equatable {
    var profile: UUID
    var log: URL
    var status: Int32
    var pid: Int32
    var gameFolder: URL
}

struct LogSheetItem: Identifiable, Equatable {
    var log: URL
    var profileName: String
    var id: URL { log }
}

extension AppModel {
    func showGameLog() {
        guard let failure = lastGameFailure else { return }
        let name = currentProfile?.name ?? Game.name
        logSheet = LogSheetItem(log: failure.log, profileName: name)
    }

    static var reportFolder: URL {
        Store.isOverridden ? DataFolder.url.appending(path: "Reports", directoryHint: .isDirectory) : URL.desktopDirectory
    }

    @discardableResult
    func reportProblem(reveal: Bool = true) async -> URL? {
        guard let failure = lastGameFailure else { return nil }
        let profile = currentProfile
        let files = GameReport.files(game: failure.gameFolder, sessionLog: failure.log)
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
        let about = """
        Chrono Launcher Plus \(version)
        Egg of Time \(profile?.gameVersion ?? "?")
        macOS \(ProcessInfo.processInfo.operatingSystemVersionString), arm64
        Exit code: \(failure.status)
        Date: \(Date.now.formatted(.iso8601))

        What happened, and roughly when:

        """
        let folder = Self.reportFolder
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        do {
            let zip = try await GameReport.makeZip(files: files, about: about, in: folder)
            log.post(.info, "Saved a problem report with \(files.count) files: \(zip.path)", source: "Report")
            if reveal { NSWorkspace.shared.activateFileViewerSelecting([zip]) }
            reportError = nil
            return zip
        } catch {
            log.post(.error, "Report a Problem failed: \(error)", source: "Report")
            reportError = error == .nothingToReport
                ? String(localized: "The game left nothing to report.")
                : String(localized: "Unable to save the report. There may not be enough space on the disk.")
            return nil
        }
    }
}
