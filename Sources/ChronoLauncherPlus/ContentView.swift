import AppKit
import AppShellUpdates
import AppTestKit
import ChronoLauncherPlusKit
import LogKitUI
import SwiftData
import SwiftUI

struct ContentView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        @Bindable var model = model
        NavigationSplitView {
            List(selection: $model.sidebar) {
                Section("Game") {
                    Label {
                        Text(SidebarItem.play.title)
                    } icon: {
                        if let box = model.gameArt.box {
                            ArtImage(url: box, maxPixels: 64)
                                .clipShape(.rect(cornerRadius: 3))  // grid: ok a 16 pt sidebar icon's own rounding
                        } else {
                            Image(systemName: SidebarItem.play.symbol)
                        }
                    }
                    .tag(SidebarItem.play)
                }
                Section {
                    ForEach(SidebarItem.others) { item in
                        Label(item.title, systemImage: item.symbol).tag(item)
                    }
                }
            }
            .navigationSplitViewColumnWidth(min: 180, ideal: 200)
        } detail: {
            Group {
                switch model.sidebar ?? .play {
                case .play: PlayPage()
                case .profiles: ProfilesPage()
                case .mods: ModsPage()
                case .log: LogPage()
                }
            }
            .id(model.dataFolderMoves)
        }
        .noInitialFocus()
        .modifier(ProfileDialogs())
        .task {
            model.load()
            SeedData.addIfRequested(model: model)
            SelfTest.runIfRequested(model: model)
            Snapshot.runIfRequested(model: model, openSettings: openSettings)
        }
    }
}

enum SidebarItem: String, CaseIterable, Identifiable {
    case play, profiles, mods, log

    var id: String { rawValue }

    static var others: [SidebarItem] { [.profiles, .mods, .log] }

    var title: String {
        switch self {
        case .play: Game.name
        case .profiles: String(localized: "Profiles")
        case .mods: String(localized: "Mods")
        case .log: String(localized: "Log")
        }
    }

    var symbol: String {
        switch self {
        case .play: "play.fill"
        case .profiles: "square.stack"
        case .mods: "puzzlepiece.extension"
        case .log: "doc.text.magnifyingglass"
        }
    }
}

struct PlayPage: View {
    @Environment(AppModel.self) private var model
    @Query private var profiles: [Profile]

    var body: some View {
        Group {
            if let install = model.install {
                InstallPage(state: install)
            } else if !model.forceWelcome, !profiles.isEmpty, let profile = model.currentProfile {
                ProfileSummary(profile: profile)
            } else {
                WelcomePage()
            }
        }
        .background {
            if let backdrop = model.gameArt.backdrop { ArtBackdrop(url: backdrop) }
        }
        .navigationTitle(Game.name)
    }
}

