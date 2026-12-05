import AppKit
import ChronoLauncherPlusKit
import GameController
import SwiftUI

struct DisplaySettingsView: View {
    @Environment(AppModel.self) private var model
    @State private var settings = GameSettings()
    @State private var loadedProfileID: UUID?

    var body: some View {
        if let profile = model.currentProfile {
            Section("Window & Screen") {
                Picker("Window mode", selection: $settings.windowMode) {
                    Text("Windowed").tag(GameSettings.WindowMode.windowed)
                    Text("Borderless windowed").tag(GameSettings.WindowMode.borderless)
                    Text("Fullscreen").tag(GameSettings.WindowMode.fullscreen)
                }
                Picker("Layout", selection: $settings.layout) {
                    Text("Single screen (SNES-style)").tag(GameSettings.ScreenLayout.top)
                    Text("Stacked (two screens)").tag(GameSettings.ScreenLayout.stacked)
                    Text("Side by side").tag(GameSettings.ScreenLayout.side)
                    Text("Bottom screen only").tag(GameSettings.ScreenLayout.bottom)
                }
                Picker("Aspect ratio", selection: $settings.aspect) {
                    Text("Original (4:3)").tag(GameSettings.AspectRatio.original)
                    Text("5:3").tag(GameSettings.AspectRatio.fiveThree)
                    Text("16:9 (Widescreen)").tag(GameSettings.AspectRatio.sixteenNine)
                    Text("Ultrawide (21:9)").tag(GameSettings.AspectRatio.ultrawide)
                    Text("Fit screen").tag(GameSettings.AspectRatio.fit)
                }
                Picker("Zoom out", selection: $settings.zoom) {
                    Text("Off").tag(GameSettings.ZoomOut.off)
                    Text("90%").tag(GameSettings.ZoomOut.ninety)
                    Text("85%").tag(GameSettings.ZoomOut.eightyFive)
                    Text("77%").tag(GameSettings.ZoomOut.seventySeven)
                }
                Toggle("Fill screen sides", isOn: $settings.fillSides)
            }
            Section("Rendering") {
                Picker("Internal resolution", selection: $settings.resolution) {
                    Text("Auto").tag(GameSettings.Resolution.auto)
                    ForEach(GameSettings.Resolution.allCases.dropFirst()) { res in
                        Text("\(res.rawValue)×").tag(res)
                    }
                }
                Picker("Framerate", selection: $settings.fps) {
                    Text("30 fps").tag(GameSettings.Framerate.fps30)
                    Text("60 fps").tag(GameSettings.Framerate.fps60)
                    Text("90 fps").tag(GameSettings.Framerate.fps90)
                    Text("120 fps").tag(GameSettings.Framerate.fps120)
                    Text("144 fps").tag(GameSettings.Framerate.fps144)
                    Text("Unlimited").tag(GameSettings.Framerate.unlimited)
                }
                Toggle("V-Sync", isOn: $settings.vsync)
                Picker("Graphics filter", selection: $settings.filter) {
                    Text("Off (Pixel)").tag(GameSettings.GraphicsFilter.pixel)
                    Text("Sharp").tag(GameSettings.GraphicsFilter.sharp)
                    Text("Smooth").tag(GameSettings.GraphicsFilter.smooth)
                    Text("LCD (DS)").tag(GameSettings.GraphicsFilter.lcd)
                }
                Picker("Color palette", selection: $settings.color) {
                    Text("Original (DS)").tag(GameSettings.ColorMode.ds)
                    Text("SNES light").tag(GameSettings.ColorMode.light)
                    Text("SNES moderate").tag(GameSettings.ColorMode.moderate)
                    Text("SNES strong").tag(GameSettings.ColorMode.strong)
                }
            }
            Section("Minimap") {
                Toggle("Show minimap in single-screen mode", isOn: $settings.minimap)
                Picker("Minimap size", selection: $settings.minimapSize) {
                    Text("Big").tag(GameSettings.MinimapSize.big)
                    Text("Medium").tag(GameSettings.MinimapSize.medium)
                    Text("Small").tag(GameSettings.MinimapSize.small)
                }
                .disabled(!settings.minimap)
                Picker("Minimap background", selection: $settings.minimapBackground) {
                    Text("Off").tag(GameSettings.MinimapBackground.off)
                    Text("Parchment").tag(GameSettings.MinimapBackground.on)
                    Text("Shadow").tag(GameSettings.MinimapBackground.shadow)
                }
                .disabled(!settings.minimap)
            }
            .onAppear { load(profile) }
            .onChange(of: profile.uuid) { load(profile) }
            .onChange(of: settings) { _, newValue in
                guard loadedProfileID == profile.uuid else { return }
                try? newValue.save(to: GameSettings.file(in: profile.gameFolder))
            }
        } else {
            Section {
                Text("Install Egg of Time first to configure display settings for your profile.")
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func load(_ profile: Profile) {
        loadedProfileID = nil
        settings = GameSettings.load(from: GameSettings.file(in: profile.gameFolder))
        loadedProfileID = profile.uuid
    }
}

struct GameplaySettingsView: View {
    @Environment(AppModel.self) private var model
    @State private var settings = GameSettings()
    @State private var loadedProfileID: UUID?

    var body: some View {
        if let profile = model.currentProfile {
            Section("Game & Startup") {
                Picker("In-game language", selection: $settings.language) {
                    Text("English").tag(GameSettings.GameLanguage.english)
                    Text("Français").tag(GameSettings.GameLanguage.french)
                    Text("日本語").tag(GameSettings.GameLanguage.japanese)
                }
                Toggle("Skip intro logos", isOn: $settings.skipLogos)
                Toggle("Skip intro movie", isOn: $settings.skipIntro)
                Toggle("Enable mods", isOn: $settings.modsEnabled)
            }
            Section("Fast Forward") {
                Picker("Fast forward music", selection: $settings.ffMusic) {
                    Text("Sped up").tag(GameSettings.FastForwardMusic.fast)
                    Text("Normal speed").tag(GameSettings.FastForwardMusic.normal)
                }
                Picker("Fast forward sound", selection: $settings.ffSound) {
                    Text("All").tag(GameSettings.FastForwardSound.all)
                    Text("Music only").tag(GameSettings.FastForwardSound.music)
                }
            }
            Section {
                Picker("EXP multiplier", selection: $settings.cheatExp) {
                    multiplierOptions
                }
                Picker("Tech Points (TP) multiplier", selection: $settings.cheatTp) {
                    multiplierOptions
                }
                Toggle("Infinite HP", isOn: $settings.cheatHp)
                Toggle("Infinite MP", isOn: $settings.cheatMp)
                Toggle("Infinite money", isOn: $settings.cheatGold)
            } header: {
                Text("Cheats")
            } footer: {
                Text("Saved in eggoftime.ini for \(profile.name).")
            }
            .onAppear { load(profile) }
            .onChange(of: profile.uuid) { load(profile) }
            .onChange(of: settings) { _, newValue in
                guard loadedProfileID == profile.uuid else { return }
                try? newValue.save(to: GameSettings.file(in: profile.gameFolder))
            }
        } else {
            Section {
                Text("Install Egg of Time first to configure gameplay settings.")
                    .foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder private var multiplierOptions: some View {
        Text("Disabled").tag(GameSettings.Multiplier.off)
        Text("×2").tag(GameSettings.Multiplier.x2)
        Text("×4").tag(GameSettings.Multiplier.x4)
        Text("×8").tag(GameSettings.Multiplier.x8)
        Text("×10").tag(GameSettings.Multiplier.x10)
    }

    private func load(_ profile: Profile) {
        loadedProfileID = nil
        settings = GameSettings.load(from: GameSettings.file(in: profile.gameFolder))
        loadedProfileID = profile.uuid
    }
}

struct ControlsSettingsView: View {
    @Environment(AppModel.self) private var model
    @State private var config = ControlsConfig()
    @State private var loadedProfileID: UUID?
    @State private var recording: ControlsConfig.Action?
    @State private var monitor: Any?
    @State private var controllers: [String] = []

    var body: some View {
        if let profile = model.currentProfile {
            Section("Controller") {
                LabeledContent("Connected") {
                    Text(controllers.isEmpty ? String(localized: "No controller connected") : controllers.joined(separator: ", "))
                        .foregroundStyle(.secondary)
                }
                Picker("Button prompts", selection: $config.icons) {
                    Text("Automatic").tag(ControlsConfig.ButtonIcons.auto)
                    Text("Nintendo").tag(ControlsConfig.ButtonIcons.nintendo)
                    Text("Xbox").tag(ControlsConfig.ButtonIcons.xbox)
                    Text("PlayStation").tag(ControlsConfig.ButtonIcons.playstation)
                    Text("Steam").tag(ControlsConfig.ButtonIcons.steam)
                }
            }
            Section {
                ForEach(ControlsConfig.Action.allCases) { action in
                    HStack {
                        Text(action.label)
                            .frame(width: 120, alignment: .leading)
                        Spacer()
                        Button(recording == action ? String(localized: "Press a key…") : (config.keys[action] ?? action.defaultKey)) {
                            beginRecording(action)
                        }
                        .frame(width: 112)
                        Picker("", selection: Binding(
                            get: { config.pads[action] ?? action.defaultPad },
                            set: { config.pads[action] = $0 }
                        )) {
                            ForEach(ControlsConfig.padChoices, id: \.id) { choice in
                                Text(choice.label).tag(choice.id)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 180)
                    }
                }
                HStack {
                    Spacer()
                    Button("Reset to Defaults") {
                        stopRecording()
                        config = ControlsConfig()
                    }
                }
            } header: {
                Text("Bindings")
            } footer: {
                Text("Saved in controls.ini for \(profile.name). Press Escape while recording to cancel.")
            }
            .onAppear {
                load(profile)
                refreshControllers()
            }
            .onDisappear { stopRecording() }
            .onChange(of: profile.uuid) { load(profile) }
            .onChange(of: config) { _, newValue in
                guard loadedProfileID == profile.uuid else { return }
                try? newValue.save(to: ControlsConfig.file(in: profile.gameFolder))
            }
            .onReceive(NotificationCenter.default.publisher(for: .GCControllerDidConnect)) { _ in refreshControllers() }
            .onReceive(NotificationCenter.default.publisher(for: .GCControllerDidDisconnect)) { _ in refreshControllers() }
        } else {
            Section {
                Text("Install Egg of Time first to configure controls.")
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func load(_ profile: Profile) {
        loadedProfileID = nil
        config = ControlsConfig.load(from: ControlsConfig.file(in: profile.gameFolder))
        loadedProfileID = profile.uuid
    }

    private func refreshControllers() {
        controllers = GCController.controllers().map { $0.vendorName ?? String(localized: "Game Controller") }
    }

    private func beginRecording(_ action: ControlsConfig.Action) {
        stopRecording()
        recording = action
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .flagsChanged]) { event in
            if event.type == .keyDown, event.keyCode == 53 {
                stopRecording()
                return nil
            }
            if let name = SDLScancode.sdlName(macKeyCode: event.keyCode) {
                config.keys[action] = name
                stopRecording()
                return nil
            }
            return event
        }
    }

    private func stopRecording() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        recording = nil
    }
}

extension ControlsConfig.Action {
    var label: String {
        switch self {
        case .a: "A"
        case .b: "B"
        case .x: "X"
        case .y: "Y"
        case .l: "L"
        case .r: "R"
        case .start: "START"
        case .select: "SELECT"
        case .up: String(localized: "Up")
        case .down: String(localized: "Down")
        case .left: String(localized: "Left")
        case .right: String(localized: "Right")
        case .fastforward: String(localized: "Fast Forward")
        case .savestate: String(localized: "Save State")
        case .loadstate: String(localized: "Load State")
        case .exitgame: String(localized: "Exit Game")
        }
    }
}
