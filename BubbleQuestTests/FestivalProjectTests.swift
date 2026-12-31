import XCTest
import SpriteKit
import UIKit
@testable import BubbleQuest

final class FestivalProjectTests: XCTestCase {
    @MainActor
    func testStoryBeatsBelongToTheRightNeighborhood() throws {
        for project in FestivalProject.all {
            let start = project.levels.lowerBound
            let beats = project.levels.filter { project.storyCue(level: $0) != nil }
            XCTAssertEqual(beats, [start, start + 4, start + 9, start + 14])
            XCTAssertNil(project.storyCue(level: start - 1))
            if let guest = project.chapter.guestArea {
                XCTAssertLessThan(guest, project.area)
                XCTAssertNotNil(FestivalProject.forArea(guest))
            } else {
                XCTAssertEqual(project.area, 0)
            }
            XCTAssertNotEqual(project.residentName, "Neighbor")
            let level = LevelCatalog.level(start + 9)
            let theme = try XCTUnwrap(FestivalMission(midpoint: level.index, goal: level.goal))
            XCTAssertEqual(theme.objective, level.goal.kind)
            XCTAssertNotNil(UIImage(systemName: theme.targetSymbol))
            XCTAssertTrue(theme.mission.contains(theme.targetNoun(count: level.goal.total)))
            XCTAssertNil(FestivalMission(midpoint: level.index, goal: PuzzleGoal()))
            XCTAssertNil(FestivalMission(midpoint: start + 14, goal: level.goal))
        }
    }

    func testHelperFlourishesOnlyRespondToMatchingActions() {
        func reaction(_ id: String, drop: Int = 0, bank: Bool = false,
                      found: Bool = false, water: Bool = false) -> BuddyPersonality.Celebration? {
            BuddyPersonality.celebration(id: id, dropped: drop, bankMatch: bank,
                                         foundItem: found, waterMatch: water)
        }
        XCTAssertNil(reaction("shiba", drop: 4))
        XCTAssertEqual(reaction("white-shiba", drop: 5), .wag)
        XCTAssertEqual(reaction("cream-rabbit", bank: true), .doubleHop)
        XCTAssertEqual(reaction("calico", found: true), .perkUp)
        XCTAssertEqual(reaction("river-otter", water: true), .splash)
        XCTAssertNil(reaction("river-otter", bank: true))
        XCTAssertNil(reaction("calico", drop: 5))
    }

    @MainActor
    func testReturningResidentRemembersProgressWithoutSkippingTheFirstMeeting() throws {
        try withScene(configure: { progress in
            for index in 0..<35 { progress.recordVictory(index: index, score: 100, stars: 2) }
        }) { scene, profiles in
            let ren = FestivalHost.all[1]
            XCTAssertNotNil(scene.childNode(withName: "//festival-visitor-0"))
            XCTAssertFalse(profiles.makeProgress().hasMet(ren))
            scene.showHost(ren)
            func message() -> String? {
                (scene.childNode(withName: "//resident-speech-text") as? SKLabelNode)?.text
            }
            XCTAssertEqual(message(), ren.introduction[0])
            for _ in ren.introduction { scene.handleMenu(["dialogue-next"]) }
            scene.showHost(ren)
            XCTAssertTrue(message()?.contains("lanterns") == true)
            XCTAssertEqual(profiles.makeProgress().completedCount, 35)
        }
    }

    @MainActor
    func testStoryStaysInsideBriefingAndOutOfReplays() throws {
        try withScene(configure: { progress in
            for index in 0..<14 { progress.recordVictory(index: index, score: 100, stars: 2) }
        }) { scene, _ in
            scene.showLevelPage(area: 0)
            scene.handleMenu(["level-14"])
            let portrait = try XCTUnwrap(scene.childNode(withName: "//briefing-story-portrait"))
            let line = try XCTUnwrap(scene.childNode(withName: "//briefing-story-line") as? SKLabelNode)
            let heading = try XCTUnwrap(scene.childNode(withName: "//briefing-mission-heading"))
            XCTAssertTrue(line.text?.contains("Hana") == true)
            XCTAssertGreaterThan(line.frame.minX, portrait.frame.maxX)
            XCTAssertGreaterThan(line.frame.minY, heading.frame.maxY)
            scene.handleMenu(["briefing-back"])
            scene.handleMenu(["level-9"])
            XCTAssertNil(scene.childNode(withName: "//briefing-story-line"))
            XCTAssertTrue((scene.childNode(withName: "//briefing-mission-heading") as? SKLabelNode)?.text?.contains("parcels") == true)
        }
    }

