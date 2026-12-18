import AppKit
import ChronoLauncherPlusKit
import ControllerKit
import ControllerKitUI
import LauncherKitUI
import SwiftUI

struct DisplaySettingsView: View {
    @Environment(AppModel.self) private var model
    @State private var settings = GameSettings()
    @State private var loadedProfileID: UUID?
    @State private var installedShaders: [RetroArchFilter.Installed] = []
    @State private var hasRetroArchPack = false
    @State private var saveError: String?

    var body: some View {
        if let profile = model.currentProfile {
            ProfileSettingsSection(profiles: model.profiles, current: profile, isPlaying: model.isPlaying) {
                model.selection = $0.uuid
            }
            Group {
                Section("Window & Screen") {
                    Picker("Window mode", selection: $settings.windowMode) {
                        Text("Windowed").tag(GameSettings.WindowMode.windowed)
                        Text("Borderless windowed").tag(GameSettings.WindowMode.borderless)
                        Text("Full screen").tag(GameSettings.WindowMode.fullscreen)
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
                Section {
                    Picker("Shader", selection: $settings.shader) {
                        Text("Off").tag("off")
                        ForEach(installedShaders) { shader in
                            Text(verbatim: shader.isSlang ? "\(shader.label) (Slang)" : shader.label).tag(shader.key)
                        }
                    }
                    if let progress = model.shaderDownloadProgress {
                        ProgressView(value: progress) {
                            HStack {
                                Text("Downloading RetroArch shaders…")
                                Spacer()
                                Text("\(Int((progress * 100).rounded()))%")
                                    .monospacedDigit()
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    if let error = model.shaderError {
                        Label(error, systemImage: "exclamationmark.triangle.fill")
                            .symbolRenderingMode(.multicolor)
                    }
                    HStack {
                        if !installedShaders.isEmpty {
                            Text("\(installedShaders.count) shaders installed")
                                .font(.callout)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        if hasRetroArchPack {
                            Button("Update Shaders") {
                                Task {
                                    await model.downloadRetroArchShaders(for: profile, force: true)
                                    refreshShaders(profile)
                                }
                            }
                            .disabled(model.isPlaying || model.shaderDownloadProgress != nil)
                            Button("Remove RetroArch Shaders") {
                                model.removeRetroArchShaders(from: profile)
                                refreshShaders(profile)
                                if !installedShaders.contains(where: { $0.key == settings.shader }) {
                                    settings.shader = "off"
                                }
                            }
                            .disabled(model.isPlaying || model.shaderDownloadProgress != nil)
                        } else {
                            Button("Download RetroArch Shaders") {
                                Task {
                                    await model.downloadRetroArchShaders(for: profile, force: false)
                                    refreshShaders(profile)
                                }
                            }
                            .disabled(model.isPlaying || model.shaderDownloadProgress != nil)
                        }
                    }
                } header: {
                    Text("Shaders")
                } footer: {
                    Text("Egg of Time runs libretro GLSL (.glslp) and Slang (.slangp via librashader) shaders on OpenGL 3.3+. On macOS, SDL3’s OpenGL renderer is capped at OpenGL 2.1, so custom shaders are currently skipped by Egg of Time until upstream adds Metal shader support. Use Graphics filter (LCD, Sharp, Smooth) above in the meantime.")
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
                Section {
                    Picker("Big font size", selection: $settings.fontBig) {
                        ForEach(GameSettings.fontSizes, id: \.self) { size in
                            Text(size == "default" ? String(localized: "Default") : "\(size) px").tag(size)
                        }
                    }
                    Picker("Small font size", selection: $settings.fontSmall) {
                        ForEach(GameSettings.fontSizes, id: \.self) { size in
                            Text(size == "default" ? String(localized: "Default") : "\(size) px").tag(size)
                        }
                    }
                    HStack {
                        Spacer()
                        Button("Open Fonts Folder") {
                            let fonts = profile.gameFolder.appending(path: "mods/graphics/fonts", directoryHint: .isDirectory)
                            try? FileManager.default.createDirectory(at: fonts, withIntermediateDirectories: true)
                            NSWorkspace.shared.open(fonts)
                        }
                    }
                } header: {
                    Text("Font Mods")
                } footer: {
                    Text("Applies to custom .ttf or .otf font files placed in mods/graphics/fonts.")
                }
                .onAppear { load(profile) }
                .onChange(of: profile.uuid) { load(profile) }
                .onChange(of: model.shadersRevision) { refreshShaders(profile) }
                .onChange(of: settings) { _, newValue in
                    guard loadedProfileID == profile.uuid else { return }
                    save(newValue, profile)
                }
            }
            .disabled(model.isPlaying)
            // The game rewrites its files when it quits: read them again then.
            .onChange(of: model.isPlaying) { load(profile) }
            SettingsErrorSection(saveError)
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
        refreshShaders(profile)
        loadedProfileID = profile.uuid
    }

    private func save(_ settings: GameSettings, _ profile: Profile) {
        guard !model.isPlaying else { return }
        do {
            try settings.save(to: GameSettings.file(in: profile.gameFolder))
            saveError = nil
        } catch {
            saveError = String(localized: "Unable to save these settings: \(error.localizedDescription)")
            model.log.post(.error, "Unable to save the settings of \(profile.name): \(error.localizedDescription)", source: "Settings")
        }
    }

    private func refreshShaders(_ profile: Profile) {
        installedShaders = RetroArchFilter.installedShaders(in: profile.gameFolder)
        hasRetroArchPack = RetroArchFilter.isInstalled(in: profile.gameFolder)
    }
}

extension AppModel {
    func downloadRetroArchShaders(for profile: Profile, force: Bool = false) async {
        guard shaderDownloadProgress == nil else { return }
        shaderError = nil
        shaderDownloadProgress = 0
        let cache = DataFolder.shaders
        let gameFolder = profile.gameFolder
        log.post(.info, force ? "Updating RetroArch GLSL shaders from libretro/glsl-shaders" : "Downloading RetroArch GLSL shaders from libretro/glsl-shaders", source: "Shaders")
        let result = await Task.detached(priority: .userInitiated) { () async -> Result<Int, RetroArchFilter.Failure> in
            do throws(RetroArchFilter.Failure) {
                if force {
                    try? FileManager.default.removeItem(at: cache)
                }
                try await RetroArchFilter.download(into: cache) { p in
                    Task { @MainActor in self.shaderDownloadProgress = p }
                }
                do {
                    let written = try RetroArchFilter.install(from: cache, into: gameFolder)
                    return .success(written.count)
                } catch {
                    throw .failed(error.localizedDescription)
                }
            } catch {
                return .failure(error)
            }
        }.value
        shaderDownloadProgress = nil
        switch result {
        case .success(let count):
            log.post(.info, "Installed RetroArch GLSL shaders (\(count) files updated)", source: "Shaders")
            shadersRevision += 1
        case .failure(let failure):
            log.post(.error, "Shader download failed: \(failure)", source: "Shaders")
            shaderError = failure.message
        }
    }

    func removeRetroArchShaders(from profile: Profile) {
        RetroArchFilter.uninstall(from: profile.gameFolder)
        var s = GameSettings.load(from: GameSettings.file(in: profile.gameFolder))
        if RetroArchFilter.all.contains(where: { $0.shaderKey == s.shader }) {
            s.shader = "off"
            try? s.save(to: GameSettings.file(in: profile.gameFolder))
        }
        log.post(.info, "Removed RetroArch GLSL shaders from \(profile.name)", source: "Shaders")
        shadersRevision += 1
    }
}

extension RetroArchFilter.Failure {
    @MainActor var message: String {
        switch self {
        case .offline: String(localized: "Unable to reach GitHub to download shaders.")
        case .github(let status): String(localized: "GitHub returned HTTP \(status) while downloading shaders.")
        case .damaged(let path): String(localized: "Shader file \(path) didn't match its checksum.")
        case .failed(let reason): String(localized: "Unable to install shaders: \(reason)")
        }
    }
}

struct GameplaySettingsView: View {
    @Environment(AppModel.self) private var model
    @State private var settings = GameSettings()
    @State private var loadedProfileID: UUID?
    @State private var saveError: String?

    var body: some View {
        if let profile = model.currentProfile {
            ProfileSettingsSection(profiles: model.profiles, current: profile, isPlaying: model.isPlaying) {
                model.selection = $0.uuid
            }
            Group {
                Section("Game & Startup") {
                    Picker("Game language", selection: $settings.language) {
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
                    save(newValue, profile)
                }
            }
            .disabled(model.isPlaying)
            // The game rewrites its files when it quits: read them again then.
            .onChange(of: model.isPlaying) { load(profile) }
            SettingsErrorSection(saveError)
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

    private func save(_ settings: GameSettings, _ profile: Profile) {
        guard !model.isPlaying else { return }
        do {
            try settings.save(to: GameSettings.file(in: profile.gameFolder))
            saveError = nil
        } catch {
            saveError = String(localized: "Unable to save these settings: \(error.localizedDescription)")
            model.log.post(.error, "Unable to save the settings of \(profile.name): \(error.localizedDescription)", source: "Settings")
        }
    }
}

struct ControlsSettingsView: View {
    @Environment(AppModel.self) private var model
    @State private var config = ControlsConfig()
    @State private var loadedProfileID: UUID?
    @State private var recording: ControlsConfig.Action?
    /// The action waiting for a press on a controller.
    @State private var padListening: ControlsConfig.Action?
    @State private var monitor: Any?
    @State private var controllerPads = PerController(shared: ControlsConfig().pads)
    @State private var saveError: String?

    private var controllers: ControllerMonitor { model.controllers }
    /// The buttons of the controller in use: each model keeps its own.
    private var pads: ControlsConfig.Pads {
        get { controllerPads[controllers.current] }
        nonmutating set { controllerPads[controllers.current] = newValue }
    }

    var body: some View {
        if let profile = model.currentProfile {
            ProfileSettingsSection(profiles: model.profiles, current: profile, isPlaying: model.isPlaying) {
                model.selection = $0.uuid
            }
            Group {
                ControllersSection(controllers, accent: Palette.accent,
                                   footer: Text("Each kind of controller keeps its own buttons. The game uses those of the one you used last when it starts.")) {
                    Picker("Buttons shown in the game", selection: $config.icons) {
                        Text("Automatic").tag(ControlsConfig.ButtonIcons.auto)
                        Text("Nintendo").tag(ControlsConfig.ButtonIcons.nintendo)
                        Text("Xbox").tag(ControlsConfig.ButtonIcons.xbox)
                        Text("PlayStation").tag(ControlsConfig.ButtonIcons.playstation)
                        Text("Steam").tag(ControlsConfig.ButtonIcons.steam)
                    }
                }
                ButtonMappingSection(
                    rows: ControlsConfig.Action.allCases.map { action in
                        ButtonMappingRow(id: action.rawValue, title: action.label, action: nil, isPressed: isPressed(action)) {
                            Button {
                                beginRecording(action)
                            } label: {
                                Text(recording == action ? String(localized: "Press a key…") : (config.keys[action] ?? action.defaultKey))
                                    .frame(minWidth: 112)
                            }
                        } controller: {
                            padCell(action)
                        }
                    },
                    swap: (.faceButtons, {
                        let (a, b, x, y) = (pads[.a], pads[.b], pads[.x], pads[.y])
                        pads[.a] = b; pads[.b] = a; pads[.x] = y; pads[.y] = x
                    }),
                    restore: {
                        stopRecording()
                        padListening = nil
                        config = ControlsConfig()
                        pads = config.pads
                    },
                    canRestore: config != ControlsConfig() || pads != ControlsConfig().pads,
                    accent: Palette.accentText,
                    footer: Text("Click a key or a controller button, then press the new one. Saved in controls.ini for \(profile.name).")
                )
                .onAppear {
                    load(profile)
                    controllers.startWatchingPresses()
                }
                .onDisappear {
                    stopRecording()
                    padListening = nil
                    controllers.stopWatchingPresses()
                }
                .onChange(of: profile.uuid) { load(profile) }
                .onChange(of: config) { _, newValue in
                    guard loadedProfileID == profile.uuid else { return }
                    // The controller's buttons are saved below, each controller's own.
                    var keys = newValue
                    keys.pads = ControlsConfig.load(from: ControlsConfig.file(in: profile.gameFolder)).pads
                    do {
                        try keys.save(to: ControlsConfig.file(in: profile.gameFolder))
                        saveError = nil
                    } catch {
                        saveError = String(localized: "Unable to save these settings: \(error.localizedDescription)")
                        model.log.post(.error, "Unable to save the controls of \(profile.name): \(error.localizedDescription)", source: "Settings")
                    }
                }
                .onChange(of: controllerPads) { _, newValue in
                    // Only a real change: showing the page must not make the file.
                    guard loadedProfileID == profile.uuid, newValue != ControlsConfig.controllerPads(in: profile.gameFolder) else { return }
                    do {
                        try ControlsConfig.write(controllerPads: newValue, in: profile.gameFolder, controller: controllers.current)
                    } catch {
                        model.log.post(.error, "Unable to save the controller's buttons: \(error.localizedDescription)", source: "Settings")
                    }
                }
                .onChange(of: padListening) { _, action in
                    if action != nil { listenForEscape() } else if recording == nil { stopRecording() }
                }
            }
            .disabled(model.isPlaying)
            // The game rewrites its files when it quits: read them again then.
            .onChange(of: model.isPlaying) { load(profile) }
            SettingsErrorSection(saveError)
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
        controllerPads = ControlsConfig.controllerPads(in: profile.gameFolder)
        loadedProfileID = profile.uuid
    }

    private func padCell(_ action: ControlsConfig.Action) -> some View {
        let name = pads[action] ?? action.defaultPad
        return ControllerButtonPicker(String(localized: "Controller button for \(action.label)"),
                                      selection: Binding { ControlsConfig.button(name) } set: { pads.assign($0, to: action) },
                                      isListening: Binding { padListening == action } set: { padListening = $0 ? action : nil },
                                      monitor: controllers, choices: ControlsConfig.padChoices.compactMap(ControlsConfig.button),
                                      unknown: name == "none" ? nil : String(localized: "Other (\(name))"))
            .pressedHighlight(isPressed(action), accent: Palette.accent, cornerRadius: Radius.control)
    }

    private func isPressed(_ action: ControlsConfig.Action) -> Bool {
        ControlsConfig.button(pads[action] ?? action.defaultPad).map(controllers.pressed.contains) ?? false
    }

    /// Escape gives up on a controller button.
    private func listenForEscape() {
        stopRecording()
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            guard event.keyCode == 53 else { return event }
            padListening = nil
            return nil
        }
    }

    private func beginRecording(_ action: ControlsConfig.Action) {
        padListening = nil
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
