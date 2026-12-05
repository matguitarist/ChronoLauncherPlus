import AppKit
import ChronoLauncherPlusKit
import SwiftUI
import UniformTypeIdentifiers

struct ModsPage: View {
    @Environment(AppModel.self) private var model
    @State private var items: [ModFiles.Item] = []
    @State private var addingTo: ModFiles.Category?
    @State private var errorMessage: String?

    var body: some View {
        Group {
            if let profile = model.currentProfile {
                List {
                    ForEach(ModFiles.Category.allCases) { category in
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
                                if category == .shaders {
                                    Button("Download RetroArch Shaders") {
                                        Task {
                                            await model.downloadRetroArchShaders(for: profile)
                                            reload(profile)
                                        }
                                    }
                                    .buttonStyle(.borderless)
                                    .disabled(model.isPlaying || model.shaderDownloadProgress != nil)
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
                }
                .onAppear { reload(profile) }
                .onChange(of: profile.uuid) { reload(profile) }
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

    private func reload(_ profile: Profile) {
        items = ModFiles.list(in: profile.gameFolder)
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