    @MainActor
    func testRevisitGrandFestivalShowsSelectedTeamWithoutGrantingMoreRewards() throws {
        try withScene(configure: { progress in
            for index in 0..<LevelCatalog.levelCount { progress.recordVictory(index: index, score: 100, stars: 2) }
            progress.select(try XCTUnwrap(Companion.all.first { $0.id == "river-otter" }))
            progress.select(try XCTUnwrap(Companion.all.first { $0.id == "emi" }))
            let quest = try XCTUnwrap(FestivalQuest.all.first { $0.id == "pinwheels" })
            progress.adventure.accept(quest, unlockedLevel: progress.unlockedLevel)
            var play = QuestPlay()
            play.bounces = 1; play.dropped = 1
            for level in [30, 32, 34] {
                progress.adventure.recordWin(level: level, play: play, completedLevels: progress.completedCount)
            }
            progress.adventure.chooseStyle(2, for: quest)
            progress.claimProjectReward(area: 10)
        }) { scene, profiles in
            let before = profiles.makeProgress().adventure.rainbowGifts
            scene.showLevelPage(area: 10)
            scene.handleMenu(["nav-festival"])
            scene.handleMenu(["festival-progress"])
            XCTAssertNotNil(scene.childNode(withName: "//project-continue"))
            scene.handleMenu(["project-continue"])
            for id in ["river-otter", "emi"] {
                XCTAssertNotNil(scene.childNode(withName: "//ending-team-" + id))
            }
            for project in FestivalProject.all {
                XCTAssertNotNil(scene.childNode(withName: "//souvenir-art-\(project.area)"))
            }
            XCTAssertNotNil(scene.childNode(withName: "//festival-guest-1"))
            let head = try XCTUnwrap(scene.childNode(withName: "//ending-pinwheel/pinwheel-head"))
            let blade = try XCTUnwrap(head.children.first as? SKShapeNode)
            // SpriteKit stores the same color in extended sRGB. Compare the rendered channels.
            func channels(_ color: UIColor) -> [CGFloat] {
                var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
                XCTAssertTrue(color.getRed(&r, green: &g, blue: &b, alpha: &a))
                return [r, g, b, a]
            }
            for (actual, expected) in zip(channels(blade.fillColor), channels(.systemTeal)) {
                XCTAssertEqual(actual, expected, accuracy: 0.001)
            }
            XCTAssertNotNil(scene.childNode(withName: "//home"))
            XCTAssertNotNil(scene.childNode(withName: "//start-adventure"))
            XCTAssertEqual(profiles.makeProgress().adventure.rainbowGifts, before)
        }
    }

    func testEachStopHasADistinctKeepsakeAndFourLocalMilestones() {
        let projects = FestivalProject.all
        XCTAssertEqual(projects.count, LevelCatalog.areas.count)
        XCTAssertEqual(Set(projects.map { $0.keepsake.title }).count, projects.count)
        XCTAssertEqual(Set(projects.map { $0.keepsake.memory }).count, projects.count)
        for project in projects {
            XCTAssertEqual(project.milestones.count, FestivalProject.thresholds.count)
            XCTAssertNotNil(project.milestoneVisitTitle)
            for clear in 0...LevelCatalog.levelsPerArea {
                let status = FestivalProjectStatus(project: project, cleared: clear, medals: 0, rewardCollected: false)
                XCTAssertEqual(status.stage, clear / 5)
                if !status.complete { XCTAssertTrue(status.milestonePreview.contains(project.milestones[status.stage])) }
            }
        }
    }

    @MainActor
    func testEachEarnedSouvenirMatchesItsAlbumEntry() throws {
        try withScene(configure: { progress in
            for index in 0..<LevelCatalog.levelCount { progress.recordVictory(index: index, score: 100, stars: 1) }
        }) { scene, _ in
            scene.handleMenu(["nav-collection"])
            scene.handleMenu(["album-open"])
            XCTAssertNil(scene.childNode(withName: "//album-tab-replay"))
            for project in FestivalProject.all {
                let card = try XCTUnwrap(scene.childNode(withName: "//album-souvenir-\(project.area)"))
                let art = try XCTUnwrap(card.childNode(withName: "souvenir-art-\(project.area)"))
                XCTAssertTrue(card.frame.contains(art.calculateAccumulatedFrame().offsetBy(dx: card.position.x, dy: card.position.y)))
                scene.handleMenu(scene.interactionNames(at: card.convert(.zero, to: scene)))
                let preview = try XCTUnwrap(scene.childNode(withName: "//album-keepsake-preview"))
                let words = preview.parent?.children.compactMap { ($0 as? SKLabelNode)?.text } ?? []
                XCTAssertTrue(words.contains(project.keepsake.title))
                XCTAssertTrue(words.contains(project.keepsake.memory))
            }
        }
    }

    func testStoriesAndSilhouettesChangeWithTheNeighborhoodAndPreparation() throws {
        let styles = Set(FestivalProject.all.map { String(describing: $0.displayStyle) })
        XCTAssertGreaterThanOrEqual(styles.count, 6)
        for project in FestivalProject.all {
            XCTAssertEqual(project.story(stage: 0), project.invitation)
            let lines = (1...4).map { project.story(stage: $0) }
            XCTAssertEqual(Set(lines).count, 4)
            XCTAssertTrue(lines.allSatisfy { !$0.isEmpty && $0.count < 110 })
            XCTAssertEqual(project.story(stage: 99), project.story(stage: 4))
        }
        XCTAssertEqual(FestivalProject.forArea(7)?.title, "Shota's kite parade")
    }

    @MainActor
    func testCompletedProjectsKeepTheirStoryArtWithinTheCardAndRoadsideConstructionOnTheMap() throws {
        try withScene(configure: { progress in
            for index in 0..<160 { progress.recordVictory(index: index, score: 100, stars: 1) }
        }) { scene, _ in
            for (area, feature) in [(1, "pinwheels"), (2, "lanternWalk"), (3, "picnic"), (7, "kites")] {
                scene.handleMenu(["start-adventure"])
                scene.showLevelPage(area: area)
                scene.handleMenu(["nav-festival"])
                scene.handleMenu(["festival-progress"])
                let display = try XCTUnwrap(scene.childNode(withName: "//project-story-illustration"))
                let frame = display.calculateAccumulatedFrame()
                XCTAssertGreaterThanOrEqual(frame.minY, 355)
                XCTAssertLessThanOrEqual(frame.maxY, 515, "Leave room for the progress text")
                XCTAssertGreaterThanOrEqual(frame.minX, 36)
                XCTAssertLessThanOrEqual(frame.maxX, 354)
                scene.handleMenu(["project-back"])
                XCTAssertNotNil(scene.childNode(withName: "//project-feature-" + feature))
            }
        }
    }

