import Foundation

/// Reads and writes Egg of Time's `eggoftime.ini` (plain `key = value` lines), preserving unknown keys.
public struct GameSettings: Equatable, Sendable {
    public enum WindowMode: String, CaseIterable, Identifiable, Sendable {
        case windowed, borderless, fullscreen
        public var id: String { rawValue }
    }

    public enum ScreenLayout: String, CaseIterable, Identifiable, Sendable {
        case top, stacked, side, bottom
        public var id: String { rawValue }
    }

    public enum AspectRatio: String, CaseIterable, Identifiable, Sendable {
        case original, fiveThree = "5x3", sixteenNine = "16x9", ultrawide, fit
        public var id: String { rawValue }
    }

    public enum ZoomOut: String, CaseIterable, Identifiable, Sendable {
        case off, ninety = "90", eightyFive = "85", seventySeven = "77"
        public var id: String { rawValue }
    }

    public enum Resolution: String, CaseIterable, Identifiable, Sendable {
        case auto, x1 = "1", x2 = "2", x3 = "3", x4 = "4", x5 = "5", x6 = "6", x7 = "7", x8 = "8", x9 = "9", x10 = "10", x11 = "11"
        public var id: String { rawValue }
    }

    public enum Framerate: String, CaseIterable, Identifiable, Sendable {
        case fps30 = "30", fps60 = "60", fps90 = "90", fps120 = "120", fps144 = "144", unlimited
        public var id: String { rawValue }
    }

    public enum GraphicsFilter: String, CaseIterable, Identifiable, Sendable {
        case pixel, sharp, smooth, lcd
        public var id: String { rawValue }
    }

    public enum ColorMode: String, CaseIterable, Identifiable, Sendable {
        case ds, light, moderate, strong
        public var id: String { rawValue }
    }

    public enum MinimapSize: String, CaseIterable, Identifiable, Sendable {
        case big, medium, small
        public var id: String { rawValue }
    }

    public enum MinimapBackground: String, CaseIterable, Identifiable, Sendable {
        case off, on, shadow
        public var id: String { rawValue }
    }

    public enum FastForwardMusic: String, CaseIterable, Identifiable, Sendable {
        case fast, normal
        public var id: String { rawValue }
    }

    public enum FastForwardSound: String, CaseIterable, Identifiable, Sendable {
        case all, music
        public var id: String { rawValue }
    }

    public enum Multiplier: String, CaseIterable, Identifiable, Sendable {
        case off, x2 = "2", x4 = "4", x8 = "8", x10 = "10"
        public var id: String { rawValue }
    }

    public enum GameLanguage: String, CaseIterable, Identifiable, Sendable {
        case english, french, japanese
        public var id: String { rawValue }
    }

    /// Font sizes accepted by Egg of Time (`fontbig` / `fontsmall`) for custom fonts in `mods/graphics/fonts/`.
    public static let fontSizes: [String] = [
        "default", "3", "3.5", "4", "4.5", "5", "5.5", "6", "6.5", "7", "7.5", "8",
        "8.5", "9", "9.5", "10", "10.5", "11", "11.5", "12", "12.5", "13", "13.5", "14",
    ]

    // Display
    public var windowMode: WindowMode = .borderless
    public var layout: ScreenLayout = .top
    public var aspect: AspectRatio = .sixteenNine
    public var zoom: ZoomOut = .off
    public var resolution: Resolution = .auto
    public var fps: Framerate = .fps60
    public var vsync: Bool = true
    public var filter: GraphicsFilter = .sharp
    /// `off`, or a relative shader key under `mods/shaders/` (e.g. `glsl/crt/crt-lottes.glslp`).
    public var shader: String = "off"
    public var color: ColorMode = .light
    public var fillSides: Bool = false
    public var minimap: Bool = false
    public var minimapSize: MinimapSize = .medium
    public var minimapBackground: MinimapBackground = .on
    public var fontBig: String = "default"
    public var fontSmall: String = "default"

    // Gameplay & Audio
    public var language: GameLanguage = .english
    public var skipLogos: Bool = false
    public var skipIntro: Bool = false
    public var modsEnabled: Bool = true
    public var ffMusic: FastForwardMusic = .fast
    public var ffSound: FastForwardSound = .all

    // Cheats
    public var cheatExp: Multiplier = .off
    public var cheatTp: Multiplier = .off
    public var cheatHp: Bool = false
    public var cheatMp: Bool = false
    public var cheatGold: Bool = false

    /// Unrecognized lines/keys kept intact when saving back.
    var extra: [(String, String)] = []

    public init() {}

    public static func file(in gameFolder: URL) -> URL {
        gameFolder.appending(path: "eggoftime.ini")
    }

    public static func load(from url: URL) -> GameSettings {
        guard let text = try? String(contentsOf: url, encoding: .utf8) else { return GameSettings() }
        return parse(text)
    }

