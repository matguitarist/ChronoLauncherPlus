import ControllerKit
import Foundation

extension ControlsConfig.Action: Codable, CodingKeyRepresentable {
    /// The launcher's and the game's extras, which may share a button with one of the DS's: Exit Game starts on Select's.
    public var isShortcut: Bool { [.fastforward, .savestate, .loadstate, .exitgame].contains(self) }
}

extension ControlsConfig {
    /// A controller's buttons.
    public typealias Pads = [Action: String]

    /// The button one of controls.ini's names means; nil for none. The game is built with SDL3, whose names are places:
    /// "a" is the bottom button on every controller, a Switch's too.
    public static func button(_ name: String) -> ControllerButton? {
        ControllerButton(sdlSource: name.hasSuffix("trigger") ? name + "+" : name, byLabel: false)
    }

    public static func name(of button: ControllerButton) -> String {
        let source = button.sdlSource(byLabel: false)
        return source.hasSuffix("+") ? String(source.dropLast()) : source
    }

    /// The launcher's own: each controller model's buttons. The game reads only controls.ini.
    public static func controllersFile(in gameFolder: URL) -> URL { gameFolder.appending(path: "controllers.json") }

    /// A profile without the file starts from its controls.ini, so nobody's buttons change.
    public static func controllerPads(in gameFolder: URL) -> PerController<Pads> {
        .load(from: controllersFile(in: gameFolder)) ?? PerController(shared: load(from: file(in: gameFolder)).pads)
    }

    /// Saves every controller's buttons, and gives the game those of `controller`, or of the last one used without one.
    public static func write(controllerPads: PerController<Pads>, in gameFolder: URL, controller: ConnectedController?) throws {
        var pads = controllerPads
        pads.use(controller)
        try FileManager.default.createDirectory(at: gameFolder, withIntermediateDirectories: true)
        try pads.save(to: controllersFile(in: gameFolder))
        var config = load(from: file(in: gameFolder))
        config.pads = pads.lastUsedValue
        try config.save(to: file(in: gameFolder))
    }

    /// Before the game starts: controls.ini gets the buttons of the controller in use. A profile whose buttons were
    /// never changed has no file, and is left as it is.
    public static func prepareLaunch(in gameFolder: URL, controller: ConnectedController?) throws {
        guard let pads = PerController<Pads>.load(from: controllersFile(in: gameFolder)) else { return }
        try write(controllerPads: pads, in: gameFolder, controller: controller)
    }
}

extension ControlsConfig.Pads {
    /// Assigns a controller button. Among the DS's buttons, the one that had it gets the old one, so one press never
    /// plays two. A shortcut may share a button.
    public mutating func assign(_ button: ControllerButton?, to action: ControlsConfig.Action) {
        let name = button.map(ControlsConfig.name) ?? "none"
        guard !action.isShortcut else { return self[action] = name }
        var buttons = filter { !$0.key.isShortcut }
        buttons.trade(name, to: action, unassigned: "none")
        merge(buttons) { $1 }
    }
}