    @MainActor
    func testEveryNeighborhoodShipsItsOwnWideStoryIllustration() throws {
        XCTAssertEqual(Set(FestivalProject.all.map(\.illustrationName)).count, 11)
        for project in FestivalProject.all {
            let image = try XCTUnwrap(UIImage(named: project.illustrationName + ".jpg"), project.illustrationName)
            XCTAssertEqual(image.size.width / image.size.height, 2, accuracy: 0.001)
            XCTAssertGreaterThanOrEqual(image.size.width * image.scale, 954, "Fit a three-times-resolution project card")
        }
    }

    @MainActor
    func testIllustratedFinaleBriefingKeepsInstructionsAndPlaySeparateFromTheArt() throws {
        try withScene(configure: { progress in
            for index in 0..<LevelCatalog.levelCount { progress.recordVictory(index: index, score: 100, stars: 1) }
        }) { scene, profiles in
            scene.handleMenu(["start-adventure"])
            for project in FestivalProject.all {
                scene.handleMenu(["level-\(project.finaleLevel)"])
                let art = try XCTUnwrap(scene.childNode(withName: "//briefing-story-illustration"))
                let artFrame = art.calculateAccumulatedFrame()
                let summary = try XCTUnwrap(scene.childNode(withName: "//briefing-objective-summary"))
                XCTAssertEqual(artFrame.width / artFrame.height, 2, accuracy: 0.001)
                let heading = try XCTUnwrap(scene.childNode(withName: "//briefing-mission-heading"))
                XCTAssertGreaterThan(artFrame.minY, heading.frame.maxY)
                XCTAssertLessThan(summary.frame.maxY, heading.frame.minY)
                let budget = try XCTUnwrap(scene.childNode(withName: "//briefing-shot-budget"))
                XCTAssertGreaterThan(summary.calculateAccumulatedFrame().minY, budget.calculateAccumulatedFrame().maxY + 4)
                XCTAssertNotNil(scene.childNode(withName: "//briefing-play"))
                XCTAssertNil(scene.childNode(withName: "//flying-bubble"))
                XCTAssertEqual(profiles.makeProgress().lives(for: project.finaleLevel).available, 5)
                scene.handleMenu(["briefing-back"])
            }
        }
    }

    func testProjectsCoverTheWholeJourneyAndLinkToAuthoredFinales() {
        XCTAssertEqual(FestivalProject.all.count, LevelCatalog.areas.count)
        XCTAssertEqual(FestivalProject.all.flatMap { Array($0.levels) }, Array(0..<LevelCatalog.levelCount))
        XCTAssertEqual(FestivalProject.thresholds, [5, 10, 15, 20])
        for project in FestivalProject.all {
            XCTAssertTrue(LevelCatalog.level(project.finaleLevel).isMilestone)
            XCTAssertEqual(LevelCatalog.level(project.finaleLevel).objective, FestivalEvent.forLevel(project.finaleLevel)?.objective)
            for step in 0..<4 {
                let site = project.sitePosition(stage: step)
                let marker = FestivalMapLayout.position(project.levels.lowerBound + FestivalProject.thresholds[step] - 1)
                XCTAssertGreaterThan(abs(site.x - marker.x), 90)
            }
        }
    }

    func testOnlyDistinctCampaignClearsAdvancePreparation() throws {
        try withProgress { progress, _ in
            XCTAssertEqual(progress.festivalProject(area: 0)?.stage, 0)
            for index in 0..<5 { progress.recordVictory(index: index, score: 100, stars: 1) }
            for _ in 0..<8 { progress.recordVictory(index: 0, score: 200, stars: 5) }
            XCTAssertEqual(progress.festivalProject(area: 0)?.cleared, 5)
            XCTAssertEqual(progress.festivalProject(area: 0)?.stage, 1)
            XCTAssertEqual(progress.festivalProject(area: 0)?.nextThreshold, 10)
            XCTAssertEqual(progress.festivalProject(area: 1)?.cleared, 0)
            XCTAssertFalse(progress.claimProjectReward(area: 0))
            XCTAssertEqual(progress.adventure.rainbowGifts, 0)
            XCTAssertNil(progress.festivalProject(area: -1))
            XCTAssertFalse(progress.claimProjectReward(area: 11))
        }
    }

    func testAProjectRequiresAllItsLevelsAndPaysOnceAcrossReopening() throws {
        try withProgress { progress, defaults in
            for index in 0..<19 { progress.recordVictory(index: index, score: 100, stars: 1) }
            XCTAssertFalse(progress.claimProjectReward(area: 0))
            progress.recordVictory(index: 19, score: 100, stars: 1)
            XCTAssertTrue(progress.claimProjectReward(area: 0))
            XCTAssertEqual(progress.adventure.rainbowGifts, 1)
            XCTAssertEqual(progress.adventure.bombGifts, 1)
            let reopened = GameProgress(defaults: defaults)
            XCTAssertFalse(reopened.claimProjectReward(area: 0))
            XCTAssertEqual(reopened.adventure.rainbowGifts, 1)
            XCTAssertTrue(try XCTUnwrap(reopened.festivalProject(area: 0)).rewardCollected)
            XCTAssertEqual(reopened.festivalProject(area: 0)?.stage, 4)
        }
    }

