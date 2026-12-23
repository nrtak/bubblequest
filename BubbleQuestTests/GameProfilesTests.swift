import XCTest
@testable import BubbleQuest

final class GameProfilesTests: XCTestCase {
    func testRenameKeepsProgressAndOneSnapshotAcrossRelaunch() throws {
        let suite = "ProfileRename.\(UUID().uuidString)"
        let registry = try XCTUnwrap(UserDefaults(suiteName: suite))
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(suite)
        defer { registry.removePersistentDomain(forName: suite); try? FileManager.default.removeItem(at: folder) }
        let profiles = GameProfiles(registry: registry, directory: folder, namespace: suite)
        profiles.makeProgress().recordVictory(index: 0, score: 500, stars: 3)
        XCTAssertTrue(profiles.persistActive())
        XCTAssertTrue(profiles.renameActive("Hana"))
        XCTAssertTrue(profiles.renameActive("HANA"))
        let reopened = GameProfiles(registry: registry, directory: folder, namespace: suite)
        XCTAssertEqual(reopened.active.name, "HANA")
        XCTAssertEqual(reopened.makeProgress().totalStars, 3)
        let files = try FileManager.default.contentsOfDirectory(atPath: folder.path)
        XCTAssertEqual(files, [reopened.active.fileName])
        let data = try Data(contentsOf: folder.appendingPathComponent(reopened.active.fileName))
        let snapshot = try XCTUnwrap(PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])
        XCTAssertEqual(snapshot["stars-0"] as? Int, 3)
    }

    func testFailedRenameKeepsOriginalNameAndSave() throws {
        let suite = "BlockedRename.\(UUID().uuidString)"
        let registry = try XCTUnwrap(UserDefaults(suiteName: suite))
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(suite)
        defer { registry.removePersistentDomain(forName: suite); try? FileManager.default.removeItem(at: folder) }
        let profiles = GameProfiles(registry: registry, directory: folder, namespace: suite)
        let original = profiles.active
        profiles.makeProgress().recordVictory(index: 0, score: 500, stars: 3)
        XCTAssertTrue(profiles.persistActive())
        let originalURL = folder.appendingPathComponent(original.fileName)
        let before = try Data(contentsOf: originalURL)
        let blocked = GamePlayer(id: original.id, name: "Hana")
        try FileManager.default.createDirectory(at: folder.appendingPathComponent(blocked.fileName), withIntermediateDirectories: false)
        XCTAssertFalse(profiles.renameActive(blocked.name))
        let reopened = GameProfiles(registry: registry, directory: folder, namespace: suite)
        XCTAssertEqual(reopened.active, original)
        XCTAssertEqual(reopened.makeProgress().totalStars, 3)
        XCTAssertEqual(try Data(contentsOf: originalURL), before)
    }

    func testDeletingActiveProfileRemovesPreferencesAndHistoricalBackupsOnlyForThatPlayer() throws {
        let suite = "ProfileDeleteGuest.\(UUID().uuidString)"
        let registry = try XCTUnwrap(UserDefaults(suiteName: suite))
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(suite)
        defer { registry.removePersistentDomain(forName: suite); try? FileManager.default.removeItem(at: folder) }
        let profiles = GameProfiles(registry: registry, directory: folder, namespace: suite)
        let original = profiles.active
        profiles.makeProgress().recordVictory(index: 0, score: 880, stars: 5)
        let guest = try XCTUnwrap(profiles.create(name: "Ren"))
        defer { registry.removePersistentDomain(forName: "\(suite).\(guest.id)") }
        let store = profiles.defaults(for: guest)
        let progress = profiles.makeProgress()
        progress.recordVictory(index: 1, score: 500, stars: 4)
        progress.recordOutcome(index: 1, won: true, shotsRemaining: 2)
        progress.recordChallenge(0)
        progress.tutorialSeen = true
        progress.toggle(.music)
        store.set(4, forKey: "musicVolume")
        progress.adventure.synchronize(completedLevels: 5)
        XCTAssertTrue(profiles.renameActive("Ren Two"))
        XCTAssertFalse(FileManager.default.fileExists(atPath: folder.appendingPathComponent(guest.fileName).path))
        // Simulate a backup left by a pre-1.0 rename.
        try Data().write(to: folder.appendingPathComponent(guest.fileName))
        try profiles.deleteActiveProfile()
        let reopened = GameProfiles(registry: registry, directory: folder, namespace: suite)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: folder.path), [original.fileName])
        XCTAssertEqual(reopened.active, original)
        XCTAssertEqual(reopened.makeProgress().totalStars, 5)
        XCTAssertNil(store.object(forKey: "musicVolume"))
        XCTAssertFalse(reopened.select(guest.id))
    }

    func testDeletingLastProfileAlsoClearsOriginalSaveAndStartsFreshAfterRelaunch() throws {
        let suite = "ProfileDelete.\(UUID().uuidString)"
        let registry = try XCTUnwrap(UserDefaults(suiteName: suite))
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(suite)
        defer { registry.removePersistentDomain(forName: suite); try? FileManager.default.removeItem(at: folder) }
        let profiles = GameProfiles(registry: registry, directory: folder, namespace: suite)
        registry.set("keep", forKey: "unrelated")
        profiles.makeProgress().toggle(.contrast)
        profiles.makeProgress().recordVictory(index: 5, score: 840, stars: 3)
        XCTAssertTrue(profiles.renameActive("First save"))
        try profiles.deleteActiveProfile()
        let reopened = GameProfiles(registry: registry, directory: folder, namespace: suite)
        defer { registry.removePersistentDomain(forName: "\(suite).\(reopened.active.id)") }
        XCTAssertEqual(reopened.players.count, 1)
        XCTAssertNotEqual(reopened.active.id, "original")
        XCTAssertEqual(reopened.active.name, "Player 1")
        XCTAssertEqual(reopened.makeProgress().unlockedLevel, 0)
        XCTAssertNil(registry.object(forKey: "stars-5"))
        XCTAssertNil(registry.object(forKey: GameSetting.contrast.rawValue))
        XCTAssertEqual(registry.string(forKey: "unrelated"), "keep")
        XCTAssertTrue(try FileManager.default.contentsOfDirectory(atPath: folder.path).isEmpty)
    }

    func testExistingSaveAndNewPlayerRemainIndependentAfterReopening() throws {
        let namespace = "ProfileTests.\(UUID().uuidString)"
        let registry = try XCTUnwrap(UserDefaults(suiteName: namespace))
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(namespace)
        defer { registry.removePersistentDomain(forName: namespace); try? FileManager.default.removeItem(at: directory) }
        let original = GameProgress(defaults: registry)
        original.recordVictory(index: 4, score: 900, stars: 5)
        original.recordOutcome(index: 4, won: true, shotsRemaining: 6)
        original.recordCollection(level: 4, stars: 5, boosters: 0, banks: 0)
        original.adventure.synchronize(completedLevels: 5)
        original.tutorialSeen = true
        original.save(GameCheckpoint(level: 4, board: LevelCatalog.level(4).board, shots: 12, score: 200, current: 0, next: 1, bag: [0, 1], rainbow: 1, bomb: 1, play: QuestPlay()))
        let profiles = GameProfiles(registry: registry, directory: directory, namespace: namespace)
        XCTAssertEqual(profiles.makeProgress().unlockedLevel, 5)
        let guest = try XCTUnwrap(profiles.create(name: "Mika"))
        defer { registry.removePersistentDomain(forName: "\(namespace).\(guest.id)") }
        XCTAssertEqual(profiles.makeProgress().totalStars, 0)
        XCTAssertNil(profiles.makeProgress().checkpoint)
        XCTAssertFalse(profiles.makeProgress().tutorialSeen)
        XCTAssertEqual(profiles.makeProgress().adventure.availableSpins, 0)
        profiles.makeProgress().recordVictory(index: 0, score: 100, stars: 1)
        profiles.makeProgress().recordOutcome(index: 0, won: true, shotsRemaining: 5)
        profiles.makeProgress().recordCollection(level: 0, stars: 1, boosters: 0, banks: 0)
        XCTAssertTrue(profiles.persistActive())
        let reopened = GameProfiles(registry: registry, directory: directory, namespace: namespace)
        XCTAssertEqual(reopened.active.id, guest.id)
        XCTAssertEqual(reopened.makeProgress().totalStars, 1)
        XCTAssertEqual(reopened.makeProgress().levelResults(0).wins, 1)
        XCTAssertEqual(reopened.makeProgress().levelResults(4).wins, 0)
        XCTAssertEqual(reopened.makeProgress().collection.medals[0], [.noBoosters])
        XCTAssertNil(reopened.makeProgress().collection.medals[4])
        XCTAssertTrue(reopened.select("original"))
        XCTAssertEqual(reopened.makeProgress().totalStars, 5)
        XCTAssertEqual(reopened.makeProgress().levelResults(4).wins, 1)
        XCTAssertEqual(reopened.makeProgress().levelResults(0).wins, 0)
        XCTAssertNil(reopened.makeProgress().collection.medals[0])
        XCTAssertEqual(reopened.makeProgress().collection.medals[4]?.count, 2)
        XCTAssertEqual(reopened.makeProgress().bestScore(4), 900)
        XCTAssertEqual(reopened.makeProgress().checkpoint?.score, 200)
        XCTAssertTrue(reopened.makeProgress().tutorialSeen)
        let data = try Data(contentsOf: directory.appendingPathComponent(guest.fileName))
        let saved = try XCTUnwrap(PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])
        XCTAssertEqual(saved["stars-0"] as? Int, 1)
        XCTAssertNil(saved["localPlayerIndex"])
        XCTAssertNotNil(saved["levelResults-0"] as? Data)
        XCTAssertNotNil(saved["festivalCollection"] as? Data)
    }

    func testSaveNamesCannotCollideOrEscapeTheSaveFolder() throws {
        let namespace = "ProfileNames.\(UUID().uuidString)"
        let registry = try XCTUnwrap(UserDefaults(suiteName: namespace))
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(namespace)
        defer { registry.removePersistentDomain(forName: namespace); try? FileManager.default.removeItem(at: directory) }
        let profiles = GameProfiles(registry: registry, directory: directory, namespace: namespace)
        XCTAssertNil(profiles.create(name: "../Other"))
        XCTAssertNil(profiles.create(name: "  "))
        let guest = try XCTUnwrap(profiles.create(name: "  Guest  "))
        defer { registry.removePersistentDomain(forName: "\(namespace).\(guest.id)") }
        XCTAssertEqual(guest.name, "Guest")
        XCTAssertNil(profiles.create(name: "guest"))
        XCTAssertFalse(profiles.renameActive("Player 1"))
        XCTAssertTrue(profiles.renameActive("Summer Save"))
        XCTAssertTrue(profiles.select("original"))
        XCTAssertEqual(profiles.makeProgress().totalStars, 0)
        XCTAssertFalse(profiles.select("missing"))
    }
}
