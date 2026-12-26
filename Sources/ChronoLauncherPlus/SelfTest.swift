import AppKit
import AppTestKit
import ChronoLauncherPlusKit
import ControllerKit
import SwiftData

/// Self-test: exercises Chrono Launcher Plus against a /tmp store and exits 0 when every check passes.
extension SelfTest {
    static func runIfRequested(model: AppModel) {
        run {
            let before = (try? model.context.fetchCount(FetchDescriptor<Profile>())) ?? -1
            check("the database opens empty", before == 0, "\(before) profiles")
            check("the database file is in /tmp", Store.isOverridden && Store.url.path.hasPrefix("/tmp/"))

            // Log writes and reads back.
            model.log.post(.info, "selftest marker", source: "SelfTest")
            check("log file created", FileManager.default.fileExists(atPath: Store.logURL.path))

            // Settings round-trip on eggoftime.ini.
            let tmpDir = DataFolder.url.appending(path: "SelfTestProfile/game", directoryHint: .isDirectory)
            var settings = GameSettings()
            settings.aspect = .ultrawide
            settings.fps = .fps120
            settings.color = .moderate
            settings.cheatExp = .x2
            try? settings.save(to: GameSettings.file(in: tmpDir))
            let reloaded = GameSettings.load(from: GameSettings.file(in: tmpDir))
            check("eggoftime.ini round-trip", reloaded == settings)

            // Controls round-trip on controls.ini.
            var controls = ControlsConfig()
            controls.keys[.a] = "Space"
            controls.pads[.fastforward] = "lefttrigger"
            controls.icons = .nintendo
            try? controls.save(to: ControlsConfig.file(in: tmpDir))
            let reloadedControls = ControlsConfig.load(from: ControlsConfig.file(in: tmpDir))
            check("controls.ini round-trip", reloadedControls == controls)

            // Each controller keeps its own buttons, and the game gets those of the one in use.
            let unknown = ControlsConfig.padChoices.filter { ControlsConfig.button($0).map(ControlsConfig.name) != $0 }
            check("every controller button offered is one ControllerKit knows", unknown.isEmpty, "\(unknown)")
            let stadia = ConnectedController(name: "Stadia Controller"), pro = ConnectedController(name: "Pro Controller")
            var pads = ControlsConfig.controllerPads(in: tmpDir)
            pads[stadia].assign(.select, to: .a)
            do {
                try ControlsConfig.write(controllerPads: pads, in: tmpDir, controller: stadia)
                let saved = ControlsConfig.load(from: ControlsConfig.file(in: tmpDir)).pads
                check("a button assigned on one controller trades with Select, and Exit Game keeps its own",
                      saved[.a] == "back" && saved[.select] == "b" && saved[.exitgame] == "back", "\(saved)")
                try ControlsConfig.prepareLaunch(in: tmpDir, controller: pro)
                check("another controller starts with its own buttons", ControlsConfig.load(from: ControlsConfig.file(in: tmpDir)) == controls)
            } catch {
                check("each controller's buttons are saved", false, error.localizedDescription)
            }

            // Save backup & restore round-trip.
            let savesDir = SaveLayout.chronoTrigger.saves(game: tmpDir)
            try? FileManager.default.createDirectory(at: savesDir, withIntermediateDirectories: true)
            let sampleSave = Data(repeating: 0x42, count: SaveImport.size)
            try? sampleSave.write(to: savesDir.appending(path: Game.saveFileName))
            let backupDir = DataFolder.url.appending(path: "SelfTestBackups", directoryHint: .isDirectory)
            if let zip = try? await SaveBackup(.chronoTrigger).backup(saves: savesDir, into: backupDir, profileName: "SelfTest") {
                check("save backup created", FileManager.default.fileExists(atPath: zip.path))
                try? FileManager.default.removeItem(at: savesDir.appending(path: Game.saveFileName))
                try? await SaveBackup(.chronoTrigger).restore(zip, into: savesDir)
                let restored = try? Data(contentsOf: savesDir.appending(path: Game.saveFileName))
                check("save backup restored", restored == sampleSave)
            } else {
                check("save backup created", false)
            }

            // Optional real ROM check when CHRONO_ROM_PATH is supplied.
            if let romPath = ProcessInfo.processInfo.environment["CHRONO_ROM_PATH"], !romPath.isEmpty {
                await model.choose(URL(fileURLWithPath: romPath))
                check("real ROM verified", model.welcome == .ready && model.rom != nil, "\(model.welcome)")
            } else {
                skip("real ROM verified: set CHRONO_ROM_PATH to test")
            }

            await checkSidebar(model: model)
        }
    }
}