    func testOldAdventureDataKeepsItsQuestsWhenProjectLedgerIsAbsent() throws {
        try withProgress { progress, defaults in
            let quest = FestivalQuest.all[0]
            progress.adventure.accept(quest, unlockedLevel: 3)
            let data = try XCTUnwrap(defaults.data(forKey: "festivalAdventure"))
            var object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
            object.removeValue(forKey: "projectRewards")
            defaults.set(try JSONSerialization.data(withJSONObject: object), forKey: "festivalAdventure")
            let restored = GameProgress(defaults: defaults)
            XCTAssertTrue(restored.adventure.accepted(quest))
            XCTAssertFalse(restored.adventure.hasProjectReward(0))
        }
    }

    @MainActor
    func testHomeAndFestivalShareProgressAndKeepRensIntroduction() throws {
        try withScene(configure: { progress in
            for index in 0..<20 { progress.recordVictory(index: index, score: 100, stars: 1) }
        }) { scene, profiles in
            let header = try XCTUnwrap(scene.childNode(withName: "//festival-progress"))
            let festival = try XCTUnwrap(header.childNode(withName: "festival-lights"))
            scene.handleMenu(["nav-play"])
            let home = try XCTUnwrap(scene.childNode(withName: "//festival-lights"))
            XCTAssertEqual(home.children.map { $0.name }, festival.children.map { $0.name })
            XCTAssertEqual(home.accessibilityLabel, festival.accessibilityLabel)
            XCTAssertTrue(home.accessibilityLabel?.contains("0 of 20") == true)
            scene.handleMenu(["start-continue"])
            XCTAssertNotNil(scene.childNode(withName: "//briefing-story-portrait"))
            let words = try XCTUnwrap(scene.childNode(withName: "//briefing-story-line") as? SKLabelNode)
            XCTAssertTrue(words.text?.contains("Ren") == true)
            XCTAssertNil(profiles.makeProgress().checkpoint)
            XCTAssertNil(scene.childNode(withName: "//puzzle-coach"))
        }
    }

    @MainActor
    func testProjectProgressReturnsToMapBeforeRegularLevelSelection() throws {
        try withScene { scene, profiles in
            scene.handleMenu(["all-levels"]); scene.handleMenu(["nav-festival"])
            let header = try XCTUnwrap(scene.childNode(withName: "//festival-progress"))
            XCTAssertTrue(scene.interactionNames(at: header.position).contains("festival-progress"))
            scene.handleMenu(["festival-progress"])
            XCTAssertNotNil(scene.childNode(withName: "//project-construction-stage-0"))
            XCTAssertNotNil(scene.childNode(withName: "//project-keepsake"))
            XCTAssertNil(scene.childNode(withName: "//project-play"))
            XCTAssertNil(scene.childNode(withName: "//level-briefing-card"))
            scene.handleMenu(["project-play"])
            XCTAssertNotNil(scene.childNode(withName: "//project-detail-header"), "An old shortcut cannot launch a level")
            scene.handleMenu(["project-back"])
            XCTAssertNotNil(scene.childNode(withName: "//festival-hub"))
            scene.handleMenu(["home"]); scene.handleMenu(["all-levels"])
            scene.handleMenu(["level-0"])
            XCTAssertNotNil(scene.childNode(withName: "//level-briefing-card"))
            XCTAssertFalse(profiles.makeProgress().adventure.accepted(FestivalQuest.all[0]))
            XCTAssertEqual(profiles.makeProgress().lives(for: 0).available, 5)
        }
    }

    @MainActor
    func testLevel37StaysOnTheMapAndClearedLevelsAreExplicitOptionalReplays() throws {
        try withScene(configure: { progress in
            for index in 0..<36 { progress.recordVictory(index: index, score: 100, stars: 1) }
        }) { scene, profiles in
            XCTAssertNotNil(scene.childNode(withName: "//festival-hub"))
            scene.handleMenu(["festival-progress"])
            XCTAssertNil(scene.childNode(withName: "//project-play"))
            XCTAssertNil(scene.childNode(withName: "//project-continue"))
            XCTAssertNil(scene.childNode(withName: "//project-mastery"))
            XCTAssertNotNil(scene.childNode(withName: "//project-keepsake"))
            scene.handleMenu(["project-back"])
            scene.showLevelPage(area: 1)
            scene.handleMenu(["replay-open"])
            scene.handleMenu(["album-filter-Medals"])
            let replay = try XCTUnwrap(scene.childNode(withName: "//level-20"))
            XCTAssertNil(scene.childNode(withName: "//level-36"))
            scene.handleMenu(scene.interactionNames(at: replay.convert(.zero, to: scene)))
            let card = try XCTUnwrap(scene.childNode(withName: "//level-briefing-card"))
            let headings = card.parent?.children.compactMap { ($0 as? SKLabelNode)?.text } ?? []
            XCTAssertTrue(headings.contains("Replay level 21"), "Optional replays use already-cleared regular levels")
            XCTAssertEqual(profiles.makeProgress().lives(for: 20).available, 5)
            scene.handleMenu(["briefing-back"])
            XCTAssertNotNil(scene.childNode(withName: "//album-filter-Medals"))
            scene.handleMenu(["album-back"])
            XCTAssertNotNil(scene.childNode(withName: "//level-36"))
        }
    }

