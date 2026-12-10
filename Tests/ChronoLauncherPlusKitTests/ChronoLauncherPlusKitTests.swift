import ChronoLauncherPlusKit
import Foundation
import Testing

@Suite("ChronoLauncherPlusKit")
struct ChronoLauncherPlusKitTests {
    @Test("NDS header title and game code parsing")
    func romHeaderParsing() {
        var data = Data(count: 64)
        let title = Data("CHRONO TRIG\0".utf8)
        let code = Data("YQUE".utf8)
        data.replaceSubrange(0..<12, with: title)
        data.replaceSubrange(12..<16, with: code)
        #expect(ROMCheck.readHeaderTitle(from: data) == "CHRONO TRIG")
        #expect(ROMCheck.readGameCode(from: data) == "YQUE")
    }

    @Test("ROMCheck rejects wrong size")
    func romWrongSize() {
        let tiny = Data(repeating: 0, count: 1024)
        #expect(throws: ROMCheck.Problem.wrongSize) {
            _ = try ROMCheck.verify(data: tiny)
        }
    }

    @Test("eggoftime.ini round-trip preserves known and unknown keys")
    func gameSettingsRoundTrip() {
        let input = """
        # Egg of Time settings
        window = fullscreen
        layout = stacked
        aspect = ultrawide
        zoom = 85
        resolution = 4
        fps = 120
        vsync = off
        filter = lcd
        color = strong
        fillsides = on
        minimap = on
        minimapsize = small
        minimapbg = shadow
        language = french
        skiplogos = on
        skipintro = on
        mods = off
        ffmusic = normal
        ffsound = music
        cheatexp = 4
        cheattp = 2
        cheathp = on
        cheatmp = on
        cheatgold = on
        custom_future_key = hello
        """
        let parsed = GameSettings.parse(input)
        #expect(parsed.windowMode == .fullscreen)
        #expect(parsed.layout == .stacked)
        #expect(parsed.aspect == .ultrawide)
        #expect(parsed.zoom == .eightyFive)
        #expect(parsed.resolution == .x4)
        #expect(parsed.fps == .fps120)
        #expect(parsed.vsync == false)
        #expect(parsed.filter == .lcd)
        #expect(parsed.color == .strong)
        #expect(parsed.fillSides == true)
        #expect(parsed.minimap == true)
        #expect(parsed.minimapSize == .small)
        #expect(parsed.minimapBackground == .shadow)
        #expect(parsed.language == .french)
        #expect(parsed.skipLogos == true)
        #expect(parsed.skipIntro == true)
        #expect(parsed.modsEnabled == false)
        #expect(parsed.ffMusic == .normal)
        #expect(parsed.ffSound == .music)
        #expect(parsed.cheatExp == .x4)
        #expect(parsed.cheatTp == .x2)
        #expect(parsed.cheatHp == true)
        #expect(parsed.cheatMp == true)
        #expect(parsed.cheatGold == true)

        let serialized = parsed.serialize()
        #expect(serialized.contains("custom_future_key = hello"))
        #expect(GameSettings.parse(serialized) == parsed)
    }

    @Test("controls.ini round-trip")
    func controlsRoundTrip() {
        var cfg = ControlsConfig()
        cfg.icons = .nintendo
        cfg.keys[.a] = "Space"
        cfg.keys[.savestate] = "F5"
        cfg.pads[.fastforward] = "lefttrigger"
        let reparsed = ControlsConfig.parse(cfg.serialize())
        #expect(reparsed == cfg)
    }

    @Test("SaveImport normalizes raw 64 KiB .sav and DeSmuME .dsv")
    func saveImportNormalization() throws {
        let raw = Data(repeating: 0x5A, count: SaveImport.size)
        #expect(try SaveImport.normalize(data: raw) == raw)

        var dsv = raw
        dsv.append(Data("|-DESMUME SAVE-|padding".utf8))
        #expect(try SaveImport.normalize(data: dsv) == raw)

        let empty = Data(repeating: 0xFF, count: SaveImport.size)
        #expect(throws: SaveImport.Problem.empty) {
            _ = try SaveImport.normalize(data: empty)
        }

        let short = Data(repeating: 1, count: 1024)
        #expect(throws: SaveImport.Problem.wrongSize(1024)) {
            _ = try SaveImport.normalize(data: short)
        }
    }

    @Test("ProfileName cleaning and copy numbering")
    func profileNameRules() {
        #expect(ProfileName.clean("  New   Game+ \n ", fallback: "Chrono Trigger") == "New Game+")
        #expect(ProfileName.clean("   ", fallback: "Chrono Trigger") == "Chrono Trigger")
        #expect(ProfileName.copy(of: "Chrono Trigger", existing: ["Chrono Trigger", "Chrono Trigger Copy"], suffix: "Copy") == "Chrono Trigger Copy 2")
    }

    @Test("GameReport excludes ROMs and RetroAchievements credentials")
    func reportExcludesSensitiveFiles() throws {
        let dir = FileManager.default.temporaryDirectory.appending(path: "ChronoReportTest-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: dir) }
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try Data("ok".utf8).write(to: dir.appending(path: "eggoftime.log"))
        try Data("token = secret".utf8).write(to: dir.appending(path: "retroachievements.ini"))
        try Data("rom".utf8).write(to: dir.appending(path: "CT.nds"))
        let files = GameReport.files(game: dir, sessionLog: nil)
        #expect(files.map(\.lastPathComponent) == ["eggoftime.log"])
    }

    @Test("A problem report zips two logs of the same name and never the token or a save")
    func reportZip() async throws {
        let fm = FileManager.default
        let dir = fm.temporaryDirectory.appending(path: "ChronoReportZip-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? fm.removeItem(at: dir) }
        try fm.createDirectory(at: dir.appending(path: "game"), withIntermediateDirectories: true)
        let first = dir.appending(path: "build.log"), second = dir.appending(path: "game/build.log")
        let token = dir.appending(path: "retroachievements.ini"), save = dir.appending(path: "CT.sav")
        for url in [first, second, token, save] { try Data("x".utf8).write(to: url) }
        let zip = try await GameReport.makeZip(files: [first, second, token, save], about: "about", in: dir)
        let listing = Process()
        listing.executableURL = URL(fileURLWithPath: "/usr/bin/zipinfo")
        listing.arguments = ["-1", zip.path]
        let pipe = Pipe()
        listing.standardOutput = pipe
        try listing.run()
        listing.waitUntilExit()
        let names = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self).split(separator: "\n").map(String.init)
        #expect(Set(names) == ["about.txt", "build.log", "build 2.log"])
    }

    @Test("ReleaseNotes splits headings, paragraphs, and bullets")
    func releaseNotesParsing() {
        let md = """
        ## Fixes
        - Fixed tearing on macOS
          when vsync is off
        Thanks for playing!
        """
        let blocks = ReleaseNotes.blocks(md)
        #expect(blocks == [
            .heading("Fixes"),
            .bullet("Fixed tearing on macOS when vsync is off"),
            .paragraph("Thanks for playing!"),
        ])
    }

    @Test("RetroArchFilter scans GLSL and Slang shaders in mods/shaders")
    func retroArchShaderScanning() throws {
        let dir = FileManager.default.temporaryDirectory.appending(path: "ChronoShadersTest-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: dir) }
        let glslPreset = dir.appending(path: "mods/shaders/glsl/crt/crt-lottes.glslp")
        let glslSub = dir.appending(path: "mods/shaders/glsl/crt/shaders/crt-lottes.glsl")
        let slangPreset = dir.appending(path: "mods/shaders/slang/crt/crt-royale.slangp")
        try FileManager.default.createDirectory(at: glslSub.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: slangPreset.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("shaders = 1".utf8).write(to: glslPreset)
        try Data("void main() {}".utf8).write(to: glslSub)
        try Data("shaders = 1".utf8).write(to: slangPreset)

        let found = RetroArchFilter.installedShaders(in: dir)
        #expect(found.map(\.key) == ["glsl/crt/crt-lottes.glslp", "slang/crt/crt-royale.slangp"])
        #expect(found.first?.label == "CRT-Lottes")
        #expect(found.last?.isSlang == true)
    }

    @Test("LocalAchievements parses local_achievements.ini and ignores unknown ids")
    func localAchievementsParsing() {
        let ini = """
        story_yakra = 1765000000
        ending01 = 1765003600
        unknown_id = 1765009999
        """
        let progress = LocalAchievements.parse(ini)
        #expect(progress.totalCount == 31)
        #expect(progress.unlockedCount == 2)
        #expect(progress.unlockedPoints == 15)
        #expect(progress.unlocked["story_yakra"] == Date(timeIntervalSince1970: 1_765_000_000))
        #expect(progress.unlocked["unknown_id"] == nil)
    }

    @Test("GameSettings preserves fontbig and fontsmall")
    func fontSizeRoundTrip() {
        var s = GameSettings()
        s.fontBig = "10.5"
        s.fontSmall = "7"
        let reparsed = GameSettings.parse(s.serialize())
        #expect(reparsed.fontBig == "10.5")
        #expect(reparsed.fontSmall == "7")
    }
}

@Test("Adding a mod again that fails to copy keeps the mod that was there")
func aFailedModCopyKeepsTheOldMod() throws {
    let fm = FileManager.default
    let dir = fm.temporaryDirectory.appending(path: "chrono-mod-\(UUID().uuidString)", directoryHint: .isDirectory)
    let source = dir.appending(path: "Incoming/Translation", directoryHint: .isDirectory)
    let unreadable = source.appending(path: "zz-unreadable")
    defer {
        try? fm.setAttributes([.posixPermissions: 0o644], ofItemAtPath: unreadable.path)
        try? fm.removeItem(at: dir)
    }
    let game = dir.appending(path: "Profiles/one/game", directoryHint: .isDirectory)
    let old = ModFiles.folder(for: .translation, in: game).appending(path: "Translation", directoryHint: .isDirectory)
    try fm.createDirectory(at: old, withIntermediateDirectories: true)
    try Data("mine".utf8).write(to: old.appending(path: "text.ini"))
    try fm.createDirectory(at: source, withIntermediateDirectories: true)
    try Data("a".utf8).write(to: source.appending(path: "a.txt"))
    try Data("z".utf8).write(to: unreadable)
    try fm.setAttributes([.posixPermissions: 0o000], ofItemAtPath: unreadable.path)
    #expect(throws: (any Error).self) { try ModFiles.add(source, to: .translation, in: game) }
    #expect((try? String(contentsOf: old.appending(path: "text.ini"), encoding: .utf8)) == "mine")
    #expect(try fm.contentsOfDirectory(atPath: ModFiles.folder(for: .translation, in: game).path) == ["Translation"])
}

@Test("Adding a mod again replaces it and leaves nothing beside it")
func addingAModAgainReplacesIt() throws {
    let fm = FileManager.default
    let dir = fm.temporaryDirectory.appending(path: "chrono-mod-\(UUID().uuidString)", directoryHint: .isDirectory)
    defer { try? fm.removeItem(at: dir) }
    let game = dir.appending(path: "Profiles/one/game", directoryHint: .isDirectory)
    let source = dir.appending(path: "Incoming/music.pcm")
    try fm.createDirectory(at: source.deletingLastPathComponent(), withIntermediateDirectories: true)
    try Data("v1".utf8).write(to: source)
    let dst = try ModFiles.add(source, to: .music, in: game)
    try Data("v2".utf8).write(to: source)
    #expect(try ModFiles.add(source, to: .music, in: game) == dst)
    #expect((try? String(contentsOf: dst, encoding: .utf8)) == "v2")
    #expect(try fm.contentsOfDirectory(atPath: ModFiles.folder(for: .music, in: game).path) == ["music.pcm"])
}
