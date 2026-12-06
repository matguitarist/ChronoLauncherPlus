import AppKit
import ChronoLauncherPlusKit
import SwiftUI
import UniformTypeIdentifiers

struct ModsPage: View {
    @Environment(AppModel.self) private var model
    @State private var items: [ModFiles.Item] = []
    @State private var installedShaders: [RetroArchFilter.Installed] = []
    @State private var hasRetroArchPack = false
    @State private var activeShader = "off"
    @State private var loadedProfileID: UUID?
    @State private var addingTo: ModFiles.Category?
    @State private var errorMessage: String?

    var body: some View {
        Group {
            if let profile = model.currentProfile {
                List {
                    ForEach(ModFiles.Category.allCases) { category in
                        if category == .shaders {
                            shadersSection(profile: profile)
                        } else {
                            genericSection(category: category, profile: profile)
                        }
                    }
                }
                .onAppear { reload(profile) }
                .onChange(of: profile.uuid) { reload(profile) }
                .onChange(of: model.shadersRevision) { reload(profile) }
                .onChange(of: activeShader) { _, newValue in
                    guard loadedProfileID == profile.uuid else { return }
                    var s = GameSettings.load(from: GameSettings.file(in: profile.gameFolder))
                    guard s.shader != newValue else { return }
                    s.shader = newValue
                    try? s.save(to: GameSettings.file(in: profile.gameFolder))
                }
                .fileImporter(isPresented: Binding(get: { addingTo != nil }, set: { if !$0 { addingTo = nil } }), allowedContentTypes: [.item], allowsMultipleSelection: true) { result in
                    guard let category = addingTo, case .success(let urls) = result else { return }
                    for url in urls {
                        let scoped = url.startAccessingSecurityScopedResource()
                        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                        do {
                            _ = try ModFiles.add(url, to: category, in: profile.gameFolder)
                            model.log.post(.info, "Added mod \(url.lastPathComponent) to \(category.rawValue)", source: "Mods")
                        } catch {
                            errorMessage = error.localizedDescription
                        }
                    }
                    reload(profile)
                }
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    if let errorMessage {
                        HStack {
                            Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                                .symbolRenderingMode(.multicolor)
                            Spacer()
                            Button("Done") { self.errorMessage = nil }
                        }
                        .padding(.horizontal, Space.lg)
                        .padding(.vertical, Space.md)
                        .background(.bar)
                    }
                }
            } else {
                ContentUnavailableView(
                    "No Profile Yet",
                    systemImage: SidebarItem.mods.symbol,
                    description: Text("Install Egg of Time from the Play page to add translation, music, sound, cutscene, shader, or graphics mods.")
                )
            }
        }
        .navigationTitle("Mods")
    }

    @ViewBuilder
    private func shadersSection(profile: Profile) -> some View {
        Section {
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
            if installedShaders.isEmpty {
                Text(ModFiles.Category.shaders.emptyNote)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            } else {
                Picker("Active shader", selection: $activeShader) {
                    Text("Off").tag("off")
                    ForEach(installedShaders) { shader in
                        Text(verbatim: shader.isSlang ? "\(shader.label) (Slang)" : shader.label).tag(shader.key)
                    }
                }
                ForEach(installedShaders) { shader in
                    HStack {
                        Text(shader.label)
                        Spacer()
                        Text(verbatim: shader.isSlang ? "Slang" : "GLSL")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        } header: {
            HStack(spacing: Space.md) {
                Text(ModFiles.Category.shaders.title)
                Spacer()
                if hasRetroArchPack {
                    Button("Update Shaders") {
                        Task {
                            await model.downloadRetroArchShaders(for: profile, force: true)
                            reload(profile)
                        }
                    }
                    .buttonStyle(.borderless)
                    .disabled(model.isPlaying || model.shaderDownloadProgress != nil)
                    Button("Remove RetroArch Shaders") {
                        model.removeRetroArchShaders(from: profile)
                        reload(profile)
                    }
                    .buttonStyle(.borderless)
                    .disabled(model.isPlaying || model.shaderDownloadProgress != nil)
                } else {
                    Button("Download RetroArch Shaders") {
                        Task {
                            await model.downloadRetroArchShaders(for: profile, force: false)
                            reload(profile)
                        }
                    }
                    .buttonStyle(.borderless)
                    .disabled(model.isPlaying || model.shaderDownloadProgress != nil)
                }
                Button("Open Folder") {
                    let folder = ModFiles.folder(for: .shaders, in: profile.gameFolder)
                    try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                    NSWorkspace.shared.open(folder)
                }
                .buttonStyle(.borderless)
            }
        }
    }

    @ViewBuilder
    private func genericSection(category: ModFiles.Category, profile: Profile) -> some View {
        let catItems = items.filter { $0.category == category }
        Section {
            if catItems.isEmpty {
                Text(category.emptyNote)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(catItems) { item in
                    HStack {
                        Text(item.name)
                        Spacer()
                        Text(ByteCountFormatter.string(fromByteCount: item.size, countStyle: .file))
                            .font(.callout)
                            .foregroundStyle(.secondary)
                        Button("Remove", systemImage: "trash", role: .destructive) {
                            remove(item, profile: profile)
                        }
                        .labelStyle(.iconOnly)
                        .buttonStyle(.borderless)
                    }
                }
            }
        } header: {
            HStack {
                Text(category.title)
                Spacer()
                if category == .graphics {
                    Button("Fonts Folder") {
                        let fonts = profile.gameFolder.appending(path: "mods/graphics/fonts", directoryHint: .isDirectory)
                        try? FileManager.default.createDirectory(at: fonts, withIntermediateDirectories: true)
                        NSWorkspace.shared.open(fonts)
                    }
                    .buttonStyle(.borderless)
                }
                Button("Add…") { addingTo = category }
                    .buttonStyle(.borderless)
                Button("Open Folder") {
                    let folder = ModFiles.folder(for: category, in: profile.gameFolder)
                    try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                    NSWorkspace.shared.open(folder)
                }
                .buttonStyle(.borderless)
            }
        }
    }

    private func reload(_ profile: Profile) {
        loadedProfileID = nil
        items = ModFiles.list(in: profile.gameFolder)
        installedShaders = RetroArchFilter.installedShaders(in: profile.gameFolder)
        hasRetroArchPack = RetroArchFilter.isInstalled(in: profile.gameFolder)
        activeShader = GameSettings.load(from: GameSettings.file(in: profile.gameFolder)).shader
        loadedProfileID = profile.uuid
    }

    private func remove(_ item: ModFiles.Item, profile: Profile) {
        do {
            try ModFiles.remove(item)
            model.log.post(.info, "Removed mod \(item.name)", source: "Mods")
            reload(profile)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

extension ModFiles.Category {
    var title: String {
        switch self {
        case .translation: String(localized: "Translation Patches (.ips, .bps, .xdelta)")
        case .music: String(localized: "Music (.ogg, .opus, .flac, .mp3, .wav, .pcm)")
        case .sounds: String(localized: "Sound Effects")
        case .cutscenes: String(localized: "Cutscenes (.mp4)")
        case .shaders: String(localized: "Shaders")
        case .graphics: String(localized: "Graphics & Fonts")
        }
    }

    var emptyNote: String {
        switch self {
        case .translation: String(localized: "No translation patches. Changing a patch rebuilds the game on next start.")
        case .music: String(localized: "No music replacements.")
        case .sounds: String(localized: "No sound replacements.")
        case .cutscenes: String(localized: "No cutscene replacements.")
        case .shaders: String(localized: "No custom shaders.")
        case .graphics: String(localized: "No graphics or font mods.")
        }
    }
}