    @MainActor
    func testHanaAndAkiVisitsUseTheirOwnArtProgressAndOptionalQuests() throws {
        for (clears, area, host, questIDs) in [(0, 0, "hana", [String]()), (6, 0, "hana", ["parcels", "toy"]), (45, 2, "aki", ["lanterns"])] {
            try withScene(configure: { progress in
                for index in 0..<clears { progress.recordVictory(index: index, score: 100, stars: 1) }
            }) { scene, profiles in
                scene.handleMenu(["all-levels"]); scene.handleMenu(["nav-festival"])
                let visit = try XCTUnwrap(scene.childNode(withName: "//festival-hub"))
                let resident = try XCTUnwrap(visit.childNode(withName: "//visit-portrait-" + host) as? SKSpriteNode)
                let crop = try XCTUnwrap(resident.parent as? SKCropNode)
                let frame = try XCTUnwrap(crop.maskNode?.frame)
                let stage = try XCTUnwrap(profiles.makeProgress().festivalProject(area: area)).stage
                let building = try XCTUnwrap(crop.childNode(withName: "project-construction-stage-\(stage)"))
                let source = try XCTUnwrap(UIImage(named: "festival-\(host)-standing"))
                XCTAssertEqual(resident.size.width / resident.size.height, source.size.width / source.size.height, accuracy: 0.001)
                XCTAssertGreaterThan(resident.size.height, 190)
                XCTAssertGreaterThan(resident.frame.minY, frame.minY)
                XCTAssertLessThan(resident.frame.maxY, frame.maxY)
                XCTAssertGreaterThan(resident.zPosition, building.zPosition)
                XCTAssertGreaterThan(building.position.x, resident.position.x)
                XCTAssertGreaterThan(building.xScale, 1)
                XCTAssertLessThanOrEqual(building.calculateAccumulatedFrame().maxX, frame.maxX)
                XCTAssertLessThanOrEqual(building.calculateAccumulatedFrame().maxY, frame.maxY)
                XCTAssertEqual(visit.childNode(withName: "festival-quests") != nil, !questIDs.isEmpty)
                if clears == 0 {
                    let hana = try XCTUnwrap(FestivalHost.all.first { $0.area == area })
                    let alreadyMet = profiles.makeProgress().hasMet(hana)
                    scene.handleMenu(["host-quest-toy"])
                    XCTAssertNotNil(scene.childNode(withName: "//festival-hub"))
                    XCTAssertEqual(profiles.makeProgress().hasMet(hana), alreadyMet)
                }
                for id in questIDs {
                    scene.handleMenu(["festival-quests"])
                    if questIDs.count > 1 {
                        let button = try XCTUnwrap(scene.childNode(withName: "//quest-" + id))
                        scene.handleMenu(scene.interactionNames(at: button.position))
                    }
                    XCTAssertNotNil(scene.childNode(withName: "//quest-accept"))
                    scene.handleMenu(["quest-dialogue-back"])
                    if questIDs.count > 1 { scene.handleMenu(["quest-back"]) }
                    XCTAssertNotNil(scene.childNode(withName: "//festival-hub"))
                }
                scene.handleMenu(["home"])
                XCTAssertNotNil(scene.childNode(withName: "//start-continue"))
                XCTAssertNil(profiles.makeProgress().checkpoint)
            }
        }
    }

    @MainActor
    func testCourtyardHomeAtLevel37SeparatesPlayFromOptionalVisits() throws {
        try withScene(configure: { progress in
            for index in 0..<36 { progress.recordVictory(index: index, score: 100, stars: 1) }
        }) { scene, profiles in
            let home = try XCTUnwrap(scene.childNode(withName: "//festival-hub"))
            XCTAssertNotNil(home.childNode(withName: "//project-construction-stage-3"))
            XCTAssertNotNil(home.childNode(withName: "//courtyard-pinwheel"))
            XCTAssertNil(home.childNode(withName: "//map-route"))
            XCTAssertNil(home.childNode(withName: "continue-stop"))
            let ren = try XCTUnwrap(home.childNode(withName: "//visit-portrait-ren") as? SKSpriteNode)
            let body = scene.convert(CGPoint(x: ren.frame.midX, y: ren.frame.midY), from: home)
            let bodyHits = scene.interactionNames(at: body)
            XCTAssertTrue(bodyHits.contains("visit-portrait-ren"))
            XCTAssertFalse(bodyHits.contains("festival-quests"))
            scene.handleMenu(bodyHits)
            XCTAssertNotNil(scene.childNode(withName: "//festival-hub"))
            let quest = try XCTUnwrap(home.childNode(withName: "festival-quests"))
            XCTAssertLessThan(quest.frame.maxY, ren.frame.minY)
            XCTAssertNil(home.childNode(withName: "courtyard-levels"))
            let questHits = scene.interactionNames(at: scene.convert(quest.position, from: home))
            XCTAssertTrue(questHits.contains("festival-quests"))
            scene.handleMenu(questHits)
            XCTAssertNotNil(scene.childNode(withName: "//quest-accept"))
            scene.handleMenu(["quest-dialogue-back"])
            scene.handleMenu(["nav-collection"])
            scene.handleMenu(["album-open"])
            scene.handleMenu(["album-back"])
            XCTAssertNotNil(scene.childNode(withName: "//garden-open"))
            scene.handleMenu(["home"]); scene.handleMenu(["all-levels"])
            XCTAssertNotNil(scene.childNode(withName: "//level-20"))
            scene.handleMenu(["level-36"])
            XCTAssertNotNil(scene.childNode(withName: "//level-briefing-card"))
            scene.handleMenu(["briefing-back"])
            XCTAssertNotNil(scene.childNode(withName: "//level-grid"))
            let progress = profiles.makeProgress()
            XCTAssertEqual(progress.lives(for: 36).available, 5)
            XCTAssertNil(progress.checkpoint)
            XCTAssertFalse(progress.adventure.accepted(try XCTUnwrap(FestivalQuest.all.first { $0.id == "pinwheels" })))
        }
    }

