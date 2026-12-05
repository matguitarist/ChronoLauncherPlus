import Foundation

/// Reads and writes Egg of Time's `controls.ini` (SDL3 scancode names and gamepad button/axis names).
public struct ControlsConfig: Equatable, Sendable {
    public enum Action: String, CaseIterable, Identifiable, Sendable {
        case a, b, x, y, l, r, start, select, up, down, left, right
        case fastforward, savestate, loadstate, exitgame

        public var id: String { rawValue }

        public var defaultKey: String {
            switch self {
            case .a: "X"
            case .b: "Z"
            case .x: "S"
            case .y: "A"
            case .l: "Q"
            case .r: "W"
            case .start: "Return"
            case .select: "Backspace"
            case .up: "Up"
            case .down: "Down"
            case .left: "Left"
            case .right: "Right"
            case .fastforward: "Left Shift"
            case .savestate: "none"
            case .loadstate: "none"
            case .exitgame: "Escape"
            }
        }

        public var defaultPad: String {
            switch self {
            case .a: "b"
            case .b: "a"
            case .x: "y"
            case .y: "x"
            case .l: "leftshoulder"
            case .r: "rightshoulder"
            case .start: "start"
            case .select: "back"
            case .up: "dpup"
            case .down: "dpdown"
            case .left: "dpleft"
            case .right: "dpright"
            case .fastforward: "righttrigger"
            case .savestate: "none"
            case .loadstate: "none"
            case .exitgame: "back"
            }
        }
    }

    public enum ButtonIcons: String, CaseIterable, Identifiable, Sendable {
        case auto, nintendo, xbox, playstation, steam
        public var id: String { rawValue }
    }

    /// Known SDL3 gamepad button / trigger names accepted by Egg of Time's `controls.c`.
    public static let padChoices: [(id: String, label: String)] = [
        ("none", "None"),
        ("a", "South (B / A / Cross)"),
        ("b", "East (A / B / Circle)"),
        ("x", "West (Y / X / Square)"),
        ("y", "North (X / Y / Triangle)"),
        ("leftshoulder", "L1 / LB"),
        ("rightshoulder", "R1 / RB"),
        ("lefttrigger", "L2 / LT"),
        ("righttrigger", "R2 / RT"),
        ("start", "Start / Options"),
        ("back", "Select / Back"),
        ("dpup", "D-Pad Up"),
        ("dpdown", "D-Pad Down"),
        ("dpleft", "D-Pad Left"),
        ("dpright", "D-Pad Right"),
        ("leftstick", "L3"),
        ("rightstick", "R3"),
    ]

    public var keys: [Action: String]
    public var pads: [Action: String]
    public var icons: ButtonIcons

    public init() {
        keys = Dictionary(uniqueKeysWithValues: Action.allCases.map { ($0, $0.defaultKey) })
        pads = Dictionary(uniqueKeysWithValues: Action.allCases.map { ($0, $0.defaultPad) })
        icons = .auto
    }

    public static func file(in gameFolder: URL) -> URL {
        gameFolder.appending(path: "controls.ini")
    }

    public static func load(from url: URL) -> ControlsConfig {
        guard let text = try? String(contentsOf: url, encoding: .utf8) else { return ControlsConfig() }
        return parse(text)
    }

    public static func parse(_ text: String) -> ControlsConfig {
        var cfg = ControlsConfig()
        for raw in text.replacingOccurrences(of: "\r\n", with: "\n").split(separator: "\n", omittingEmptySubsequences: true) {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.isEmpty || line.hasPrefix("#") || line.hasPrefix(";") { continue }
            guard let eq = line.firstIndex(of: "=") else { continue }
            let lhs = line[..<eq].trimmingCharacters(in: .whitespaces).lowercased()
            let val = line[line.index(after: eq)...].trimmingCharacters(in: .whitespaces)
            if lhs == "icons", let icon = ButtonIcons(rawValue: val.lowercased()) {
                cfg.icons = icon
                continue
            }
            if lhs.hasPrefix("key."), let act = Action(rawValue: String(lhs.dropFirst(4))) {
                cfg.keys[act] = val
            } else if lhs.hasPrefix("pad."), let act = Action(rawValue: String(lhs.dropFirst(4))) {
                cfg.pads[act] = val.lowercased()
            }
        }
        return cfg
    }

    public func serialize() -> String {
        var lines = ["# Egg of Time controls (System Settings > Controls): SDL key and gamepad button names, or none"]
        lines.append("icons = \(icons.rawValue)")
        for action in Action.allCases {
            lines.append("key.\(action.rawValue) = \(keys[action] ?? action.defaultKey)")
        }
        for action in Action.allCases {
            lines.append("pad.\(action.rawValue) = \(pads[action] ?? action.defaultPad)")
        }
        return lines.joined(separator: "\n") + "\n"
    }

    public func save(to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(serialize().utf8).write(to: url, options: .atomic)
    }

    public static func padLabel(for id: String) -> String {
        padChoices.first { $0.id == id }?.label ?? id
    }
}
