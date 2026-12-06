import AchievementsKitUI
import ChronoLauncherPlusKit
import FileKit
import SwiftUI

@Observable
final class AchievementsModel {
    private(set) var store: AchievementsAccountStore
    private(set) var progress: AchievementProgress?
    private(set) var loading = false
    private(set) var failure: AchievementsError?
    var shown = false
    private var loadedAt: Date?

    init() {
        store = Self.makeStore(storage: Store.isOverridden ? Self.testStorage() : Self.storage)
    }

    nonisolated static let storage = AchievementsAccountStore.Storage(keychainService: "com.mathieuares.chronolauncherplus.retroachievements")

    private static func testStorage() -> AchievementsAccountStore.Storage {
        AchievementsAccountStore.Storage(
            keychain: .inMemory(service: "ChronoLauncherPlus.achievements.test"),
            defaultsSuite: "ChronoLauncherPlus.achievements.test"
        )
    }

    private static func makeStore(storage: AchievementsAccountStore.Storage) -> AchievementsAccountStore {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0"
        let agent = RetroAchievementsClient.userAgent(app: "ChronoLauncherPlus", version: version)
        return AchievementsAccountStore(storage: storage, client: RetroAchievementsClient(userAgent: agent))
    }

    func refresh(region: RomRegion = .usa, force: Bool = false) async {
        guard let account = store.account else {
            progress = nil
            failure = nil
            return
        }
        guard !Store.isOverridden, !loading else { return }
        if !force, progress != nil, let at = loadedAt, Date.now.timeIntervalSince(at) < 600 { return }
        loading = true
        defer { loading = false }
        do {
            progress = try await store.client.progress(hash: region.retroAchievementsHash, account: account)
            loadedAt = .now
            failure = nil
        } catch let error as AchievementsError {
            failure = error
        } catch {
            failure = .unreadable
        }
    }

    func showSample() {
        let storage = Self.testStorage()
        try? storage.keychain.set("sample-token", for: "Player")
        UserDefaults(suiteName: storage.defaultsSuite ?? "")?.set("Player", forKey: storage.usernameKey)
        store = Self.makeStore(storage: storage)
        progress = SeedAchievements.progress()
    }

    func forgetSample() {
        store.signOut()
        progress = nil
        failure = nil
        shown = false
    }
}

enum SeedAchievements {
    static func progress() -> AchievementProgress {
        let titles = [
            ("Millennial Fair", "Meet Marle at Leene Square", 5),
            ("The Queen Is Gone", "Rescue Queen Leene in 600 A.D.", 10),
            ("Beyond the Ruins", "Arrive in 2300 A.D. and discover the Day of Lavos", 10),
            ("Wings of Time", "Board the Epoch for the first time", 25),
            ("Dream's Epilogue", "Defeat Lavos and save the future", 50),
        ]
        let achievements = titles.enumerated().map { index, item in
            Achievement(id: index + 1, title: item.0, description: item.1, points: item.2, badgeName: "00000")
        }
        return AchievementProgress(
            game: AchievementSet(gameID: Game.retroAchievementsGameID, title: Game.name, iconURL: nil, achievements: achievements),
            unlocked: [1, 2]
        )
    }
}

struct AchievementsRow: View {
    @Environment(AppModel.self) private var model
    @State private var localProgress = LocalAchievements.Progress()
    @State private var showLocal = false

    var body: some View {
        let achievements = model.achievements
        Group {
            if let progress = achievements.progress {
                Button {
                    achievements.shown = true
                } label: {
                    Label(
                        String(localized: "\(progress.unlockedCount) of \(progress.published.count) achievements · \(progress.unlockedPoints) of \(progress.points) points"),
                        systemImage: "trophy.fill"
                    )
                }
                .buttonStyle(.borderless)
                .help("Show Chrono Trigger's achievements on RetroAchievements")
            } else if achievements.loading {
                HStack(spacing: Space.sm) {
                    ProgressView().controlSize(.small)
                    Text("Loading achievements…").foregroundStyle(.secondary)
                }
            } else if let failure = achievements.failure {
                Label(String(localized: "Achievements unavailable"), systemImage: "trophy")
                    .foregroundStyle(.secondary)
                    .help(AchievementsSignInSection<AchievementsPasswordNote>.message(for: failure))
            } else if achievements.store.account == nil, model.currentProfile != nil {
                Button {
                    showLocal = true
                } label: {
                    Label(
                        String(localized: "\(localProgress.unlockedCount) of \(localProgress.totalCount) Egg of Time achievements · \(localProgress.unlockedPoints) of \(localProgress.totalPoints) points"),
                        systemImage: localProgress.unlockedCount > 0 ? "trophy.fill" : "trophy"
                    )
                }
                .buttonStyle(.borderless)
                .help("Show Egg of Time's 31 local achievements for this profile")
            }
        }
        .font(.callout)
        .task(id: "\(model.rom?.regionRaw ?? "")-\(achievements.store.username ?? "")") {
            await achievements.refresh(region: model.rom?.region ?? .usa)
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

struct AchievementsSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let progress = model.achievements.progress {
                VStack(alignment: .leading, spacing: Space.xs) {
                    Text("Chrono Trigger Achievements").font(.title2.bold())
                    Text("\(progress.unlockedCount) of \(progress.published.count) unlocked · \(progress.unlockedPoints) of \(progress.points) points")
                        .foregroundStyle(.secondary)
                }
                .padding(Space.lg)
                Divider()
                List(ordered(progress)) { achievement in
                    AchievementLine(achievement: achievement, unlocked: progress.isUnlocked(achievement))
                }
                .listStyle(.inset)
            }
            Divider()
            HStack {
                Text("Egg of Time earns softcore achievements directly in-game while you're signed in.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: Space.lg)
                Button("Done") { dismiss() }
                    .keyboardShortcut(.defaultAction)
            }
            .padding(Space.lg)
        }
        .frame(width: 520, height: 560)
    }

    private func ordered(_ progress: AchievementProgress) -> [Achievement] {
        progress.published.filter(progress.isUnlocked) + progress.published.filter { !progress.isUnlocked($0) }
    }
}

struct AchievementLine: View {
    let achievement: Achievement
    let unlocked: Bool

    var body: some View {
        HStack(spacing: Space.md) {
            badge
                .frame(width: 44, height: 44)
                .clipShape(RoundedRectangle(cornerRadius: Radius.control, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(achievement.title).font(.headline)
                Text(achievement.description)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: Space.md)
            Text("\(achievement.points) pts")
                .font(.callout.monospacedDigit())
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, Space.xs)
        .opacity(unlocked ? 1 : 0.7)
        .accessibilityElement(children: .combine)
        .accessibilityValue(unlocked ? Text("Unlocked") : Text("Locked"))
    }

    @ViewBuilder private var badge: some View {
        if Store.isOverridden {
            placeholder
        } else {
            AsyncImage(url: achievement.badgeURL(locked: !unlocked)) { image in
                image.resizable().interpolation(.none)
            } placeholder: {
                placeholder
            }
        }
    }

    private var placeholder: some View {
        ZStack {
            Rectangle().fill(.quaternary)
            Image(systemName: unlocked ? "trophy.fill" : "lock.fill").foregroundStyle(.secondary)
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