    @MainActor
    func testLaterPlayerCanRevisitFinishedPavilionAndContinueTheirOwnLevel() throws {
        try withScene(configure: { progress in
            for index in 0..<42 { progress.recordVictory(index: index, score: 120, stars: 2) }
        }) { scene, profiles in
            scene.handleMenu(["all-levels"]); scene.handleMenu(["area-prev"])
            scene.handleMenu(["nav-festival"])
            XCTAssertNotNil(scene.childNode(withName: "//project-construction-stage-4"))
            scene.handleMenu(["home"]); scene.openCurrentPuzzleFromWelcome()
            let card = try XCTUnwrap(scene.childNode(withName: "//level-briefing-card"))
            let overlay = try XCTUnwrap(card.parent)
            XCTAssertTrue(overlay.children.compactMap { ($0 as? SKLabelNode)?.text }.contains("Level 43"))
            XCTAssertEqual(profiles.makeProgress().currentLevel, 42)
            scene.handleMenu(["briefing-back"])
            XCTAssertNotNil(scene.childNode(withName: "//level-grid"))
        }
    }

    @MainActor
    func testCourtyardMilestoneGrowsPavilionAfterSavedLevel25() throws {
        try withScene(configure: { progress in
            for index in 0..<24 { progress.recordVictory(index: index, score: 100, stars: 1) }
            for buddy in Companion.all where progress.unlocked(buddy) { progress.welcome(buddy) }
            let board = BubbleBoard(bubbles: [Cell(row: 0, column: 3): 0, Cell(row: 0, column: 4): 0])
            progress.save(GameCheckpoint(level: 24, board: board, shots: 8, score: 0, current: 0, next: 0,
                                         bag: [0], rainbow: 1, bomb: 1, play: QuestPlay(), goal: PuzzleGoal()))
        }) { scene, profiles in
            XCTAssertNotNil(scene.childNode(withName: "//project-construction-stage-0"))
            scene.handleMenu(["home"]); scene.openCurrentPuzzleFromWelcome(); scene.handleMenu(["briefing-play"])
            scene.launchShot(angle: 0); scene.setActive(false); scene.setActive(true)
            scene.handleMenu(["result-next"])
            XCTAssertNotNil(scene.childNode(withName: "//festival-hub"))
            XCTAssertNotNil(scene.childNode(withName: "//project-construction-stage-1"))
            XCTAssertEqual(profiles.makeProgress().currentLevel, 25)
        }
    }

    @MainActor
    func testAcceptingRensQuestResumesTheSameTry() throws {
        let board = BubbleBoard(bubbles: [Cell(row: 0, column: 3): 0, Cell(row: 0, column: 4): 0])
        try withScene(configure: { progress in
            for index in 0..<35 { progress.recordVictory(index: index, score: 100, stars: 1) }
            XCTAssertTrue(progress.takeTry(for: 33, challenge: false))
            progress.save(GameCheckpoint(level: 33, board: board, shots: 7, score: 125, current: 0, next: 0,
                                         bag: [0], rainbow: 1, bomb: 0, play: QuestPlay(), shotsFired: 2, goal: PuzzleGoal()))
        }) { scene, profiles in
            scene.handleMenu(["festival-quests"]); scene.handleMenu(["quest-accept"])
            XCTAssertNotNil(scene.childNode(withName: "//level-briefing-card"))
            scene.handleMenu(["briefing-play"])
            scene.setActive(false)
            let progress = profiles.makeProgress()
            let saved = try XCTUnwrap(progress.checkpoint)
            XCTAssertEqual(saved.level, 33)
            XCTAssertEqual(saved.board?.bubbles, board.bubbles)
            XCTAssertEqual(saved.shots, 7)
            XCTAssertEqual(saved.score, 125)
            XCTAssertEqual(saved.shotsFired, 2)
            XCTAssertTrue(saved.hasStartedTry)
            XCTAssertEqual(progress.lives(for: 33).available, 4)
        }
    }

    @MainActor
    func testHostMilestoneAndQuestRewardSurviveTheSameWin() throws {
        for (level, questID, host) in [(9, "parcels", "hana"), (54, "lanterns", "aki")] {
            let quest = try XCTUnwrap(FestivalQuest.all.first { $0.id == questID })
            try withScene(configure: { progress in
                for index in 0..<level { progress.recordVictory(index: index, score: 100, stars: 1) }
                progress.adventure.accept(quest, unlockedLevel: level)
                let play = QuestPlay(collected: [questID])
                for index in (level - 2)..<level {
                    progress.adventure.recordWin(level: index, play: play, completedLevels: level)
                }
                let board = BubbleBoard(bubbles: [Cell(row: 0, column: 3): 0, Cell(row: 0, column: 4): 0])
                progress.save(GameCheckpoint(level: level, board: board, shots: 8, score: 0, current: 0, next: 0,
                                             bag: [0], rainbow: 1, bomb: 1, play: play, goal: PuzzleGoal()))
            }) { scene, profiles in
                scene.openCurrentPuzzleFromWelcome()
                scene.handleMenu(["briefing-play"])
                scene.launchShot(angle: 0)
                scene.setActive(false)
                scene.setActive(true)
                scene.handleMenu(["result-next"])
                XCTAssertNotNil(scene.childNode(withName: host == "hana" ? "//market-parcel" : "//walk-lantern"))
                XCTAssertNotNil(scene.childNode(withName: host == "hana" ? "//project-construction-stage-2" : "//project-construction-stage-3"))
                XCTAssertTrue(profiles.makeProgress().adventure.hasPendingReward(quest))
                let spins = profiles.makeProgress().adventure.availableSpins
                scene.handleMenu(["festival-quests"])
                XCTAssertNotNil(scene.childNode(withName: "//quest-earned-reward"))
                scene.handleMenu(["quest-garden"])
                scene.handleMenu(["garden-next"])
                XCTAssertNotNil(scene.childNode(withName: "//garden-plots"))
                scene.handleMenu(["activity-back"])
                XCTAssertNotNil(scene.childNode(withName: "//visit-portrait-" + host))
                XCTAssertFalse(profiles.makeProgress().adventure.hasPendingReward(quest))
                XCTAssertEqual(profiles.makeProgress().adventure.availableSpins, spins)
            }
        }
    }