    public static func parse(_ text: String) -> GameSettings {
        var s = GameSettings()
        for raw in text.replacingOccurrences(of: "\r\n", with: "\n").split(separator: "\n", omittingEmptySubsequences: true) {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.isEmpty || line.hasPrefix("#") || line.hasPrefix(";") { continue }
            guard let eq = line.firstIndex(of: "=") else { continue }
            let key = line[..<eq].trimmingCharacters(in: .whitespaces).lowercased()
            let val = line[line.index(after: eq)...].trimmingCharacters(in: .whitespaces).lowercased()
            switch key {
            case "window": if let v = WindowMode(rawValue: val) { s.windowMode = v }
            case "layout": if let v = ScreenLayout(rawValue: val) { s.layout = v }
            case "aspect": if let v = AspectRatio(rawValue: val) { s.aspect = v }
            case "zoom": if let v = ZoomOut(rawValue: val) { s.zoom = v }
            case "resolution": if let v = Resolution(rawValue: val) { s.resolution = v }
            case "fps": if let v = Framerate(rawValue: val) { s.fps = v }
            case "vsync": s.vsync = val == "on" || val == "1" || val == "yes"
            case "filter": if let v = GraphicsFilter(rawValue: val) { s.filter = v }
            case "shader":
                let rawVal = line[line.index(after: eq)...].trimmingCharacters(in: .whitespaces)
                s.shader = rawVal.isEmpty ? "off" : rawVal
            case "color": if let v = ColorMode(rawValue: val) { s.color = v }
            case "fillsides": s.fillSides = val == "on" || val == "1" || val == "yes"
            case "minimap": s.minimap = val == "on" || val == "1" || val == "yes"
            case "minimapsize": if let v = MinimapSize(rawValue: val) { s.minimapSize = v }
            case "minimapbg": if let v = MinimapBackground(rawValue: val) { s.minimapBackground = v }
            case "fontbig": if fontSizes.contains(val) { s.fontBig = val }
            case "fontsmall": if fontSizes.contains(val) { s.fontSmall = val }
            case "language": if let v = GameLanguage(rawValue: val) { s.language = v }
            case "skiplogos": s.skipLogos = val == "on" || val == "1" || val == "yes"
            case "skipintro": s.skipIntro = val == "on" || val == "1" || val == "yes"
            case "mods": s.modsEnabled = val != "off" && val != "0" && val != "no"
            case "ffmusic": if let v = FastForwardMusic(rawValue: val) { s.ffMusic = v }
            case "ffsound": if let v = FastForwardSound(rawValue: val) { s.ffSound = v }
            case "cheatexp": if let v = Multiplier(rawValue: val) { s.cheatExp = v }
            case "cheattp": if let v = Multiplier(rawValue: val) { s.cheatTp = v }
            case "cheathp": s.cheatHp = val == "on" || val == "1" || val == "yes"
            case "cheatmp": s.cheatMp = val == "on" || val == "1" || val == "yes"
            case "cheatgold": s.cheatGold = val == "on" || val == "1" || val == "yes"
            default:
                let rawVal = line[line.index(after: eq)...].trimmingCharacters(in: .whitespaces)
                s.extra.append((key, rawVal))
            }
        }
        return s
    }

    public func serialize() -> String {
        var lines: [String] = [
            "# Egg of Time settings",
            "window = \(windowMode.rawValue)",
            "layout = \(layout.rawValue)",
            "aspect = \(aspect.rawValue)",
            "zoom = \(zoom.rawValue)",
            "resolution = \(resolution.rawValue)",
            "fps = \(fps.rawValue)",
            "vsync = \(vsync ? "on" : "off")",
            "filter = \(filter.rawValue)",
            "shader = \(shader)",
            "color = \(color.rawValue)",
            "fillsides = \(fillSides ? "on" : "off")",
            "minimap = \(minimap ? "on" : "off")",
            "minimapsize = \(minimapSize.rawValue)",
            "minimapbg = \(minimapBackground.rawValue)",
            "fontbig = \(fontBig)",
            "fontsmall = \(fontSmall)",
            "language = \(language.rawValue)",
            "skiplogos = \(skipLogos ? "on" : "off")",
            "skipintro = \(skipIntro ? "on" : "off")",
            "mods = \(modsEnabled ? "on" : "off")",
            "ffmusic = \(ffMusic.rawValue)",
            "ffsound = \(ffSound.rawValue)",
            "cheatexp = \(cheatExp.rawValue)",
            "cheattp = \(cheatTp.rawValue)",
            "cheathp = \(cheatHp ? "on" : "off")",
            "cheatmp = \(cheatMp ? "on" : "off")",
            "cheatgold = \(cheatGold ? "on" : "off")",
        ]
        for (k, v) in extra { lines.append("\(k) = \(v)") }
        return lines.joined(separator: "\n") + "\n"
    }

    public func save(to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(serialize().utf8).write(to: url, options: .atomic)
    }

    public static func == (lhs: GameSettings, rhs: GameSettings) -> Bool {
        lhs.serialize() == rhs.serialize()
    }
}
