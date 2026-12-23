import AppKit
import AppShellUpdates
import AppTestKit
import ChronoLauncherPlusKit
import ControllerKit
import DownloadKit
import FileKit
import LogKit
import LogKitUI
import ProcessKit
import SwiftData
import SwiftUI

// ChronoLauncherPlus (Chrono Launcher Plus)
//   ChronoLauncherPlus                      the app
//   APP_STORE=<file> ChronoLauncherPlus     use the database <file> (in /tmp) instead of the real one
//   APP_SNAPSHOT=<dir> ChronoLauncherPlus   save PNGs of every page and Settings tab in light and dark mode, then quit
//   APP_SEED=1 ChronoLauncherPlus           with APP_STORE: sample profiles and log lines for snapshots
//   ChronoLauncherPlus --selftest           run the self-test on a /tmp store and quit with 0 or 1
//   APP_ACCENT=<id> ChronoLauncherPlus      run with another accent from Theme.all (UI/Theme.swift)
//   APP_GRID=1 ChronoLauncherPlus           draw the 8 pt grid and layout probes over the window

@main
struct ChronoLauncherPlusApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @State private var model = AppModel(container: Store.makeContainer())

    init() {
        ThemeStore.configure(brand: AccentOption(
            id: "brand",
            name: "Time Gate Azure",
            shades: .init(light: 0x67D4F5, base: 0x0284C7, deep: 0x0369A1)
        ))
    }

    var body: some Scene {
        Window("Chrono Launcher Plus", id: "main") {
            ContentView()
                .environment(model)
                .whatsNew(app: "Chrono Launcher Plus", repository: "matguitarist/ChronoLauncherPlus")
                .themed()
                .overlay { if GridOverlay.enabled { GridOverlay() } }
                .frame(minWidth: 820, minHeight: 520)
                .modelContainer(model.container)
        }
        .defaultSize(width: 1000, height: 680)
        .windowToolbarStyle(.unified)
        .commands {
            SidebarCommands()
            ToolbarCommands()
            CommandGroup(replacing: .newItem) {
                Button("Choose ROM…") { model.sidebar = .play; model.forceWelcome = true; model.showChooser = true }
                    .keyboardShortcut("o")
                    .disabled(model.isCheckingROM)
            }
            CommandMenu("Game") {
                Button("Play") { model.sidebar = .play; Task { await model.play() } }
                    .keyboardShortcut("r")
                    .disabled(model.isPlaying || model.install != nil || model.currentProfile == nil)
                Button("Stop") { model.sidebar = .play; model.confirmStop = true }
                    .keyboardShortcut(".")
                    .disabled(!model.isPlaying)
                Divider()
                Button("Check for Egg of Time Updates") { Task { await model.checkForGameUpdates(force: true) } }
                    .disabled(model.checkingGameUpdates || model.install != nil)
            }
            CommandMenu("Profile") {
                let profile = model.currentProfile
                let off = profile == nil || model.renameTarget != nil || model.deleteTarget != nil
                Button("Rename…") { model.renameTarget = profile }
                    .disabled(off)
                Button("Duplicate") { if let profile { model.startDuplicate(profile) } }
                    .keyboardShortcut("d")
                    .disabled(off || model.duplicating || profile.map(model.isBusy) == true)
                Button("Show in Finder") { if let profile { model.reveal(profile) } }
                    .keyboardShortcut("r", modifiers: [.command, .option])
                    .disabled(off)
                Divider()
                Button("Back Up Saves") { if let profile { model.startBackup(profile) } }
                    .keyboardShortcut("b")
                    .disabled(off || model.backingUp || model.backupsFor != nil)
                Button("Saves…") { model.backupsFor = profile }
                    .keyboardShortcut("b", modifiers: [.command, .shift])
                    .disabled(off || model.backupsFor != nil)
                Divider()
                Button("Delete…") { model.deleteTarget = profile }
                    .keyboardShortcut(.delete)
                    .disabled(off || profile.map(model.isBusy) == true)
            }
            PageCommands(pages: SidebarItem.allCases, title: \.title) { model.sidebar = $0 }
            StandardCommands(
                app: "Chrono Launcher Plus",
                repository: "matguitarist/ChronoLauncherPlus",
                updates: AppUpdates(isAvailable: AppUpdater.shared.isAvailable) { AppUpdater.shared.checkForUpdates() },
                about: { AboutCredits.show(version: model.newestVersion) },
                log: .page { model.sidebar = .log },
                logShortcut: KeyboardShortcut("l", modifiers: [.command, .option])
            ) {
                Button("Egg of Time on GitHub") {
                    NSWorkspace.shared.open(Credits.eggOfTime)
                }
            }
        }

        Settings {
            SettingsView()
                .environment(model)
                .themed()
        }
        .windowResizability(.contentSize)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate()
        _ = AppUpdater.shared
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

@Observable
final class AppModel {
    var sidebar: SidebarItem? = .play
    var gameArt: GameArt = GameArt()
    let achievements = Achievements.makeLibrary()
    var showsArt = Store.isOverridden || UserDefaults.standard.object(forKey: AppModel.showsArtKey) as? Bool ?? true {
        didSet {
            if !Store.isOverridden { UserDefaults.standard.set(showsArt, forKey: AppModel.showsArtKey) }
            refreshArt()
        }
    }
    var artFolder: URL? = Store.isOverridden ? nil : UserDefaults.standard.string(forKey: AppModel.artFolderKey).map { URL(fileURLWithPath: $0, isDirectory: true) } {
        didSet {
            if !Store.isOverridden { UserDefaults.standard.set(artFolder?.path, forKey: AppModel.artFolderKey) }
            refreshArt()
        }
    }
    var settingsTab: SettingsTab = .general
    /// The connected controllers, for Settings › Controls and for the buttons a game starts with.
    let controllers = ControllerMonitor.forApp(defaults: Store.isOverridden ? nil : .standard)
    var language = AppLanguage.current {
        didSet { language.apply() }
    }
    var checksForUpdates = AppUpdater.shared.automaticallyChecks {
        didSet { AppUpdater.shared.automaticallyChecks = checksForUpdates }
    }
    var autoBackupBeforePlay = Store.isOverridden ? false : UserDefaults.standard.bool(forKey: "autoBackupBeforePlay") {
        didSet {
            if !Store.isOverridden { UserDefaults.standard.set(autoBackupBeforePlay, forKey: "autoBackupBeforePlay") }
        }
    }
    var localAchievementsRevision = 0

    let container: ModelContainer
    var context: ModelContext { container.mainContext }
    let log = Store.log
    let logViewer: LogViewerModel

    var welcome: WelcomeState = .empty
    var showChooser = false
    var selection: UUID?
    var forceWelcome = false

    var profiles: [Profile] {
        (try? context.fetch(FetchDescriptor<Profile>(sortBy: [SortDescriptor(\.installedAt, order: .reverse)]))) ?? []
    }

    var newestVersion: String? { profiles.first?.gameVersion }

    var currentProfile: Profile? {
        profiles.first { $0.uuid == selection } ?? profiles.first
    }

    var game: GameRunner? { didSet { playStartedAt = game?.startedAt } }
    var playStartedAt: Date?
    var startingGame = false
    var playFailure: GameRunner.StartError?
    var confirmStop = false
    var lastGameFailure: GameFailure?
    var logSheet: LogSheetItem?
    var reportError: String?

    var install: InstallState?
    var installTask: Task<Void, Never>?

    var latestRelease: UpdateCheck.Latest?
    var checkingGameUpdates = false

    var shaderDownloadProgress: Double?
    var shaderError: String?
    var shadersRevision = 0

    var dataMove: (done: Int64, total: Int64)?
    var dataMoveError: String?
    var dataFolderMoves = 0

    var renameTarget: Profile?
    var deleteTarget: Profile?
    var duplicating = false
    var profileMessage: ProfileMessage?
    var backupsFor: Profile?
    var backingUp = false
    var backupMessage: String?
    var backupError: String?

    var isCheckingROM: Bool {
        if case .checking = welcome { return true }
        return false
    }

    init(container: ModelContainer) {
        self.container = container
        logViewer = LogViewerModel(store: Store.log)
        if rom != nil { welcome = .ready }
        // A token RetroAchievements no longer accepts (a changed password) signs out at launch.
        if !Store.isOverridden { Task { [achievements] in await achievements.store.checkSignIn() } }
    }

    var rom: RomSource? {
        ((try? context.fetch(FetchDescriptor<RomSource>())) ?? []).first
    }

    func choose(_ url: URL) async {
        welcome = .checking(url.lastPathComponent)
        let result = await Task.detached(priority: .userInitiated) { () async -> Result<ROMCheck.ROM, ROMCheck.Problem> in
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            do throws(ROMCheck.Problem) { return .success(try await ROMCheck.check(url)) } catch { return .failure(error) }
        }.value
        switch result {
        case .success(let found):
            log.post(.info, "ROM accepted (\(found.region.name)): \(found.url.path)\(found.member.isEmpty ? "" : " (\(found.member))")", source: "ROM")
            for old in (try? context.fetch(FetchDescriptor<RomSource>())) ?? [] { context.delete(old) }
            context.insert(RomSource(rom: found))
            try? context.save()
            welcome = .ready
            refreshArt()
        case .failure(let problem):
            log.post(.warning, "ROM refused: \(url.path): \(problem)", source: "ROM")
            welcome = .failed(problem, url.lastPathComponent)
        }
    }

    func moveDataFolder(into parent: URL) async {
        guard game == nil, install == nil, dataMove == nil else { return }
        dataMoveError = nil
        dataMove = (0, 0)
        let source = DataFolder.url
        let keeping = DataFolder.keeping(for: source)
        let result = await Task.detached(priority: .userInitiated) { () -> Result<URL, FolderMove.Failure> in
            let scoped = parent.startAccessingSecurityScopedResource()
            defer { if scoped { parent.stopAccessingSecurityScopedResource() } }
            return Result { () throws(FolderMove.Failure) in
                try FolderMove.move(source, into: parent, keeping: keeping) { done, total in
                    Task { @MainActor in self.dataMove = (done, total) }
                }
            }
        }.value
        switch result {
        case .success(let moved):
            log.post(.info, "Moved the data folder from \(source.path) to \(moved.path)", source: "Data")
            DataFolder.setLocation(moved)
            dataFolderMoves += 1
        case .failure(let failure):
            log.post(.error, "Unable to move the data folder to \(parent.path): \(failure)", source: "Data")
            dataMoveError = failure.message
        }
        dataMove = nil
    }

    func load() {
        let count = (try? context.fetchCount(FetchDescriptor<Profile>())) ?? 0
        log.post(.info, "Opened the database (\(count) profiles)", source: "App")
        GameLaunch.removeLeftoverROMs(in: DataFolder.runROM)
        refreshArt()
        latestRelease = UpdateCheck.read(from: DataFolder.updateCache)
        if DataFolder.isMissing {
            log.post(.warning, "The data folder's disk isn't connected: \(DataFolder.url.path)", source: "Data")
        }
        if !Store.isOverridden, !profiles.isEmpty, UpdateCheck.isDue(lastCheck: latestRelease?.checkedAt) {
            Task { await checkForGameUpdates(force: false) }
        }
    }
}

nonisolated enum Store {
    static var isOverridden: Bool { TestRun.isTestRun() }

    static var url: URL {
        if let test = TestRun.store() { return test }
        let dir = URL.applicationSupportDirectory.appending(path: "ChronoLauncherPlus", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appending(path: "ChronoLauncherPlus.store")
    }

    static func makeContainer() -> ModelContainer {
        do {
            return try ModelContainer(for: Profile.self, RomSource.self, configurations: ModelConfiguration(url: url))
        } catch {
            fatalError("Could not open the database at \(url.path): \(error)")
        }
    }

    static var logURL: URL {
        isOverridden ? url.deletingPathExtension().appendingPathExtension("log") : LogStore.defaultFileURL(app: "ChronoLauncherPlus")
    }

    @MainActor static let log = LogStore(fileURL: logURL)
}

nonisolated enum DataFolder {
    private static let key = "dataFolderPath"

    static var defaultURL: URL {
        if let test = TestRun.store() {
            return test.deletingPathExtension().appendingPathExtension("data")
        }
        return URL.applicationSupportDirectory.appending(path: "ChronoLauncherPlus", directoryHint: .isDirectory)
    }

    static var url: URL {
        if Store.isOverridden { return defaultURL }
        if let saved = UserDefaults.standard.string(forKey: key), !saved.isEmpty {
            return URL(fileURLWithPath: saved, isDirectory: true)
        }
        return defaultURL
    }

    static func setLocation(_ folder: URL) {
        if Store.isOverridden { return }
        UserDefaults.standard.set(folder.path, forKey: key)
    }

    static var isMissing: Bool {
        guard !Store.isOverridden, let saved = UserDefaults.standard.string(forKey: key), !saved.isEmpty else { return false }
        return !FileManager.default.fileExists(atPath: saved)
    }

    static func keeping(for source: URL) -> Set<String> {
        ["ChronoLauncherPlus.store", "ChronoLauncherPlus.store-shm", "ChronoLauncherPlus.store-wal"]
    }

    static var profiles: URL { url.appending(path: "Profiles", directoryHint: .isDirectory) }
    static var downloads: URL { url.appending(path: "Downloads", directoryHint: .isDirectory) }
    static var releases: URL { url.appending(path: "Releases", directoryHint: .isDirectory) }
    static var shaders: URL { url.appending(path: "Shaders/glsl", directoryHint: .isDirectory) }
    static var runROM: URL { url.appending(path: "RunROM", directoryHint: .isDirectory) }
    static var keptSaves: URL { url.appending(path: "Kept Saves", directoryHint: .isDirectory) }
    static var updateCache: URL { url.appending(path: "latest-release.json") }

    static func backups(for profileID: UUID) -> URL {
        url.appending(path: "Backups/\(profileID.uuidString)", directoryHint: .isDirectory)
    }

    static func size() -> Int64 {
        FolderMove.size(of: url, excluding: keeping(for: url))
    }
}