    @MainActor
    func testLanternMilestoneKeepsRensQuestRewardAvailable() throws {
        let quest = try XCTUnwrap(FestivalQuest.all.first { $0.id == "pinwheels" })
        try withScene(configure: { progress in
            for index in 0..<34 { progress.recordVictory(index: index, score: 100, stars: 1) }
            progress.adventure.accept(quest, unlockedLevel: 34)
            var play = QuestPlay()
            play.bounces = 1
            play.dropped = 1
            for level in [30, 32] {
                progress.adventure.recordWin(level: level, play: play, completedLevels: 34)
            }
            let board = BubbleBoard(bubbles: [Cell(row: 0, column: 3): 0, Cell(row: 0, column: 4): 0])
            progress.save(GameCheckpoint(level: 34, board: board, shots: 8, score: 0, current: 0, next: 0,
                                         bag: [0], rainbow: 1, bomb: 1, play: play, goal: PuzzleGoal()))
        }) { scene, profiles in
            let invitation = try XCTUnwrap(scene.childNode(withName: "//host-milestone-caption") as? SKLabelNode)
            XCTAssertEqual(invitation.text, "Ren: One more level and we can light these lanterns!")
            XCTAssertNotNil(scene.childNode(withName: "//pavilion-lantern-unlit"))
            scene.handleMenu(["home"]); scene.openCurrentPuzzleFromWelcome(); scene.handleMenu(["briefing-play"])
            scene.launchShot(angle: 0); scene.setActive(false); scene.setActive(true)
            func title(_ name: String) -> String? {
                scene.childNode(withName: "//" + name)?.children.compactMap { ($0 as? SKLabelNode)?.text }.first
            }
            XCTAssertEqual(title("result-play"), "Next level")
            XCTAssertEqual(title("result-next"), "Visit Ren's pavilion")
            let primary = try XCTUnwrap(scene.childNode(withName: "//result-play"))
            let visit = try XCTUnwrap(scene.childNode(withName: "//result-next"))
            XCTAssertGreaterThan(primary.frame.width, visit.frame.width)
            XCTAssertGreaterThan(primary.frame.minY, visit.frame.maxY)
            scene.handleMenu(["result-next"])
            XCTAssertNotNil(scene.childNode(withName: "//project-construction-stage-3"))
            XCTAssertNotNil(scene.childNode(withName: "//pavilion-lantern-lit"))
            XCTAssertEqual(title("festival-quests"), "Side quests")
            XCTAssertNotNil(scene.childNode(withName: "//quest-gift-badge"))
            XCTAssertEqual(scene.childNode(withName: "//daily-open")?.position, CGPoint(x: 195, y: 271))
            XCTAssertNil(title("continue-stop"))
            let spins = profiles.makeProgress().adventure.availableSpins
            scene.handleMenu(["festival-quests"])
            XCTAssertNotNil(scene.childNode(withName: "//quest-earned-reward"))
            scene.handleMenu(["quest-dialogue-back"])
            XCTAssertEqual(title("festival-quests"), "Side quests")
            XCTAssertFalse(profiles.makeProgress().adventure.hasPendingReward(quest))
            XCTAssertEqual(profiles.makeProgress().adventure.availableSpins, spins)
            scene.handleMenu(["home"]); scene.handleMenu(["all-levels"]); scene.handleMenu(["nav-festival"])
            XCTAssertNil(scene.childNode(withName: "//pavilion-lantern-unlit"))
            XCTAssertNotNil(scene.childNode(withName: "//pavilion-lantern-lit"))
            let home = try XCTUnwrap(scene.childNode(withName: "//festival-hub"))
            XCTAssertNil(home.action(forKey: "pavilion-light-chime"))
            scene.handleMenu(["home"])
            let play = try XCTUnwrap(scene.childNode(withName: "//start-continue"))
            XCTAssertTrue(play.children.contains { ($0 as? SKLabelNode)?.text == "Play level 36" })
            let center = scene.convert(CGPoint.zero, from: play)
            let hits = scene.interactionNames(at: center)
            XCTAssertFalse(hits.contains("festival-quests"))
            scene.handleMenu(hits)
            XCTAssertNil(scene.childNode(withName: "//level-grid"))
            if scene.childNode(withName: "//briefing-play") != nil { scene.handleMenu(["briefing-play"]) }
            XCTAssertEqual(profiles.makeProgress().checkpoint?.level, 35)
        }
    }

