import AppKit
import ChronoLauncherPlusKit
import SwiftUI
import UniformTypeIdentifiers

extension AppModel {
    func startBackup(_ profile: Profile) {
        Task { await backupSaves(for: profile) }
    }

    func backupSaves(for profile: Profile, label: String? = nil) async {
        guard !backingUp else { return }
        backingUp = true
        defer { backingUp = false }
        backupMessage = nil
        backupError = nil
        let saves = profile.savesFolder
        let folder = DataFolder.backups(for: profile.uuid)
        let name = profile.name
        let result = await Task.detached(priority: .userInitiated) { () async -> Result<URL, SaveBackup.Failure> in
            do throws(SaveBackup.Failure) {
                return .success(try await SaveBackup(.chronoTrigger).backup(saves: saves, into: folder, profileName: name, label: label))
            } catch {
                return .failure(error)
            }
        }.value
        switch result {
        case .success(let zip):
            log.post(.info, "Backed up saves for \(name) to \(zip.lastPathComponent)", source: "Saves")
            backupMessage = String(localized: "Saved backup: \(zip.lastPathComponent)")
        case .failure(.noSaves):
            backupError = String(localized: "There are no saves in this profile yet.")
        case .failure(let error):
            log.post(.error, "Backup failed for \(name): \(error)", source: "Saves")
            backupError = String(localized: "Unable to back up saves.")
        }
    }
}

struct SavesSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let profile: Profile

    @State private var backups: [SaveBackup.Backup] = []
    @State private var discovered: [SaveImport.Found] = []
    @State private var choosingImport = false
    @State private var confirmRestore: SaveBackup.Backup?
    @State private var confirmImport: URL?

    static let saveTypes: [UTType] = [UTType(filenameExtension: "sav"), UTType(filenameExtension: "srm"), UTType(filenameExtension: "dsv")].compactMap { $0 }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: Space.xs) {
                Text("Saves — \(profile.name)")
                    .font(.title2.bold())
                Text("Back up CT.sav and CT.state, restore an earlier backup, or import a 64 KiB DS save (.sav, .srm, .dsv).")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            .padding(Space.lg)
            Divider()
            List {
                Section("Backups") {
                    if backups.isEmpty {
                        Text("No backups yet.").foregroundStyle(.secondary)
                    } else {
                        ForEach(backups, id: \.url) { item in
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.url.deletingPathExtension().lastPathComponent)
                                    Text(item.date.formatted(date: .abbreviated, time: .shortened))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Button("Restore") { confirmRestore = item }
                                    .disabled(model.isPlaying)
                            }
                        }
                    }
                }
                if !discovered.isEmpty {
                    Section("Emulator Saves Found on This Mac") {
                        ForEach(discovered) { found in
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(found.url.lastPathComponent)
                                    Text(found.source).font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Button("Import") { confirmImport = found.url }
                                    .disabled(model.isPlaying)
                            }
                        }
                    }
                }
            }
            .listStyle(.inset)
            if let message = model.backupMessage {
                Text(message)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, Space.lg)
                    .padding(.vertical, Space.sm)
            }
            if let error = model.backupError {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .symbolRenderingMode(.multicolor)
                    .font(.callout)
                    .padding(.horizontal, Space.lg)
                    .padding(.vertical, Space.sm)
            }
            Divider()
            HStack(spacing: Space.md) {
                Button("Back Up Now") {
                    Task {
                        await model.backupSaves(for: profile)
                        reload()
                    }
                }
                .disabled(model.backingUp || model.isPlaying)
                Button("Import Save…") { choosingImport = true }
                    .disabled(model.isPlaying)
                Spacer()
                Button("Done") { dismiss() }
                    .keyboardShortcut(.defaultAction)
            }
            .padding(Space.lg)
        }
        .frame(width: 520, height: 480)
        .onAppear { reload() }
        .fileImporter(isPresented: $choosingImport, allowedContentTypes: Self.saveTypes) { result in
            if case .success(let url) = result { confirmImport = url }
        }
        .confirmationDialog("Restore this backup?", isPresented: Binding(get: { confirmRestore != nil }, set: { if !$0 { confirmRestore = nil } })) {
            Button("Restore", role: .destructive) {
                if let item = confirmRestore {
                    Task { await restore(item) }
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("A safety backup of your current saves will be made first.")
        }
        .confirmationDialog("Import this save into \(profile.name)?", isPresented: Binding(get: { confirmImport != nil }, set: { if !$0 { confirmImport = nil } })) {
            Button("Import", role: .destructive) {
                if let url = confirmImport {
                    Task { await importSave(url) }
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Your current CT.sav will be backed up first.")
        }
    }

    private func reload() {
        backups = SaveBackup(.chronoTrigger).list(in: DataFolder.backups(for: profile.uuid))
        discovered = Store.isOverridden ? [] : SaveImport.discover()
    }

    private func restore(_ item: SaveBackup.Backup) async {
        if ProfileFiles(.chronoTrigger).hasSaves(game: profile.gameFolder) {
            await model.backupSaves(for: profile, label: "before restore")
        }
        let saves = profile.savesFolder
        let result = await Task.detached(priority: .userInitiated) { () async -> Result<Void, SaveBackup.Failure> in
            do throws(SaveBackup.Failure) { try await SaveBackup(.chronoTrigger).restore(item.url, into: saves); return .success(()) } catch { return .failure(error) }
        }.value
        switch result {
        case .success:
            model.backupError = nil
            model.backupMessage = String(localized: "Restored backup.")
            reload()
        case .failure:
            model.backupError = String(localized: "Unable to restore that backup.")
        }
    }

    private func importSave(_ url: URL) async {
        if ProfileFiles(.chronoTrigger).hasSaves(game: profile.gameFolder) {
            await model.backupSaves(for: profile, label: "before import")
        }
        let gameFolder = profile.gameFolder
        let result = await Task.detached(priority: .userInitiated) { () -> Result<Void, SaveImport.Problem> in
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            do throws(SaveImport.Problem) { try SaveImport.importSave(from: url, into: gameFolder); return .success(()) } catch { return .failure(error) }
        }.value
        switch result {
        case .success:
            model.backupError = nil
            model.backupMessage = String(localized: "Imported \(url.lastPathComponent) as CT.sav.")
            reload()
        case .failure(.wrongSize):
            model.backupError = String(localized: "That file isn't a 64 KiB Chrono Trigger DS save.")
        case .failure(.empty):
            model.backupError = String(localized: "That save file is empty.")
        case .failure:
            model.backupError = String(localized: "Unable to import that save file.")
        }
    }
}
