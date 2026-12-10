import AchievementsKitUI
import ChronoLauncherPlusKit
import FileKit
import SwiftUI

/// Chrono Trigger's RetroAchievements progress per ROM region, from AchievementsKitUI's library.
enum Achievements {
    nonisolated static let storage = AchievementsAccountStore.Storage(keychainService: "com.mathieuares.chronolauncherplus.retroachievements")

    static func makeLibrary() -> AchievementsLibrary<RomRegion> {
        let storage = Store.isOverridden
            ? AchievementsAccountStore.Storage(
                keychain: .inMemory(service: "ChronoLauncherPlus.achievements.test"),
                defaultsSuite: "ChronoLauncherPlus.achievements.test"
            )
            : storage
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0"
        let agent = RetroAchievementsClient.userAgent(app: "ChronoLauncherPlus", version: version)
        let store = AchievementsAccountStore(storage: storage, client: RetroAchievementsClient(userAgent: agent))
        return AchievementsLibrary(store: store, fetches: !Store.isOverridden) { $0.retroAchievementsHash }
    }

    static var words: AchievementsWords {
        AchievementsWords(
            gameName: Game.name,
            note: String(localized: "Egg of Time earns softcore achievements directly in-game while you're signed in.")
        )
    }

    /// Badges stay unloaded in test runs, so nothing reaches the site.
    static var appearance: AchievementsAppearance {
        var appearance = AchievementsAppearance.standard
        appearance.loadsBadges = !Store.isOverridden
        return appearance
    }
}

/// Under Play: RetroAchievements progress when signed in, otherwise Egg of Time's local achievements for the profile.
struct AchievementsRow: View {
    @Environment(AppModel.self) private var model
    @State private var localProgress = LocalAchievements.Progress()
    @State private var showLocal = false

    var body: some View {
        let library = model.achievements
        Group {
            if library.store.account != nil {
                AchievementsSummaryRow(library: library, key: model.rom?.region ?? .usa,
                                       words: Achievements.words, appearance: Achievements.appearance)
            } else if model.currentProfile != nil {
                Button {
                    showLocal = true
                } label: {
                    Label(
                        String(localized: "\(localProgress.unlockedCount) of \(localProgress.totalCount) Egg of Time achievements · \(localProgress.unlockedPoints) of \(localProgress.totalPoints) points"),
                        systemImage: localProgress.unlockedCount > 0 ? "trophy.fill" : "trophy"
                    )
                }
                .buttonStyle(.borderless)
                .font(.callout)
                .help("Show Egg of Time's 31 local achievements for this profile")
            }
        }
        .task(id: "\(model.currentProfile?.uuid.uuidString ?? "")-\(model.localAchievementsRevision)") {
            if let profile = model.currentProfile {
                localProgress = LocalAchievements.load(in: profile.gameFolder)
            }
        }
        .sheet(isPresented: $showLocal) {
            LocalAchievementsSheet(progress: localProgress, profileName: model.currentProfile?.name ?? Game.name)
        }
    }
}

struct LocalAchievementsSheet: View {
    @Environment(\.dismiss) private var dismiss
    let progress: LocalAchievements.Progress
    let profileName: String

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: Space.xs) {
                Text("Egg of Time Achievements — \(profileName)").font(.title2.bold())
                Text("\(progress.unlockedCount) of \(progress.totalCount) unlocked · \(progress.unlockedPoints) of \(progress.totalPoints) points")
                    .foregroundStyle(.secondary)
            }
            .padding(Space.lg)
            Divider()
            List {
                ForEach(LocalAchievements.Category.allCases) { category in
                    Section(category.title) {
                        ForEach(LocalAchievements.all.filter { $0.category == category }) { entry in
                            let date = progress.unlockedDate(for: entry)
                            HStack(spacing: Space.md) {
                                Image(systemName: date != nil ? "trophy.fill" : "lock.fill")
                                    .foregroundStyle(date != nil ? Palette.accentText : .secondary)
                                    .frame(width: 24)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(entry.title).font(.headline)
                                    Text(entry.description)
                                        .font(.callout)
                                        .foregroundStyle(.secondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                    if let date {
                                        Text(date.formatted(date: .abbreviated, time: .shortened))
                                            .font(.caption)
                                            .foregroundStyle(.tertiary)
                                    }
                                }
                                Spacer(minLength: Space.md)
                                Text("\(entry.points) pts")
                                    .font(.callout.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.vertical, Space.xs)
                            .opacity(date != nil ? 1 : 0.65)
                        }
                    }
                }
            }
            .listStyle(.inset)
            Divider()
            HStack {
                Text("Tracked locally in local_achievements.ini while signed out of RetroAchievements.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer(minLength: Space.lg)
                Button("Done") { dismiss() }
                    .keyboardShortcut(.defaultAction)
            }
            .padding(Space.lg)
        }
        .frame(width: 540, height: 560)
    }
}

extension LocalAchievements.Category {
    var title: String {
        switch self {
        case .story: String(localized: "Story")
        case .sideQuest: String(localized: "Side Quests")
        case .ending: String(localized: "Endings")
        }
    }
}

struct AchievementsSettingsSection: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        AchievementsSignInSection(store: model.achievements.store) {
            Text("Signs in to RetroAchievements and syncs your login token into Egg of Time so achievements unlock in-game (softcore). Your password is never saved.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}