    @MainActor
    func testSavedCourtyardReplayDoesNotPromiseTheLanternReveal() throws {
        try withScene(configure: { progress in
            for index in 0..<34 { progress.recordVictory(index: index, score: 100, stars: 1) }
            let board = BubbleBoard(bubbles: [Cell(row: 0, column: 3): 0, Cell(row: 0, column: 4): 0])
            progress.save(GameCheckpoint(level: 25, board: board, shots: 8, score: 0, current: 0, next: 0,
                                         bag: [0], rainbow: 1, bomb: 1, play: QuestPlay(), goal: PuzzleGoal()))
        }) { scene, profiles in
            let caption = try XCTUnwrap(scene.childNode(withName: "//host-milestone-caption") as? SKLabelNode)
            XCTAssertEqual(caption.text, "Clear one new level here and the lanterns glow")
            scene.handleMenu(["home"]); scene.openCurrentPuzzleFromWelcome(); scene.handleMenu(["briefing-play"])
            scene.launchShot(angle: 0); scene.setActive(false)
            let result = try XCTUnwrap(scene.childNode(withName: "//result"))
            XCTAssertNil(result.childNode(withName: "//pavilion-lantern-unlit"))
            let progress = profiles.makeProgress()
            let status = try XCTUnwrap(progress.festivalProject(area: 1))
            XCTAssertEqual(status.cleared, 14)
            XCTAssertFalse(progress.advancesFestivalProject(status.project, level: 34, challenge: true))
            XCTAssertTrue(progress.advancesFestivalProject(status.project, level: 34, challenge: false))
        }
    }

    @MainActor
    func testLevel34ShowsRensTwoLanternsAndOpensLevel35Directly() throws {
        try withScene(configure: { progress in
            for index in 0..<33 { progress.recordVictory(index: index, score: 100, stars: 1) }
            for buddy in Companion.all where progress.unlocked(buddy) { progress.welcome(buddy) }
            let board = BubbleBoard(bubbles: [Cell(row: 0, column: 3): 0, Cell(row: 0, column: 4): 0])
            progress.save(GameCheckpoint(level: 33, board: board, shots: 8, score: 0, current: 0, next: 0,
                                         bag: [0], rainbow: 1, bomb: 1, play: QuestPlay(), goal: PuzzleGoal()))
        }) { scene, profiles in
            scene.handleMenu(["home"]); scene.openCurrentPuzzleFromWelcome(); scene.handleMenu(["briefing-play"])
            scene.launchShot(angle: 0); scene.setActive(false); scene.setActive(true)
            let next = try XCTUnwrap(scene.childNode(withName: "//result-next"))
            XCTAssertTrue(next.children.contains { ($0 as? SKLabelNode)?.text == "Next level" })
            let feature = try XCTUnwrap(scene.childNode(withName: "//result-earned"))
            let lamps = feature.children.filter { $0.name == "pavilion-lantern-unlit" }
            XCTAssertEqual(lamps.count, 2)
            let words = try XCTUnwrap(feature.childNode(withName: "result-detail") as? SKLabelNode)
            XCTAssertEqual(words.text, "Ren: One more level and we can light these lanterns!")
            for lamp in lamps { XCTAssertLessThan(lamp.calculateAccumulatedFrame().maxX, words.frame.minX) }
            scene.handleMenu(["result-next"])
            XCTAssertNotNil(scene.childNode(withName: "//level-briefing-card"))
            XCTAssertEqual(profiles.makeProgress().lives(for: 34).available, 5)
            scene.handleMenu(["briefing-back"])
            XCTAssertNotNil(scene.childNode(withName: "//level-grid"))
        }
    }

    @MainActor
    func testFinaleOpensTheCelebrationAndDoesNotPayForRevisiting() throws {
        try withScene(configure: { progress in
            for index in 0..<19 { progress.recordVictory(index: index, score: 100, stars: 1) }
            let board = BubbleBoard(bubbles: [Cell(row: 0, column: 3): 0, Cell(row: 0, column: 4): 0])
            progress.save(GameCheckpoint(level: 19, board: board, shots: 20, score: 0, current: 0, next: 1,
                                         bag: [], rainbow: 1, bomb: 1, play: QuestPlay(), goal: PuzzleGoal()))
        }) { scene, profiles in
            scene.openCurrentPuzzleFromWelcome(); scene.handleMenu(["briefing-play"])
            scene.launchShot(angle: 0); scene.setActive(false); scene.setActive(true)
            XCTAssertEqual(profiles.makeProgress().adventure.rainbowGifts, 1)
            XCTAssertEqual(profiles.makeProgress().adventure.bombGifts, 1)
            scene.continueAfterResult()
            XCTAssertNotNil(scene.childNode(withName: "//project-story-illustration"))
            scene.handleMenu(["project-back"])
            scene.handleMenu(["festival-progress"])
            XCTAssertEqual(profiles.makeProgress().adventure.rainbowGifts, 1)
        }
    }

    private func withProgress(_ check: (GameProgress, UserDefaults) throws -> Void) throws {
        let suite = "FestivalProject-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        try check(GameProgress(defaults: defaults), defaults)
    }

    @MainActor
    private func withScene(configure: (GameProgress) throws -> Void = { _ in },
                           check: (FestivalScene, GameProfiles) throws -> Void) throws {
        let suite = "ProjectScene-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(suite)
        defer { defaults.removePersistentDomain(forName: suite); try? FileManager.default.removeItem(at: directory) }
        let profiles = GameProfiles(registry: defaults, directory: directory, namespace: suite)
        let progress = profiles.makeProgress(); progress.tutorialSeen = true; progress.practiceDone = true
        try configure(progress)
        let scene = FestivalScene(size: CGSize(width: 390, height: 844), profiles: profiles)
        let view = SKView(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        view.presentScene(scene); defer { view.presentScene(nil) }
        if progress.currentLevel / LevelCatalog.levelsPerArea == 1 {
            scene.handleMenu(["all-levels"]); scene.handleMenu(["nav-festival"])
        }
        try check(scene, profiles)
    }
}