struct ScrollsWhenTall: ViewModifier {
    func body(content: Content) -> some View {
        GeometryReader { proxy in
            ScrollView {
                content.frame(maxWidth: .infinity, minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }
}

struct UpdateBanner: View {
    @Environment(AppModel.self) private var model
    let profile: Profile
    let latest: UpdateCheck.Latest

    var body: some View {
        HStack(spacing: Space.md) {
            Image(systemName: "arrow.triangle.2.circlepath")
                .font(.title2)
                .foregroundStyle(Palette.accentText)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Space.xs) {
                Text("Egg of Time \(latest.version) is available")
                    .font(.headline)
                Text("Saves, settings and mods stay.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: Space.lg)
            Button("What's New") { model.showReleaseNotes = true }
                .buttonStyle(.borderless)
            Button("Update") { model.startInstall(updating: profile) }
                .help("Update this profile to Egg of Time \(latest.version)")
        }
        .padding(Space.lg)
        .frame(maxWidth: 560)
        .cardBackground(Radius.banner)
    }
}

struct GameReleaseNotesSheet: View {
    @Environment(\.dismiss) private var dismiss
    let notes: [UpdateCheck.Notes]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: Space.xs) {
                Text("What's New in Egg of Time")
                    .font(.title2.bold())
            }
            .padding(Space.lg)
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: Space.lg) {
                    ForEach(notes, id: \.version) { item in
                        VStack(alignment: .leading, spacing: Space.sm) {
                            HStack {
                                Text("Version \(item.version)")
                                    .font(.headline)
                                Spacer()
                                if let page = item.page {
                                    Link("GitHub", destination: page)
                                        .font(.callout)
                                }
                            }
                            ForEach(Array(ReleaseNotes.blocks(item.body).enumerated()), id: \.offset) { _, block in
                                switch block {
                                case .heading(let text):
                                    Text(text).font(.subheadline.bold()).padding(.top, Space.xs)
                                case .paragraph(let text):
                                    Text(text).font(.callout).foregroundStyle(.secondary)
                                case .bullet(let text):
                                    HStack(alignment: .top, spacing: Space.sm) {
                                        Text("•").foregroundStyle(.secondary)
                                        Text(text).font(.callout)
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(Space.lg)
            }
            Divider()
            HStack {
                Spacer()
                Button("Done") { dismiss() }
                    .keyboardShortcut(.defaultAction)
            }
            .padding(Space.lg)
        }
        .frame(width: 520, height: 480)
    }
}

struct ProfileSummary: View {
    @Environment(AppModel.self) private var model
    let profile: Profile

    var body: some View {
        @Bindable var model = model
        VStack(spacing: Space.xxl) {
            VStack(spacing: Space.sm) {
                if let logo = model.gameArt.logo {
                    ArtImage(url: logo, maxPixels: 900)
                        .frame(maxWidth: 360, maxHeight: 120)
                        .shadow(color: .black.opacity(0.35), radius: 8, y: 2)
                        .accessibilityLabel(Game.name)
                    if profile.name != Game.name {
                        Text(profile.name)
                            .font(.title2.bold())
                            .accessibilityAddTraits(.isHeader)
                    }
                } else {
                    Text(profile.name)
                        .font(.largeTitle.bold())
                        .accessibilityAddTraits(.isHeader)
                }
                Text("Egg of Time \(profile.gameVersion)")
                    .foregroundStyle(.secondary)
            }
            if let latest = model.latestRelease, model.hasUpdate(for: profile), !model.isPlaying, model.install == nil {
                UpdateBanner(profile: profile, latest: latest)
            }
            playControls
            VStack(spacing: Space.sm) {
                if !GameLaunch.isCompiled(gameFolder: profile.gameFolder), !model.isPlaying {
                    Text("First launch compiles the game from your ROM (a couple of minutes). Later starts take two seconds.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 460)
                }
                Text(PlayStats.summary(lastPlayed: profile.lastPlayedAt, playTime: profile.playTime))
                    .font(.callout)
                    .foregroundStyle(.secondary)
                AchievementsRow()
                if let failure = model.lastGameFailure, failure.profile == profile.uuid, !model.isPlaying {
                    FailureBanner(failure: failure)
                }
                if let failure = model.playFailure, !model.isPlaying {
                    Label(failure.message, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                        .multilineTextAlignment(.center)
                    if failure.needsROM {
                        Button("Choose…") { model.forceWelcome = true; model.showChooser = true }
                    }
                }
                HStack(spacing: Space.lg) {
                    Button("Saves…") { model.backupsFor = profile }
                    Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([profile.gameFolder]) }
                    if let manual = model.gameArt.manual {
                        Button("Manual") { NSWorkspace.shared.open(manual) }
                            .help("Open the game's manual from your media folder")
                    }
                }
                .buttonStyle(.borderless)
            }
        }
        .padding(Space.section)
        .modifier(ScrollsWhenTall())
        .confirmationDialog("Stop the game?", isPresented: $model.confirmStop) {
            Button("Stop", role: .destructive) { model.stopGame() }
            Button("Keep Playing", role: .cancel) {}
        } message: {
            Text("Progress since your last save is lost.")
        }
        .sheet(item: $model.logSheet) { item in
            GameLogSheet(log: item.log, profileName: item.profileName, parser: GameReport.parser)
        }
        .sheet(isPresented: Bindable(model.achievements).shown) {
            AchievementsSheet()
        }
        .sheet(isPresented: $model.showReleaseNotes) {
            if let latest = model.latestRelease {
                GameReleaseNotesSheet(notes: latest.notes(since: profile.gameVersion))
            }
        }
        .onChange(of: model.lastGameFailure) { _, failure in
            if failure != nil { AccessibilityNotification.Announcement(String(localized: "The game stopped unexpectedly")).post() }
        }
        .onChange(of: model.playFailure) { _, failure in
            if let failure { AccessibilityNotification.Announcement(failure.message).post() }
        }
    }

    @ViewBuilder var playControls: some View {
        if let startedAt = model.playStartedAt {
            VStack(spacing: Space.sm) {
                HStack(spacing: Space.md) {
                    Button("Playing…", systemImage: "gamecontroller.fill") {}
                        .buttonStyle(.borderedProminent)
                        .controlSize(.extraLarge)
                        .disabled(true)
                    Button("Stop") { model.confirmStop = true }
                        .controlSize(.extraLarge)
                        .help("Stop the game (⌘.)")
                }
                TimelineView(.periodic(from: startedAt, by: 1)) { context in
                    Text(PlayStats.clock(context.date.timeIntervalSince(startedAt)))
                        .font(.title3.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .accessibilityLabel(Text("Playing for \(PlayStats.playTime(context.date.timeIntervalSince(startedAt)))"))
                }
            }
        } else {
            Button("Play", systemImage: "play.fill") { Task { await model.play() } }
                .buttonStyle(.borderedProminent)
                .controlSize(.extraLarge)
                .keyboardShortcut(.defaultAction)
                .help("Start Chrono Trigger (⌘R)")
        }
    }
}

struct FailureBanner: View {
    @Environment(AppModel.self) private var model
    let failure: GameFailure

    var body: some View {
        VStack(alignment: .leading, spacing: Space.md) {
            Label {
                VStack(alignment: .leading, spacing: Space.xs) {
                    Text("The game stopped unexpectedly")
                        .font(.headline)
                    Text("It quit with code \(failure.status).")
                        .foregroundStyle(.secondary)
                    if let error = model.reportError {
                        Text(error).foregroundStyle(.orange)
                    }
                }
            } icon: {
                Image(systemName: "exclamationmark.triangle.fill")
                    .symbolRenderingMode(.multicolor)
            }
            HStack(spacing: Space.md) {
                Button("Show Log") { model.showGameLog() }
                    .help("Read what Egg of Time wrote before it stopped")
                Button("Report a Problem") { model.reportProblem() }
                    .help("Save the log and settings to a zip on your Desktop, without your ROM")
            }
            .padding(.leading, Space.xxl)
        }
        .padding(Space.lg)
        .frame(width: 480, alignment: .leading)
        .background(.background.secondary, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Radius.card, style: .continuous).strokeBorder(.separator, lineWidth: 1))
        .accessibilityElement(children: .contain)
    }
}

enum PlayStats {
    static func summary(lastPlayed: Date?, playTime: Double) -> String {
        guard let lastPlayed else { return String(localized: "Never played") }
        let when = lastPlayed.formatted(.relative(presentation: .named).locale(.app))
        return String(localized: "Last played \(when) · \(Self.playTime(playTime)) in total")
    }

    static func lastPlayed(_ date: Date?) -> String {
        date.map { $0.formatted(.relative(presentation: .named).locale(.app)) } ?? String(localized: "Never")
    }

    static func playTime(_ seconds: Double) -> String {
        seconds < 60 ? String(localized: "less than a minute")
            : Duration.seconds(seconds).formatted(.units(allowed: [.hours, .minutes], width: .abbreviated).locale(.app))
    }

    static func clock(_ seconds: Double) -> String {
        Duration.seconds(max(0, seconds)).formatted(.time(pattern: .hourMinuteSecond))
    }
}

struct LogPage: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        LogViewer(model: model.logViewer, options: LogViewerOptions(
            emptyTitle: String(localized: "No Activity Yet"),
            emptyMessage: String(localized: "What Chrono Launcher Plus does is written here: installs, updates, and each time the game starts or stops.")
        ))
        .navigationTitle("Log")
    }
}

enum SeedData {
    static func addIfRequested(model: AppModel) {
        guard TestRun.isSeeded() else { return }
        if model.rom == nil {
            let url = URL(fileURLWithPath: "/Users/Shared/ROMs/Chrono Trigger (USA) (En,Fr).zip")
            model.context.insert(RomSource(rom: ROMCheck.ROM(url: url, region: .usa, kind: .zip, member: "Chrono Trigger (USA) (En,Fr).nds", sha1: RomRegion.usa.sha1)))
            try? model.context.save()
        }
        if model.profiles.isEmpty {
            let main = Profile(name: "Chrono Trigger", gameVersion: "1.7.1")
            main.installedAt = Date(timeIntervalSince1970: 1_795_200_000)
            main.lastPlayedAt = Date.now.addingTimeInterval(-2 * 3600)
            main.playTime = 14_700
            model.context.insert(main)
            let ngPlus = Profile(name: "New Game+", gameVersion: "1.7.0")
            ngPlus.installedAt = Date(timeIntervalSince1970: 1_794_500_000)
            ngPlus.lastPlayedAt = Date.now.addingTimeInterval(-4 * 86400)
            ngPlus.playTime = 36_400
            model.context.insert(ngPlus)
            try? model.context.save()
            // Mark main profile as compiled for clean Play page snapshots.
            let dylib = main.gameFolder.appending(path: "game/eggoftime_game.dylib")
            try? FileManager.default.createDirectory(at: dylib.deletingLastPathComponent(), withIntermediateDirectories: true)
            FileManager.default.createFile(atPath: dylib.path, contents: Data())
        }
        addPlaceholderArt()
        model.refreshArt()
        let log = model.log
        log.post(.info, "ROM accepted (USA): Chrono Trigger (USA) (En,Fr).zip", source: "ROM")
        log.post(.info, "Installed Egg of Time 1.7.1 as Chrono Trigger", source: "Install")
        log.post(.info, "Starting Chrono Trigger (Egg of Time 1.7.1)", source: "Play")
    }

    static func addPlaceholderArt() {
        let root = DataFolder.url.appending(path: "SeedArt/nds", directoryHint: .isDirectory)
        let name = Game.releaseNames[0]
        let hue = (NSColor(red: 0.06, green: 0.20, blue: 0.44, alpha: 1), NSColor(red: 0.08, green: 0.54, blue: 0.72, alpha: 1))
        writePNG(size: NSSize(width: 1600, height: 900), to: root.appending(path: "fanart/\(name).png")) { rect in
            NSGradient(starting: hue.0, ending: hue.1)?.draw(in: rect, angle: 30)
            NSColor.white.withAlphaComponent(0.10).setFill()
            for i in 0..<12 { NSBezierPath(ovalIn: NSRect(x: CGFloat(i * 135), y: CGFloat((i * 197) % 700), width: 90, height: 90)).fill() }  // grid: ok drawing placeholder art, not layout
        }
        writePNG(size: NSSize(width: 900, height: 260), to: root.appending(path: "logos/\(name).png")) { rect in
            let text = NSAttributedString(string: "CHRONO TRIGGER", attributes: [
                .font: NSFont.systemFont(ofSize: 78, weight: .black), .foregroundColor: NSColor.white])
            let size = text.size()
            text.draw(at: NSPoint(x: (rect.width - size.width) / 2, y: (rect.height - size.height) / 2))
        }
        writePNG(size: NSSize(width: 300, height: 300), to: root.appending(path: "2dboxes/\(name).png")) { rect in
            NSGradient(starting: hue.1, ending: hue.0)?.draw(in: NSBezierPath(roundedRect: rect.insetBy(dx: 20, dy: 20), xRadius: 30, yRadius: 30), angle: 90)
        }
    }

    private static func writePNG(size: NSSize, to url: URL, draw: @escaping (NSRect) -> Void) {
        guard !FileManager.default.fileExists(atPath: url.path) else { return }
        let image = NSImage(size: size, flipped: false) { rect in draw(rect); return true }
        guard let tiff = image.tiffRepresentation, let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) else { return }
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? png.write(to: url)
    }

    static func gameLog() -> URL {
        let folder = DataFolder.url.appending(path: "Logs/seed", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = folder.appending(path: "2026-12-05T13-30-00.log")
        try? """
        [INFO] Egg of Time v1.7.1 starting
        [INFO] ROM: YQUE (USA) verified
        [INFO] Loaded game/eggoftime_game.dylib
        [INFO] Saved rom/CT.sav

        """.write(to: file, atomically: true, encoding: .utf8)
        return file
    }
}
