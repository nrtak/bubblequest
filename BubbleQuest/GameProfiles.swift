import Darwin
import Foundation

struct GamePlayer: Codable, Equatable, Identifiable {
    let id: String
    var name: String
    var fileName: String { "\(name)-\(id.prefix(8)).bubblequest" }
}

/// Local player slots. The original slot keeps the existing defaults intact.
final class GameProfiles {
    private struct Index: Codable { var players: [GamePlayer]; var active: String }
    private let registry: UserDefaults
    private let directory: URL
    private let namespace: String
    private var index: Index
    private let key = "localPlayerIndex"
    var players: [GamePlayer] { index.players }
    var active: GamePlayer { index.players.first { $0.id == index.active } ?? index.players[0] }

    init(registry: UserDefaults = .standard, directory: URL? = nil, namespace: String = "BubbleQuest.Player") {
        self.registry = registry
        self.namespace = namespace
        self.directory = directory ?? FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("Players", isDirectory: true)
        if let data = registry.data(forKey: key), let saved = try? JSONDecoder().decode(Index.self, from: data), !saved.players.isEmpty {
            index = saved
        } else {
            index = Index(players: [GamePlayer(id: "original", name: "Player 1")], active: "original")
        }
        saveIndex()
    }

    func defaults(for player: GamePlayer) -> UserDefaults {
        player.id == "original" ? registry : UserDefaults(suiteName: "\(namespace).\(player.id)")!
    }
    func makeProgress() -> GameProgress { GameProgress(defaults: defaults(for: active)) }

    static func cleanName(_ value: String) -> String? {
        let name = value.trimmingCharacters(in: .whitespacesAndNewlines)
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: " _-"))
        guard !name.isEmpty, name.count <= 24, name.unicodeScalars.allSatisfy({ allowed.contains($0) }) else { return nil }
        return name
    }

    @discardableResult
    func create(name: String) -> GamePlayer? {
        guard let name = Self.cleanName(name), !players.contains(where: { $0.name.caseInsensitiveCompare(name) == .orderedSame }) else { return nil }
        persistActive()
        let player = GamePlayer(id: UUID().uuidString, name: name)
        index.players.append(player)
        index.active = player.id
        saveIndex()
        persistActive()
        return player
    }

    @discardableResult
    func select(_ id: String) -> Bool {
        guard players.contains(where: { $0.id == id }) else { return false }
        persistActive()
        index.active = id
        saveIndex()
        return true
    }

    @discardableResult
    func renameActive(_ name: String) -> Bool {
        guard let name = Self.cleanName(name), !players.contains(where: { $0.id != active.id && $0.name.caseInsensitiveCompare(name) == .orderedSame }),
              let position = index.players.firstIndex(where: { $0.id == active.id }) else { return false }
        let previous = index.players[position]
        let renamed = GamePlayer(id: previous.id, name: name)
        guard previous != renamed else { return true }
        if previous.fileName.caseInsensitiveCompare(renamed.fileName) == .orderedSame {
            // Atomic Data writes can reject a differently cased alias of an existing file.
            // Refresh the current spelling, then change its name in one filesystem operation.
            let old = directory.appendingPathComponent(previous.fileName)
            let new = directory.appendingPathComponent(renamed.fileName)
            guard writeSnapshot(for: previous), Darwin.rename(old.path, new.path) == 0 else { return false }
        } else {
            guard writeSnapshot(for: renamed) else { return false }
        }
        index.players[position] = renamed
        saveIndex()

        // A case-only change can refer to the same file. Only remove a distinct old entry.
        let manager = FileManager.default
        if let names = try? manager.contentsOfDirectory(atPath: directory.path),
           names.contains(previous.fileName), names.contains(renamed.fileName) {
            let old = directory.appendingPathComponent(previous.fileName)
            if (try? old.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true {
                try? manager.removeItem(at: old)
            }
        }
        return true
    }

    private static let preferences = Set(["muted", "allAudioMuted", "musicVolume", "effectsVolume"]).union(GameSetting.allCases.map(\.rawValue))
    private static let saveKeys = preferences.union(["starRatingVersion", "courtyardLegacySouvenirs", "courtyardProgressVersion", "unlockedCompanions", "festivalCollection", "unlockedLevel", "unfinishedPuzzle", "pendingLanternWin", "lastSaved", "tutorialSeen", "firstMatchLearned", "selectedAnimal", "selectedHuman", "festivalAdventure", "festivalActivities"])
    private static let savePrefixes = ["levelLives-", "layoutHistory-", "levelResults-", "stars-", "bestScore-", "attempts-", "lastWon-", "lastRemaining-", "buddyWelcomed-", "learned-", "challenge-", "neighborMet-", "hostMet-"]

    private static func isSaveKey(_ key: String) -> Bool {
        saveKeys.contains(key) || savePrefixes.contains(where: key.hasPrefix)
    }

    func deleteActiveProfile() throws {
        let player = active
        let manager = FileManager.default
        // Renaming older saves could leave several snapshots with the same ID suffix.
        if manager.fileExists(atPath: directory.path) {
            let suffix = "-\(player.id.prefix(8)).bubblequest"
            let files = try manager.contentsOfDirectory(at: directory, includingPropertiesForKeys: [.isRegularFileKey])
            let sharedPrefix = players.contains { $0.id != player.id && $0.id.prefix(8) == player.id.prefix(8) }
            for file in files where sharedPrefix ? file.lastPathComponent == player.fileName : file.lastPathComponent.hasSuffix(suffix) {
                if try file.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true {
                    try manager.removeItem(at: file)
                }
            }
        }
        let store = defaults(for: player)
        if player.id != "original" {
            store.removePersistentDomain(forName: "\(namespace).\(player.id)")
        } else {
            for key in store.dictionaryRepresentation().keys where Self.isSaveKey(key) {
                store.removeObject(forKey: key)
            }
        }
        index.players.removeAll { $0.id == player.id }
        if index.players.isEmpty { index.players.append(GamePlayer(id: UUID().uuidString, name: "Player 1")) }
        index.active = index.players[0].id
        saveIndex()
    }

    /// Named, atomic on-device snapshot alongside the normal autosave store.
    @discardableResult
    func persistActive() -> Bool {
        writeSnapshot(for: active)
    }

    private func writeSnapshot(for player: GamePlayer) -> Bool {
        let values = defaults(for: player).dictionaryRepresentation().filter { Self.isSaveKey($0.key) }
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let data = try PropertyListSerialization.data(fromPropertyList: values, format: .binary, options: 0)
            try data.write(to: directory.appendingPathComponent(player.fileName), options: .atomic)
            return true
        } catch { return false }
    }

    private func saveIndex() {
        if let data = try? JSONEncoder().encode(index) { registry.set(data, forKey: key) }
    }
}
