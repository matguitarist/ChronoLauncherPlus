import Foundation

/// Egg of Time's 31 built-in local achievements (`local_achievements.ini`: `<id> = <unix time>`),
/// tracked automatically by Egg of Time whenever not signed in to RetroAchievements.
public enum LocalAchievements {
    public enum Category: String, CaseIterable, Identifiable, Sendable {
        case story, sideQuest, ending
        public var id: String { rawValue }
    }

    public struct Entry: Equatable, Hashable, Identifiable, Sendable {
        public var id: String
        public var title: String
        public var description: String
        public var points: Int
        public var category: Category

        public init(id: String, title: String, description: String, points: Int, category: Category) {
            self.id = id
            self.title = title
            self.description = description
            self.points = points
            self.category = category
        }
    }

    public struct Progress: Equatable, Sendable {
        public var unlocked: [String: Date]

        public init(unlocked: [String: Date] = [:]) {
            self.unlocked = unlocked
        }

        public var unlockedCount: Int { unlocked.count }
        public var totalCount: Int { LocalAchievements.all.count }
        public var unlockedPoints: Int {
            LocalAchievements.all.reduce(0) { $0 + (unlocked[$1.id] != nil ? $1.points : 0) }
        }
        public var totalPoints: Int {
            LocalAchievements.all.reduce(0) { $0 + $1.points }
        }

        public func unlockedDate(for entry: Entry) -> Date? { unlocked[entry.id] }
    }

    public static let all: [Entry] = [
        // Story (10)
        Entry(id: "story_yakra", title: "A Queen Returned", description: "Defeat Yakra and bring Marle back from 600 AD.", points: 5, category: .story),
        Entry(id: "story_prison", title: "Breakout", description: "Escape Guardia's prison.", points: 5, category: .story),
        Entry(id: "story_robo", title: "Spare Parts", description: "Repair Robo.", points: 5, category: .story),
        Entry(id: "story_masamune", title: "Blade Reborn", description: "Reforge the Masamune.", points: 10, category: .story),
        Entry(id: "story_magus", title: "Castle Siege", description: "Defeat Magus at his castle.", points: 10, category: .story),
        Entry(id: "story_azala", title: "Age of Reptiles", description: "Defeat Azala in the Tyrano Lair.", points: 10, category: .story),
        Entry(id: "story_mt_woe", title: "Floating Mountain", description: "Defeat Giga Gaia on Mt. Woe.", points: 10, category: .story),
        Entry(id: "story_ocean_palace", title: "Into the Depths", description: "Face Lavos in the Ocean Palace.", points: 10, category: .story),
        Entry(id: "story_crono", title: "A Moment Restored", description: "Bring Crono back at Death Peak.", points: 10, category: .story),
        Entry(id: "story_epoch_wings", title: "Wings of Time", description: "Give the Epoch wings.", points: 10, category: .story),
        // Side quests (8)
        Entry(id: "side_fiona", title: "Green Thumb", description: "Help Fiona's forest grow back.", points: 10, category: .sideQuest),
        Entry(id: "side_rainbow_shell", title: "Prism of the Sea", description: "Bring the Rainbow Shell to Guardia Castle.", points: 10, category: .sideQuest),
        Entry(id: "side_sun_stone", title: "Charged by Ages", description: "Charge the Sun Stone.", points: 10, category: .sideQuest),
        Entry(id: "side_northern_ruins", title: "Rest in Peace", description: "Lay Cyrus to rest in the Northern Ruins.", points: 10, category: .sideQuest),
        Entry(id: "side_ozzie", title: "Fort Fall", description: "Drive Ozzie out of his fort.", points: 10, category: .sideQuest),
        Entry(id: "side_geno_dome", title: "Machine Heart", description: "Defeat Mother Brain in the Geno Dome.", points: 10, category: .sideQuest),
        Entry(id: "side_lucca_mother", title: "Second Chance", description: "Save Lucca's mother.", points: 10, category: .sideQuest),
        Entry(id: "side_black_omen", title: "Omen's End", description: "Conquer the Black Omen.", points: 25, category: .sideQuest),
        // Endings (13)
        Entry(id: "ending01", title: "Past the End", description: "See the ending \"Beyond Time\".", points: 10, category: .ending),
        Entry(id: "ending02", title: "Together Again", description: "See the ending \"Reunion\".", points: 10, category: .ending),
        Entry(id: "ending03", title: "Behind the Scenes", description: "See the ending \"The Dream Project\".", points: 10, category: .ending),
        Entry(id: "ending04", title: "Heir to the Throne", description: "See the ending \"The Successor of Guardia\".", points: 10, category: .ending),
        Entry(id: "ending05", title: "Sweet Dreams", description: "See the ending \"Good Night\".", points: 10, category: .ending),
        Entry(id: "ending06", title: "Hero of Legend", description: "See the ending \"The Legendary Hero\".", points: 10, category: .ending),
        Entry(id: "ending07", title: "Forgotten Days", description: "See the ending \"The Unknown Past\".", points: 10, category: .ending),
        Entry(id: "ending08", title: "Faces of the Ages", description: "See the ending \"People of the Times\".", points: 10, category: .ending),
        Entry(id: "ending09", title: "A Promise Kept", description: "See the ending \"The Oath\".", points: 10, category: .ending),
        Entry(id: "ending10", title: "Rule of Reptites", description: "See the ending \"Dino Age\".", points: 10, category: .ending),
        Entry(id: "ending11", title: "The Prophet's Wish", description: "See the ending \"What the Prophet Seeks\".", points: 10, category: .ending),
        Entry(id: "ending12", title: "Looking Back", description: "See the ending \"Memory Lane\".", points: 10, category: .ending),
        Entry(id: "ending13", title: "After the Dream", description: "See the ending \"Dream's Epilogue\".", points: 25, category: .ending),
    ]

    private static let validIDs = Set(all.map(\.id))

    public static func file(in gameFolder: URL) -> URL {
        gameFolder.appending(path: "local_achievements.ini")
    }

    public static func load(in gameFolder: URL) -> Progress {
        guard let text = try? String(contentsOf: file(in: gameFolder), encoding: .utf8) else {
            return Progress()
        }
        return parse(text)
    }

    public static func parse(_ text: String) -> Progress {
        var unlocked: [String: Date] = [:]
        for raw in text.replacingOccurrences(of: "\r\n", with: "\n").split(separator: "\n", omittingEmptySubsequences: true) {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.isEmpty || line.hasPrefix("#") || line.hasPrefix(";") { continue }
            guard let eq = line.firstIndex(of: "=") else { continue }
            let id = line[..<eq].trimmingCharacters(in: .whitespaces)
            let tsString = line[line.index(after: eq)...].trimmingCharacters(in: .whitespaces)
            guard validIDs.contains(id), let ts = TimeInterval(tsString), ts > 0 else { continue }
            unlocked[id] = Date(timeIntervalSince1970: ts)
        }
        return Progress(unlocked: unlocked)
    }
}
