import SpriteKit
import UIKit

enum GameplayHUDLayout {
    static let goalCenter = CGPoint(x: 195, y: 752)
    static let settingsCenter = CGPoint(x: 52, y: 76)
    static let goalSize = CGSize(width: 286, height: 44)
    static let rescueDestination = CGPoint(x: goalCenter.x - 115, y: goalCenter.y)
    // Temporary hints borrow the title slot, leaving the icon and tally visible.
    // Allow for the banner stroke and rescue pulse between the two fixed elements.
    static let feedbackCenter = CGPoint(x: 187, y: goalCenter.y)
    static let feedbackWidth: CGFloat = 158
    static let feedbackTextWidth = feedbackWidth - 12
    static let rescuePulseScale: CGFloat = 1.06
}

final class FestivalScene: SKScene {
    private let palette: [UIColor] = [UIColor(red: 1, green: 0.36, blue: 0.53, alpha: 1), .systemYellow, .systemBlue, .systemGreen, .systemPurple]
    private let radius: CGFloat = 21
    private let left: CGFloat = 48
    private let ceiling: CGFloat = 688
    private let rackRestY: CGFloat = 717
    private let origin = CGPoint(x: 195, y: 176)
    private var board = BubbleBoard()
    private var puzzleGoal = PuzzleGoal()
    private var shotBankCount = 0
    private var bankMatches = 0
    private var boosterShots = 0
    private var warnedLowBoard = false
    private var resultsArea = 0
    private var albumTab = "souvenirs"
    private let replaysPerPage = 10
    private var albumPage = 0
    private var albumArea = 0
    private var albumSelection = 0
    private var replayFilter = ReplayFilter.stars
    private var replayingForGoals = false
    private var earnedMedals: Set<ChallengeMedal> = []
    private var earnedCourtyardSouvenir = false
    private var questProgressLine: String?
    private var courtyardWelcomeArea: Int?
    private var previewReturnMenu = "levels"
    private var welcomedCompanion: Companion?
    // A previous unlock belongs in Collection, never on an unrelated result.
    private var resultCompanion: Companion?
    private var announcedWelcomeArea: Int?
    private var courtyardWelcomeAction = "levels"
    private var residentMilestone: String?
    private var newlyCompletedProjectArea: Int?
    private var celebrationAfterQuest: Bool {
        guard let area = newlyCompletedProjectArea, completedQuests.first?.area == area else { return false }
        // With two rewards, let the player visit either one before leaving the list.
        if completedQuests.count > 1 { return menuKind == "quests" && questArea == area }
        return selectedQuest?.id == completedQuests.first?.id
    }
    private var projectArea = 0
    private var nodes: [Cell: SKNode] = [:]
    private var companionTextures: [String: SKTexture] = [:]
    private var symbolTextures: [String: SKTexture] = [:]
    private let profiles: GameProfiles
    private lazy var progress = profiles.makeProgress()
    var requestAbout: (() -> Void)?
    var requestPlayerName: ((String, @escaping (String?) -> Void) -> Void)?
    private var playersPage = 0
    private let audio = FestivalAudio()
    private let gameRoot = SKNode()
    private let dangerPennant = SKShapeNode()
    private let dangerCaption = SKLabelNode(fontNamed: "AvenirNext-Bold")

    private func lowestCenter(in position: BubbleBoard, offset: Double) -> Double {
        guard let lowest = position.bubbles.keys.max(by: { $0.row < $1.row }) else { return .infinity }
        return BubbleGeometry.point(lowest, ceilingOffset: offset).y
    }

    private var lowestBubbleY: CGFloat { CGFloat(lowestCenter(in: board, offset: ceilingOffset)) }
    private var crossedDangerLine: Bool { lowestBubbleY < CGFloat(BubbleGeometry.lossLine) }

    // Both the preview and the committed shot use the same saved pressure schedule.
    private func offsetAfterShot(_ fired: Int) -> Double {
        let scheduled = activeLevel.ceilingOffset(after: fired, seed: pressureSeed, balanceVersion: pressureBalanceVersion)
        let timed = Double(timedPressure.drops) * activeLevel.timedCeilingStep
        return max(ceilingOffset, min(BubbleGeometry.maximumCeilingOffset, scheduled + timed))
    }

    private var briefingGoal: PuzzleObjective = .clear
    private var briefingSpecials: [SpecialBubble] = []
    private var briefingObstacles: [String] = []
    private var briefingRestores = false
    weak var glassHost: FestivalGlassHost?
    private static let summerCourtyard = 1
    private var briefingOrigin = "title"
    private var replacementReadyAt: TimeInterval = 0
    private var warnedSave: String?
    private var replacedSave: String? {
        guard dailyPuzzle == nil, !briefingRestores, let saved = progress.checkpoint,
              saved.level != level || (saved.challenge ?? false) != challengeMode else { return nil }
        return "\(saved.challenge == true ? "challenge" : "level") \(saved.level + 1)"
    }
    private var milestoneVisitTitle: String?
    private var mapArea = 0
    private var pressureBalanceVersion = GameLevel.balanceVersion
    private var menuKind = "title" { didSet { updateMusic() } }
    private var lastMenuFeedback: TimeInterval = -10
    private var puzzleInputReadyAt: TimeInterval = 0
    private let menuSelection = UISelectionFeedbackGenerator()
    private var musicMenu = "title"
    private var returnMenu = "game"
    private var teamKind: Companion.Kind = .human
    private var attemptCounted = false
    // A temporary menu must never authorize the first shot.
    private var awaitingReadyTap = false
    private var lastCharacterReactionTime: TimeInterval = -10
    private var lastLivesRefresh: TimeInterval = -10
    private var boosterPress: (touch: UITouch, name: String, began: TimeInterval, explained: Bool)?
    private var menuReadyAt: TimeInterval = 0
    private var lastPresentation: String?
    private var aimTouch: UITouch?
    private var pendingFlight: (landing: Cell?, kind: BubbleShot)?
    private var armed: BubbleShot?
    private var rainbowLeft = 1
    private var bombLeft = 1
    private var colorBag: [Int] = []
    private var introHost: FestivalHost?
    private var dialoguePage = 0
    private var questReturnMenu = "festival-hub"
    private var tutorialPage = 0
    private var suspended = false
    private let playfield = SKNode()
    private let guide = SKNode()
    private var aimDots: [SKShapeNode] = []
    private var aimHighlights: [SKShapeNode] = []
    private var aimBounces: [SKShapeNode] = []
    private let aimOutcome = SKShapeNode(rectOf: CGSize(width: GameplayHUDLayout.feedbackWidth, height: 27), cornerRadius: 13)
    private let aimWords = SKLabelNode(fontNamed: "AvenirNext-Bold")
    private let landingRing = SKShapeNode(circleOfRadius: 20)
    private let landingArt = SKSpriteNode()
    private var counterLacquer = FestivalStyle.ink
    private var lastBankPoint: BubblePoint?
    private let shotsLabel = SKLabelNode(fontNamed: FestivalStyle.controlFont)
    private let status = SKLabelNode(fontNamed: "AvenirNext-Medium")
    private var loaded: SKNode?
    private var nextNode: SKNode?
    private var projectile: SKNode?
    private var handwheelTarget: CGFloat?
    private var aimGesture = AimGesture()
    private var guidedFlight: BubbleFlight?
    private var loadingBubble = false
    private var currentColor = 0
    private var nextColor = 1
    private var shots = 24
    private var attemptShotBudget = 24
    private var pressureSeed: UInt64 = 0
    private var shotsFired = 0
    private var layoutSeed: UInt64?
    private var generatedLevel: GameLevel?
    private var activeLevel: GameLevel { generatedLevel ?? LevelCatalog.level(level) }
    // Resolve the same display names on Home, in a briefing and on the board.
    // A legacy save can have a different goal from today's version of the level.
    private static func missionContext(level: Int, goal: PuzzleGoal, campaign: Bool, version: Int)
        -> (event: FestivalEvent?, theme: FestivalMission?) {
        guard campaign, version >= 7 else { return (nil, nil) }
        if let event = FestivalEvent.forLevel(level), goal.kind == event.objective, goal.total == event.goal.total {
            return (event, FestivalMission(event: event, level: level))
        }
        return (nil, FestivalMission(midpoint: level, goal: goal))
    }

    private var activeMission: (event: FestivalEvent?, theme: FestivalMission?) {
        Self.missionContext(level: level, goal: puzzleGoal, campaign: dailyPuzzle == nil && !challengeMode,
                            version: pressureBalanceVersion)
    }
    private var currentFestivalEvent: FestivalEvent? { activeMission.event }
    private var currentMission: FestivalMission? { activeMission.theme }
    private var ceilingOffset = 0.0
    private var ceilingMoving = false
    private var timedPressure = TimedCeilingPressure()
    private var lastPressureFrame: TimeInterval?
    private var level = 0
    private var score = 0
    private var finished = false
    private var won = false
    private let scenery = SKNode()
    private var aiming = false {
        didSet { scenery.isPaused = aiming || scenery.isHidden }
    }
    private var levelMenu: SKNode?
    private var backdrop: SKSpriteNode?
    private var questPlay = QuestPlay()
    private var completedQuests: [FestivalQuest] = []
    private var selectedQuest: FestivalQuest?
    private var questArea = 0
    private var pendingWheelPrize: FestivalPrize?
    private var wheelSpinning: Bool { menuKind == "wheel" && pendingWheelPrize != nil }
    private var pendingGift: BubbleShot?
    private var hasStartedPuzzle = false
    private var freeRainbow = true
    private var freeBomb = true
    private var dailyPuzzle: DailyFestivalPuzzle?
    private var dailyMenuDate = Date.distantPast
    private static let dailyCalendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }()
    private var playingDailyKey: String?
    private var earnedDailyReward = false
    private var gardenSelection: GardenDecoration? = .blossoms
    private var gardenReturnArea: Int?
    private var gardenFromCollection = false
    private var attemptCheckpoint: GameCheckpoint? {
        if let dailyPuzzle { return progress.activities.checkpoint(for: dailyPuzzle) }
        return progress.checkpoint
    }
    private var challengeMode = false
    private var playingChallenge = false
    private var specialToLearn: SpecialBubble?
    private var motionObservers: [NSObjectProtocol] = []
    private var wasQuiet = FestivalStyle.quiet

    private static func defaultProfiles() -> GameProfiles {
        if ProcessInfo.processInfo.arguments.contains("--pinwheel-preview") {
            let suite = "BubbleQuest.PinwheelPlaytest"
            return GameProfiles(registry: UserDefaults(suiteName: suite)!,
                                directory: FileManager.default.temporaryDirectory.appendingPathComponent(suite),
                                namespace: suite)
        }
        return GameProfiles(registry: ProcessInfo.processInfo.arguments.contains(where: { $0.hasSuffix("-preview") }) ? UserDefaults(suiteName: "BubbleQuestPreview")! : .standard)
    }

    init(size: CGSize, profiles: GameProfiles) {
        self.profiles = profiles
        super.init(size: size)
    }

    override convenience init(size: CGSize) { self.init(size: size, profiles: Self.defaultProfiles()) }

    required init?(coder: NSCoder) {
        profiles = Self.defaultProfiles()
        super.init(coder: coder)
    }

    deinit {
        for observer in motionObservers { NotificationCenter.default.removeObserver(observer) }
    }

    override func didMove(to view: SKView) {
        guard children.isEmpty else { return }
        view.preferredFramesPerSecond = 60
        let changes: [Notification.Name] = [.NSProcessInfoPowerStateDidChange,
                                            UIAccessibility.reduceMotionStatusDidChangeNotification,
                                            UIAccessibility.darkerSystemColorsStatusDidChangeNotification]
        motionObservers = changes.map { name in
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                self?.updateControlLayout()
            }
        }
        // Native menu artwork sits behind the transparent SpriteKit view.
        // Keep startup from covering it with an opaque scene background.
        backgroundColor = glassHost == nil ? UIColor(red: 0.12, green: 0.14, blue: 0.28, alpha: 1) : .clear
        addChild(gameRoot)
        decorate()
        progress.adventure.synchronize(completedLevels: progress.completedCount)
        gameRoot.addChild(playfield)
        gameRoot.addChild(guide)
        aimOutcome.name = "aim-outcome"; aimOutcome.position = GameplayHUDLayout.feedbackCenter
        aimOutcome.zPosition = 13; aimOutcome.fillColor = FestivalStyle.ink; aimOutcome.strokeColor = .clear
        aimWords.verticalAlignmentMode = .center; aimWords.fontColor = .white
        aimOutcome.addChild(aimWords)
        shotsLabel.fontSize = 20
        shotsLabel.numberOfLines = 1
        shotsLabel.preferredMaxLayoutWidth = 74
        shotsLabel.name = "shots-remaining"
        shotsLabel.verticalAlignmentMode = .center
        shotsLabel.position = CGPoint(x: 0, y: 8)
        shotsLabel.zPosition = 8
        gameRoot.childNode(withName: "shots-counter")?.addChild(shotsLabel)
        iconButton("pause.fill", name: "game-menu", point: GameplayHUDLayout.settingsCenter)
        boosterButton(.rainbow, name: "rainbow", point: CGPoint(x: 263, y: 76))
        boosterButton(.bomb, name: "bomb", point: CGPoint(x: 330, y: 76))
        if ProcessInfo.processInfo.arguments.contains("--pinwheel-preview") {
            // Relaunch for each tester to present the same board and the same two colors.
            let pinwheel = LevelCatalog.level(34)
            progress.tutorialSeen = true
            if progress.unlockedLevel < pinwheel.index {
                progress.recordVictory(index: pinwheel.index - 1, score: 100, stars: 1)
            }
            progress.save(GameCheckpoint(level: pinwheel.index, board: pinwheel.board, shots: pinwheel.shots,
                                         score: 0, current: 0, next: 1, bag: [], rainbow: 0, bomb: 0,
                                         play: QuestPlay(), goal: pinwheel.goal))
            level = pinwheel.index
            resumeSavedPuzzle(confirmed: true)
            return
        }
        level = progress.unlockedLevel
        if ProcessInfo.processInfo.arguments.contains("--dusk-preview") { level = 89 }
        if ProcessInfo.processInfo.arguments.contains("--courtyard-preview") { level = 20 }
        if ProcessInfo.processInfo.arguments.contains("--water-preview") { level = 5 }
        if ProcessInfo.processInfo.arguments.contains("--tea-preview") { level = 34 }
        if ProcessInfo.processInfo.arguments.contains("--aki-preview") { level = 40 }
        if ProcessInfo.processInfo.arguments.contains("--lantern-preview") { level = 42 }
        if ProcessInfo.processInfo.arguments.contains("--pearl-preview") { level = 62 }
        if ProcessInfo.processInfo.arguments.contains("--spark-preview") { level = 82 }
        if ProcessInfo.processInfo.arguments.contains("--beach-preview") { level = 140 }
        if ProcessInfo.processInfo.arguments.contains("--hill-preview") { level = 180 }
        if ProcessInfo.processInfo.arguments.contains("--summer-neighbor-preview") { level = 120 }
        if ProcessInfo.processInfo.arguments.contains("--summer-buddies-preview") { level = 120 }
        if ProcessInfo.processInfo.arguments.contains("--summer-map-preview") { level = 140 }
        let summerPreview = ["--beach-preview", "--hill-preview", "--summer-neighbor-preview", "--summer-buddies-preview", "--summer-map-preview"].contains(where: ProcessInfo.processInfo.arguments.contains)
        if summerPreview {
            for index in 0..<LevelCatalog.levelCount { progress.recordVictory(index: index, score: 200, stars: 1) }
            if let otter = Companion.all.first(where: { $0.id == "river-otter" }) { progress.select(otter) }
        }
        mapArea = level / LevelCatalog.levelsPerArea
        if ProcessInfo.processInfo.arguments.contains("--buddy-preview") {
            for index in 0..<20 { progress.recordVictory(index: index, score: 200, stars: 1) }
        }
        if ProcessInfo.processInfo.arguments.contains("--purple-preview") {
            for index in 0..<81 { progress.recordVictory(index: index, score: 200, stars: 1) }
            let quest = FestivalQuest.all[1]
            progress.adventure.accept(quest, unlockedLevel: progress.unlockedLevel)
            for index in 20..<23 { progress.adventure.recordWin(level: index, play: QuestPlay(bounces: 1, dropped: 1), completedLevels: progress.completedCount) }
            if let purple = Companion.all.first(where: { $0.atlasIndex == 9 }) { progress.select(purple) }
        }
        // Home reads the saved summary. Build the board only when entering play.
        if ProcessInfo.processInfo.arguments.contains(where: { $0.hasSuffix("-preview") }) {
            startLevel()
        } else {
            hasStartedPuzzle = false
            level = progress.currentLevel
        }
        if ProcessInfo.processInfo.arguments.contains("--polish-title-preview") { showTitle() }
        else if ProcessInfo.processInfo.arguments.contains("--polish-menu-preview") { hasStartedPuzzle = true; showGameMenu() }
        else if ProcessInfo.processInfo.arguments.contains("--polish-sound-preview") { returnMenu = "title"; showSettings() }
        else if ProcessInfo.processInfo.arguments.contains("--polish-controls-preview") { returnMenu = "title"; showSettings() }
        else if ProcessInfo.processInfo.arguments.contains("--polish-reward-preview") {
            progress.adventure.synchronize(completedLevels: 1000)
            var random = LayoutRandom(state: 42)
            if let prize = progress.adventure.draw(using: &random) { showWheelReward(prize) }
        }
        else if ProcessInfo.processInfo.arguments.contains("--polish-victory-preview") { hasStartedPuzzle = true; finish(success: true) }
        else if ProcessInfo.processInfo.arguments.contains("--summer-neighbor-preview") { questArea = mapArea; showNeighbors() }
        else if ProcessInfo.processInfo.arguments.contains("--summer-buddies-preview") { teamKind = .animal; showMapBuddies() }
        else if ProcessInfo.processInfo.arguments.contains("--summer-map-preview") { showLevels() }
        else if ProcessInfo.processInfo.arguments.contains("--players-preview") { showPlayers() }
        else if ProcessInfo.processInfo.arguments.contains("--festival-preview") { showFestival() }
        else if ProcessInfo.processInfo.arguments.contains("--buddy-preview"), let buddy = progress.pendingBuddy { showBuddyWelcome(buddy) }
        else if ProcessInfo.processInfo.arguments.contains("--purple-preview") { updateAim(CGPoint(x: 50, y: 420)) }
        else if ProcessInfo.processInfo.arguments.contains("--pressure-preview") {
            shotsFired = activeLevel.ceilingInterval * 2
            ceilingOffset = activeLevel.ceilingOffset(after: shotsFired, seed: pressureSeed)
            positionCeiling(animated: false); refreshHUD(); updateAim(CGPoint(x: 290, y: 500))
        }
        else if ProcessInfo.processInfo.arguments.contains("--friends-preview") { teamKind = .human; showMapBuddies() }
        else if ProcessInfo.processInfo.arguments.contains("--quest-preview") { showQuests(area: 2) }
        else if ProcessInfo.processInfo.arguments.contains("--quest-detail-preview") { showQuest(FestivalQuest.all[2]) }
        else if ProcessInfo.processInfo.arguments.contains("--quest-reward-preview") {
            for index in 0..<43 { progress.recordVictory(index: index, score: 200, stars: 1) }
            let quest = FestivalQuest.all[2]
            progress.adventure.accept(quest, unlockedLevel: progress.unlockedLevel)
            for index in 40..<43 { progress.adventure.recordWin(level: index, play: QuestPlay(collected: [quest.id]), completedLevels: progress.completedCount) }
            showQuest(quest)
        }
        else if ProcessInfo.processInfo.arguments.contains("--wheel-preview") { progress.adventure.synchronize(completedLevels: 5); showWheel() }
        else if ProcessInfo.processInfo.arguments.contains("--ending-preview") { showEnding() }
        else if ProcessInfo.processInfo.arguments.contains("--settings-preview") { returnMenu = "title"; showSettings() }
        else if ProcessInfo.processInfo.arguments.contains("--map-preview") { showLevels() }
        else if ProcessInfo.processInfo.arguments.contains("--host-preview") {
            if let host = FestivalHost.all.first(where: { $0.area == mapArea }) { showHost(host) }
            else if let neighbor = FestivalNeighbor.all.first(where: { $0.area == mapArea }) { showNeighbor(neighbor) }
        }
        else if ProcessInfo.processInfo.arguments.contains("--cancel-preview") { updateAim(CGPoint(x: 195, y: 220)) }
        else if ProcessInfo.processInfo.arguments.contains("--gameplay-preview") || ProcessInfo.processInfo.arguments.contains("--beach-preview") || ProcessInfo.processInfo.arguments.contains("--hill-preview") { updateAim(CGPoint(x: 242, y: 600)) }
        else { showProfileHome() }
    }

    func setActive(_ active: Bool) {
        cancelBoosterPress()
        finishSwap()
        if !active { saveCheckpoint(writeSnapshot: false); profiles.persistActive(); updateOperatorAppearance() }
        lastPressureFrame = nil
        suspended = !active
        gameRoot.removeAction(forKey: "control-help")
        isPaused = !active
        aiming = false
        guidedFlight = nil
        aimGesture.cancel()
        aimTouch = nil
        gameRoot.childNode(withName: "cancel-cue")?.isHidden = true
        guide.removeAllChildren()
        audio.suspend(!active)
        if active {
            updateControlLayout()
            restoreAimingHints()
        }
        updateMusic()
    }

    private func updateMusic() {
        if !progress.enabled(.effects) || progress.effectsVolume == 0 { audio.stopEffects() }
        // Settings and pause sheets keep the current musical context.
        if !["settings", "play-results", "tutorial", "game-menu", "retry-prompt", "objectives", "special-help"].contains(menuKind) { musicMenu = menuKind }
        audio.update(name: FestivalAudio.track(menu: musicMenu, area: ["levels", "festival-hub", "collection"].contains(musicMenu) ? mapArea : level / LevelCatalog.levelsPerArea, challenge: challengeMode), enabled: progress.enabled(.music), volume: progress.musicVolume)
    }

    private func label(_ text: String, size: CGFloat, point: CGPoint, parent: SKNode? = nil) {
        let node = SKLabelNode(fontNamed: "AvenirNext-Bold")
        node.text = text
        node.fontSize = size
        node.position = point
        (parent ?? gameRoot).addChild(node)
    }

    // Leave the board, press, objective and controls clear. All scenery is
    // noninteractive and can be stopped independently of the puzzle clock.
    private func prepareScenery(night: Bool) {
        scenery.removeAllChildren()
        if night {
            for x in [CGFloat(24), 366] {
                let lantern = SKNode()
                lantern.position = CGPoint(x: x, y: 844)
                scenery.addChild(lantern)
                func part(_ width: CGFloat, _ height: CGFloat, _ y: CGFloat, _ color: UIColor) {
                    let shape = SKShapeNode(rectOf: CGSize(width: width, height: height), cornerRadius: min(6, height / 2))
                    shape.fillColor = color; shape.strokeColor = .clear
                    shape.position.y = y; lantern.addChild(shape)
                }
                part(1.5, 76, -38, FestivalStyle.ink)
                part(17, 23, -87, UIColor(red: 1, green: 0.58, blue: 0.26, alpha: 1))
                part(9, 21, -87, FestivalStyle.cream)
                for y in [CGFloat(-76), -98] { part(12, 3, y, FestivalStyle.ink) }
                lantern.alpha = 0.75
                let angle: CGFloat = x < 195 ? 0.045 : -0.045
                let period: TimeInterval = x < 195 ? 2.4 : 2.8
                lantern.zRotation = -angle
                let out = SKAction.rotate(toAngle: angle, duration: period)
                let back = SKAction.rotate(toAngle: -angle, duration: period)
                out.timingMode = .easeInEaseOut; back.timingMode = .easeInEaseOut
                lantern.run(.repeatForever(.sequence([out, back])))
            }
        } else {
            for x in [CGFloat(89), 276] {
                let cloud = questIcon("cloud.fill", size: 42, color: .white)
                cloud.position = CGPoint(x: x, y: 798)
                cloud.yScale = 0.58; cloud.alpha = 0.19
                scenery.addChild(cloud)
                let duration: TimeInterval = x < 195 ? 18 : 23
                let drift = SKAction.moveBy(x: 30, y: 0, duration: duration)
                let back = drift.reversed()
                drift.timingMode = .easeInEaseOut; back.timingMode = .easeInEaseOut
                cloud.run(.repeatForever(.sequence([drift, back])))
            }
        }
        for index in 0..<3 {
            let petal = SKShapeNode(ellipseOf: CGSize(width: 4, height: 8))
            petal.fillColor = UIColor(red: 1, green: 0.78, blue: 0.83, alpha: 1)
            petal.strokeColor = .clear; petal.alpha = 0
            let x: CGFloat = index == 1 ? 378 : 12
            let start = CGPoint(x: x, y: 678)
            petal.position = start; scenery.addChild(petal)
            let fall = SKAction.group([
                .moveBy(x: 0, y: -288, duration: 12),
                .rotate(byAngle: .pi * 2, duration: 12),
                .sequence([.fadeAlpha(to: 0.68, duration: 2), .wait(forDuration: 8), .fadeOut(withDuration: 2)])
            ])
            let cycle = SKAction.sequence([fall, .move(to: start, duration: 0), .wait(forDuration: 7)])
            petal.run(.sequence([.wait(forDuration: Double(index) * 4.5), .repeatForever(cycle)]))
        }
    }

    private func decorate() {
        let background = SKSpriteNode(imageNamed: "festival-day")
        background.name = "gameplay-background"
        background.size = size
        background.position = CGPoint(x: size.width / 2, y: size.height / 2)
        background.zPosition = -10
        gameRoot.addChild(background)
        backdrop = background
        scenery.name = "ambient"; scenery.zPosition = -4
        gameRoot.addChild(scenery)
        let counter = panel(width: 104, height: 40, point: CGPoint(x: 195, y: 126), parent: gameRoot)
        counter.name = "shots-counter"; counter.zPosition = 7
        counter.isAccessibilityElement = true
        counter.accessibilityLabel = "Shots left"
        counter.path = CGPath(roundedRect: CGRect(x: -52, y: -20, width: 104, height: 40), cornerWidth: 7, cornerHeight: 7, transform: nil)
        counter.lineWidth = 2
        let counterCaption = SKLabelNode(fontNamed: "AvenirNext-Bold")
        counterCaption.name = "shots-caption"; counterCaption.text = "SHOTS LEFT"; counterCaption.fontSize = 14
        counterCaption.fontColor = .white; counterCaption.verticalAlignmentMode = .center
        counterCaption.position = CGPoint(x: 0, y: -10); counter.addChild(counterCaption)
        decorateRail()
        for (index, x) in [CGFloat(57), CGFloat(319)].enumerated() {
            let friend = progress.selected(index == 0 ? .animal : .human)
            let companion = SKSpriteNode(texture: companionTexture(friend, frame: 0))
            companion.size = companionSize(friend)
            companion.anchorPoint = CGPoint(x: 0.5, y: 0)
            companion.position = CGPoint(x: x, y: 134)
            companion.name = "companion-\(index)"
            gameRoot.addChild(companion)
        }
        let base = SKShapeNode(rectOf: CGSize(width: 354, height: 14), cornerRadius: 5)
        base.name = "character-platform"
        base.position = CGPoint(x: origin.x, y: 50)
        base.zPosition = -1
        base.fillColor = UIColor(red: 0.43, green: 0.23, blue: 0.13, alpha: 1)
        base.strokeColor = UIColor(red: 1, green: 0.77, blue: 0.42, alpha: 1)
        FestivalStyle.finish(base, as: .wood)
        gameRoot.addChild(base)
        let surface = SKShapeNode(rectOf: CGSize(width: 350, height: 88), cornerRadius: 4)
        let deckPath = CGMutablePath()
        deckPath.move(to: CGPoint(x: -195, y: -44)); deckPath.addLine(to: CGPoint(x: 195, y: -44))
        deckPath.addLine(to: CGPoint(x: 171, y: 44)); deckPath.addLine(to: CGPoint(x: -171, y: 44)); deckPath.closeSubpath()
        surface.path = deckPath
        surface.name = "light-wood-platform"
        surface.position = CGPoint(x: origin.x, y: 101)
        surface.zPosition = -0.5
        surface.fillColor = UIColor(red: 0.76, green: 0.48, blue: 0.26, alpha: 1)
        surface.strokeColor = UIColor(red: 1, green: 0.79, blue: 0.43, alpha: 1)
        FestivalStyle.finish(surface, as: .wood)
        gameRoot.addChild(surface)
        // Perspective planks and a rear railing make this a festival footbridge.
        for row in 1..<6 {
            let y = CGFloat(row) * 14 - 44
            let halfWidth = 195 - (y + 44) / 88 * 24
            let seam = CGMutablePath(); seam.move(to: CGPoint(x: -halfWidth, y: y)); seam.addLine(to: CGPoint(x: halfWidth, y: y))
            let plank = SKShapeNode(path: seam); plank.strokeColor = UIColor.brown.withAlphaComponent(0.38); plank.lineWidth = 1
            surface.addChild(plank)
        }
        let railPath = CGMutablePath(); railPath.move(to: CGPoint(x: 4, y: 160))
        railPath.addQuadCurve(to: CGPoint(x: 386, y: 160), control: CGPoint(x: 195, y: 190))
        let rail = SKShapeNode(path: railPath); rail.name = "festival-bridge-railing"; rail.zPosition = -0.75
        rail.strokeColor = UIColor(red: 0.55, green: 0.30, blue: 0.18, alpha: 1); rail.lineWidth = 8; rail.lineCap = .round
        gameRoot.addChild(rail)
        for x in [CGFloat(10), 108, 282, 380] {
            let post = SKShapeNode(rectOf: CGSize(width: 10, height: 65), cornerRadius: 3)
            post.position = CGPoint(x: x, y: 143); post.zPosition = -0.75
            post.fillColor = UIColor(red: 0.57, green: 0.31, blue: 0.18, alpha: 1)
            post.strokeColor = FestivalStyle.brass; FestivalStyle.finish(post, as: .wood)
            gameRoot.addChild(post)
        }
        // Booster controls remain on the lower bridge deck, clear of the characters' feet.
        let dock = SKSpriteNode(color: FestivalStyle.ink, size: CGSize(width: size.width, height: 109))
        dock.name = "control-dock"; dock.position = CGPoint(x: 195, y: 54.5)
        let trim = SKSpriteNode(color: FestivalStyle.brass, size: CGSize(width: size.width, height: 2))
        trim.position.y = 54; dock.addChild(trim)
        gameRoot.addChild(dock)
        let boosterTray = panel(width: 130, height: 58, point: CGPoint(x: 296.5, y: 76), parent: gameRoot)
        boosterTray.name = "booster-tray"; boosterTray.zPosition = -0.5
        boosterTray.fillColor = .clear; boosterTray.strokeColor = .clear
        for x in [CGFloat(57), 319] {
            let shadow = SKShapeNode(ellipseOf: CGSize(width: 70, height: 8))
            shadow.position = CGPoint(x: x, y: 139)
            shadow.zPosition = -0.25
            shadow.fillColor = UIColor.brown.withAlphaComponent(0.45)
            shadow.strokeColor = .clear
            gameRoot.addChild(shadow)
        }
        let barrelPath = CGMutablePath()
        barrelPath.move(to: CGPoint(x: -19, y: -38))
        barrelPath.addLine(to: CGPoint(x: -27, y: 30))
        barrelPath.addQuadCurve(to: CGPoint(x: 27, y: 30), control: CGPoint(x: 0, y: 38))
        barrelPath.addLine(to: CGPoint(x: 19, y: -38))
        barrelPath.closeSubpath()
        let cannon = SKShapeNode(path: barrelPath)
        cannon.position = origin
        cannon.name = "cannon"
        cannon.fillColor = UIColor(red: 0.60, green: 0.33, blue: 0.16, alpha: 1)
        cannon.strokeColor = UIColor(red: 1, green: 0.79, blue: 0.43, alpha: 1)
        cannon.lineWidth = 3
        gameRoot.addChild(cannon)
        let nextStand = panel(width: 40, height: 28, point: CGPoint(x: 113, y: 151), parent: gameRoot)
        nextStand.fillColor = UIColor(red: 0.45, green: 0.27, blue: 0.16, alpha: 0.65)
        decorateMechanism()
    }

    @discardableResult
    private func panel(width: CGFloat, height: CGFloat, point: CGPoint, parent: SKNode) -> SKShapeNode {
        let node = SKShapeNode(rectOf: CGSize(width: width, height: height), cornerRadius: min(20, height / 2))
        node.position = point
        node.fillColor = FestivalStyle.ink.withAlphaComponent(0.94)
        node.strokeColor = UIColor(red: 1, green: 0.90, blue: 0.73, alpha: 0.8)
        FestivalStyle.finish(node, as: .panel)
        node.userData = ["glassRole": "panel"] as NSMutableDictionary
        parent.addChild(node)
        return node
    }

    private func bubble(_ color: Int, special: SpecialBubble? = nil) -> SKNode {
        let node = bubbleArt(index: color)
        if let special {
            let emblem = specialBubble(special)
            emblem.name = "special-emblem"; emblem.setScale(0.33)
            emblem.position = CGPoint(x: 11, y: -8); emblem.zPosition = 4
            node.addChild(emblem)
        }
        return node
    }

    private func point(_ cell: Cell) -> CGPoint {
        CGPoint(x: left + CGFloat(cell.column) * radius * 2 + CGFloat(cell.row % 2) * radius,
                y: ceiling - CGFloat(ceilingOffset) - CGFloat(cell.row) * radius * sqrt(3))
    }

    override func didFinishUpdate() {
        refreshGlassPresentation()
        guard levelMenu == nil, let title = gameRoot.childNode(withName: "quest-objective/goal-title") else { return }
        title.isHidden = guide.childNode(withName: "aim-outcome") != nil ||
            gameRoot.childNode(withName: "target-feedback") != nil ||
            gameRoot.childNode(withName: "character-reaction") != nil ||
            gameRoot.childNode(withName: "drop-feedback") != nil
    }

    func refreshGlassPresentation() {
        guard let host = glassHost else { return }
        guard let menu = levelMenu, FestivalGlassPolicy.enabled(menu: menuKind, preference: progress.enabled(.glass),
            reduceTransparency: UIAccessibility.isReduceTransparencyEnabled,
            highContrast: progress.enabled(.contrast) || UIAccessibility.isDarkerSystemColorsEnabled) else {
            host.reset(); gameRoot.isHidden = false
            return
        }
        gameRoot.isHidden = true
        host.synchronize(menu: menu, scene: self)
    }

    override func willMove(from view: SKView) {
        glassHost?.reset(); gameRoot.isHidden = false
        super.willMove(from: view)
    }

    override func update(_ currentTime: TimeInterval) {
        let delta = lastPressureFrame.map { currentTime - $0 } ?? 0
        lastPressureFrame = currentTime
        if let target = handwheelTarget, !suspended, levelMenu == nil, !gameRoot.isPaused,
           let wheel = gameRoot.childNode(withName: "handwheel") {
            wheel.zRotation = FestivalStyle.quiet ? target :
                FestivalMotion.handwheel(from: wheel.zRotation, toward: target, delta: delta)
            if abs(wheel.zRotation - target) < 0.001 {
                wheel.zRotation = target
                handwheelTarget = nil
            }
        }
        let canCount = !suspended && hasStartedPuzzle && attemptCounted && !finished && levelMenu == nil &&
            ceilingOffset < BubbleGeometry.maximumCeilingOffset &&
            gameRoot.childNode(withName: "puzzle-coach") == nil && gameRoot.childNode(withName: "control-tip") == nil &&
            gameRoot.childNode(withName: "level-arrival") == nil &&
            !ProcessInfo.processInfo.arguments.contains(where: { $0.hasSuffix("-preview") })
        if canCount && timedPressure.advance(by: delta, level: activeLevel, canDescend: !aiming && boosterPress == nil && projectile == nil && !loadingBubble && !ceilingMoving, balanceVersion: pressureBalanceVersion) {
            ceilingOffset = min(BubbleGeometry.maximumCeilingOffset, ceilingOffset + activeLevel.timedCeilingStep)
            positionCeiling(animated: true)
            updateDangerLine()
            if crossedDangerLine { finish(success: false) }
            else { saveCheckpoint() }
        }

        guard !suspended, currentTime - lastLivesRefresh >= 1 else { return }
        lastLivesRefresh = currentTime
        if menuKind == "lives" { refreshLivesScreen() }
        refreshDailyMenuIfNeeded()
        if finished, let label = gameRoot.childNode(withName: "//result-tries") as? SKLabelNode {
            let state = progress.lives(for: level, challenge: challengeMode)
            label.text = "\(state.available)/5 tries" + (state.available < 5 ? " • +1 in " + state.countdown(at: Date()) : "")
            if !won, let button = gameRoot.childNode(withName: "//result-next"),
               let title = button.children.compactMap({ $0 as? SKLabelNode }).first {
                button.userData?["returnsToLevels"] = state.available == 0
                title.text = state.available > 0 ? "Try again" : "Back to levels"
                button.accessibilityLabel = title.text
            }
        }
    }

    private func startLevel(restoring: Bool = false) {
        cancelBoosterPress()
        finishSwap()
        clearShotEffects()
        dismissCelebrationEffects()
        awaitingReadyTap = false
        // Absorb a rapid second tap on Play while the new playfield appears.
        puzzleInputReadyAt = ProcessInfo.processInfo.systemUptime + FestivalStyle.revealDuration
        let saved = restoring ? attemptCheckpoint : nil
        if let saved { level = saved.level; challengeMode = saved.challenge ?? false }
        gameRoot.childNode(withName: "quest-objective")?.removeFromParent()
        playingChallenge = challengeMode
        playingDailyKey = dailyPuzzle?.day
        if let saved {
            layoutSeed = saved.layoutSeed
            generatedLevel = saved.layoutSeed.map { LevelCatalog.level(level).randomized(seed: $0) } ?? LevelCatalog.level(level)
        } else if let dailyPuzzle {
            generatedLevel = dailyPuzzle.definition; layoutSeed = dailyPuzzle.seed
        } else {
            let fresh = progress.freshLayout(for: level)
            generatedLevel = fresh.level; layoutSeed = fresh.seed
        }
        pressureSeed = saved.map { $0.pressureSeed ?? 0 } ?? dailyPuzzle?.seed ?? UInt64.random(in: 1...UInt64.max)
        pressureBalanceVersion = saved.map { $0.balanceVersion ?? 3 } ?? GameLevel.balanceVersion
        shotsFired = saved?.shotsFired ?? 0
        ceilingOffset = saved?.ceilingOffset ?? 0
        timedPressure = TimedCeilingPressure(elapsed: saved?.timedCeilingElapsed ?? 0, drops: saved?.timedCeilingDrops ?? 0)
        lastPressureFrame = nil
        ceilingMoving = false
        gameRoot.removeAction(forKey: "ceiling-move")
        positionCeiling(animated: false)
        pendingGift = nil
        pendingFlight = nil
        for name in ["practice-caption", "control-tip", "character-reaction", "puzzle-coach"] { gameRoot.childNode(withName: name)?.removeFromParent() }
        gameRoot.childNode(withName: "result")?.removeFromParent()
        projectile?.removeFromParent()
        projectile = nil
        guide.removeAllChildren()
        playfield.removeAllChildren()
        nodes.removeAll()
        board = activeLevel.board
        puzzleGoal = activeLevel.goal
        shotBankCount = 0; bankMatches = 0; boosterShots = 0; warnedLowBoard = false
        earnedMedals = []; earnedCourtyardSouvenir = false; questProgressLine = nil; resultCompanion = nil
        earnedDailyReward = false
        attemptShotBudget = activeLevel.shotLimit(challenge: challengeMode, restoring: saved)
        shots = attemptShotBudget
        rainbowLeft = 1 + progress.adventure.rainbowGifts
        bombLeft = 1 + progress.adventure.bombGifts
        freeRainbow = !challengeMode; freeBomb = !challengeMode
        if challengeMode { rainbowLeft = 0; bombLeft = 0 }
        armed = nil
        loadingBubble = false
        guidedFlight = nil
        aimGesture.cancel()
        aimTouch = nil
        gameRoot.childNode(withName: "cancel-cue")?.isHidden = true
        colorBag.removeAll()
        gameRoot.isPaused = false
        gameRoot.childNode(withName: "game-menu")?.isHidden = false
        for name in ["rainbow", "bomb", "booster-tray"] {
            gameRoot.childNode(withName: name)?.isHidden = challengeMode
        }
        for index in 0..<2 {
            let friend = progress.selected(index == 0 ? .animal : .human)
            let sprite = gameRoot.childNode(withName: "companion-\(index)") as? SKSpriteNode
            sprite?.removeAllActions()
            sprite?.texture = companionTexture(friend, frame: 0)
            sprite?.size = companionSize(friend)
            sprite?.position.y = 134
            sprite?.zRotation = 0
            sprite?.zPosition = 0
            sprite?.xScale = index == 1 ? -1 : 1
            sprite?.yScale = 1
        }
        score = 0
        questPlay = QuestPlay()
        attemptCounted = false
        handwheelTarget = nil
        gameRoot.childNode(withName: "handwheel")?.zRotation = 0
        gameRoot.childNode(withName: "cannon")?.removeAction(forKey: "cannon-recoil")
        gameRoot.childNode(withName: "cannon")?.position = origin
        gameRoot.childNode(withName: "cannon")?.zRotation = 0
        for name in ["level-arrival", "target-feedback", "victory-confetti"] { gameRoot.childNode(withName: name)?.removeFromParent() }
        completedQuests = []
        finished = false
        aiming = false
        updateMachineStyle()
        let area = LevelCatalog.areas[level / LevelCatalog.levelsPerArea]
        let backgroundTexture = SKTexture(imageNamed: activeLevel.gameplayBackground)
        backdrop?.texture = backgroundTexture
        backdrop?.size = size
        if activeLevel.hasCalmGameplayArtwork {
            // Fill the phone while preserving the new painting's proportions.
            let dimensions = backgroundTexture.size()
            if dimensions.width > 0 && dimensions.height > 0 {
                let scale = max(size.width / dimensions.width, size.height / dimensions.height)
                backdrop?.size = CGSize(width: dimensions.width * scale, height: dimensions.height * scale)
            }
        }
        backdrop?.color = UIColor(red: 0.25, green: 0.27, blue: 0.55, alpha: 1)
        backdrop?.colorBlendFactor = area.nightTint ? 0.18 : 0
        prepareScenery(night: area.nightTint)
        // Echo the actual neighborhood on the far shore, below the board and behind the cast.
        gameRoot.childNode(withName: "shore-landmark")?.removeFromParent()
        if activeLevel.hasCalmGameplayArtwork,
           let site = progress.festivalProject(area: level / LevelCatalog.levelsPerArea),
           site.stage > 0,
           let landmark = FestivalProjectArtwork.node(style: site.project.displayStyle, stage: site.stage,
                                                      fitting: CGSize(width: 82, height: 68)) {
            landmark.name = "shore-landmark"
            landmark.position = CGPoint(x: site.project.area.isMultiple(of: 2) ? 65 : 325, y: 236)
            landmark.zPosition = -2.5
            landmark.color = area.nightTint ? FestivalStyle.ink : UIColor(red: 0.65, green: 0.81, blue: 0.91, alpha: 1)
            landmark.colorBlendFactor = 0.36
            gameRoot.addChild(landmark)
        }
        updateMusic()
        if let saved, let restoredBoard = saved.board {
            board = restoredBoard; shots = saved.shots; score = saved.score
            currentColor = saved.currentColor; nextColor = saved.nextColor; colorBag = saved.bag
            freeRainbow = saved.freeRainbow ?? (saved.rainbow > 0)
            freeBomb = saved.freeBomb ?? (saved.bomb > 0)
            rainbowLeft = challengeMode ? 0 : (freeRainbow ? 1 : 0) + progress.adventure.rainbowGifts
            bombLeft = challengeMode ? 0 : (freeBomb ? 1 : 0) + progress.adventure.bombGifts
            questPlay = saved.play
            attemptCounted = saved.hasStartedTry
            // A pre-objective checkpoint keeps its original clear-board win condition.
            puzzleGoal = saved.goal ?? PuzzleGoal()
            bankMatches = saved.bankMatches ?? 0; boosterShots = saved.boosterShots ?? 0
        }
        for (cell, color) in board.bubbles {
            let node = bubble(color, special: board.specials[cell])
            node.position = point(cell)
            playfield.addChild(node)
            nodes[cell] = node
        }
        if saved == nil { currentColor = availableColor(); nextColor = availableColor() }
        reload()
        addQuestMarker()
        decoratePuzzleBubbles()
        refreshHUD()
        applyCompanionPins()
        updateControlLayout()
        saveCheckpoint()
        showPracticeHint()

    }

    private func makeMenu(background: String) -> SKNode {
        cancelBoosterPress()
        finishSwap()
        let changingScreen = levelMenu == nil || lastPresentation != menuKind
        lastPresentation = menuKind
        glassHost?.reset(); gameRoot.isHidden = false
        saveCheckpoint(writeSnapshot: false)
        profiles.persistActive()
        childNode(withName: "outgoing-menu")?.removeFromParent()
        // Avoid rendering the entire rotating wheel to a texture during a motion change.
        // Let the incoming panel fade in on its own when leaving the wheel.
        if changingScreen, let outgoing = levelMenu, glassHost == nil, !FestivalStyle.quiet,
           outgoing.childNode(withName: "prize-wheel") == nil,
           let texture = view?.texture(from: outgoing, crop: CGRect(origin: .zero, size: size)) {
            // A flat image carries the fade; outgoing controls leave the tree immediately.
            let snapshot = SKSpriteNode(texture: texture, size: size)
            snapshot.name = "outgoing-menu"; snapshot.zPosition = 39
            snapshot.position = CGPoint(x: size.width / 2, y: size.height / 2)
            addChild(snapshot)
            snapshot.run(.sequence([.wait(forDuration: FestivalStyle.revealDuration), .removeFromParent()]))
        }
        levelMenu?.removeFromParent()
        gameRoot.childNode(withName: "puzzle-coach")?.isHidden = true
        gameRoot.childNode(withName: "level-arrival")?.removeFromParent()
        clearShotFeedback()
        gameRoot.childNode(withName: "victory-confetti")?.removeFromParent()
        aiming = false
        guidedFlight = nil
        aimGesture.cancel()
        aimTouch = nil
        gameRoot.childNode(withName: "cancel-cue")?.isHidden = true
        guide.removeAllChildren()
        gameRoot.isPaused = true
        gameRoot.accessibilityElementsHidden = true
        gameRoot.removeAction(forKey: "control-help")
        view?.preferredFramesPerSecond = 30
        let overlay = SKNode()
        overlay.zPosition = 40
        addChild(overlay)
        levelMenu = overlay
        if changingScreen {
            // Ignore the second tap of a double tap, but allow repeated volume adjustments.
            menuReadyAt = ProcessInfo.processInfo.systemUptime + FestivalStyle.revealDuration
            if glassHost == nil { FestivalStyle.reveal(overlay) }
        }
        updateMusic()
        let art = SKSpriteNode(imageNamed: background)
        if let image = UIImage(named: background) { art.userData = ["glassImage": image] as NSMutableDictionary }
        art.size = size
        art.position = CGPoint(x: size.width / 2, y: size.height / 2)
        overlay.addChild(art)
        return overlay
    }

    private func finishControl(_ node: SKShapeNode, color: UIColor, selected: Bool = false) {
        FestivalStyle.finishControl(node, color: color, selected: selected, highContrast: progress.enabled(.contrast))
    }

    private func menuButton(_ title: String, name: String, point: CGPoint, parent: SKNode, width: CGFloat = 270, height: CGFloat = 60) {
        let button = SKShapeNode(rectOf: CGSize(width: width, height: height), cornerRadius: FestivalStyle.controlRadius(height: height))
        button.position = point
        button.name = name
        let secondary = (name == "result-next" && parent.childNode(withName: "result-play") != nil) || name == "home" || name == "replay-open" || name.hasPrefix("host-quest-") || name.hasPrefix("setting-") || name.contains("back") || name.hasSuffix("-close") ||
            ["courtyard-quest", "courtyard-levels", "courtyard-return", "market-return", "buddy-later", "game-map", "game-restart", "settings", "quick-sound", "play-results", "tutorial", "about", "friends", "album-open", "open-wheel", "garden-open", "daily-open"].contains(name)
        finishControl(button, color: secondary ? FestivalStyle.jade : FestivalStyle.vermilion)
        button.userData = ["glassRole": secondary ? "secondary" : "primary"] as NSMutableDictionary
        button.userData?["isControl"] = true
        if !title.isEmpty {
            button.isAccessibilityElement = true
            switch name {
            case "area-prev": button.accessibilityLabel = "Previous levels"
            case "area-next": button.accessibilityLabel = "Next levels"
            case "players-prev": button.accessibilityLabel = "Previous profiles"
            case "players-next": button.accessibilityLabel = "Next profiles"
            case "album-prev": button.accessibilityLabel = "Previous page"
            case "album-next": button.accessibilityLabel = "Next page"
            default: button.accessibilityLabel = title
            }
            button.accessibilityTraits = .button
        }
        parent.addChild(button)
        label(title, size: min(24, height * 0.44), point: .zero, parent: button)
        if let text = button.children.first as? SKLabelNode {
            text.fontName = FestivalStyle.controlFont
            text.verticalAlignmentMode = .center
            if title.contains("\n") {
                text.numberOfLines = 2; text.fontSize = 15
                text.preferredMaxLayoutWidth = width - 20
                for line in title.components(separatedBy: "\n") {
                    text.text = line
                    fitLabel(text, width: width - 20)
                }
                text.text = title
            } else {
                fitLabel(text, width: width - 28)
            }
        }
        let symbols = ["Back to levels": "square.grid.2x2.fill", "Back to the wheel": "gift.fill", "Spin": "sparkles", "Neighbors": "person.2.fill", "Prize Wheel": "gift.fill", "Pins": "star.circle.fill"]
        // A refill can turn "Back to levels" into "Try again" while this card is open.
        // Keep its mutable action centered and reserve the play icon for actual play.
        let symbol: String?
        if name == "result-next" || name == "result-play" {
            symbol = title == "Next level" ? "play.fill" : nil
        } else {
            symbol = ["start-continue", "game-resume", "briefing-play"].contains(name) ? "play.fill" : symbols[title]
        }
        if let symbol {
            let icon = questIcon(symbol, size: 20, color: .white, bold: true)
            icon.position.x = -width / 2 + 23; button.addChild(icon)
            if let text = button.children.first as? SKLabelNode {
                text.position.x = 12
                fitLabel(text, width: width - 64)
            }
        }
        let navigationRows = ["tutorial": "questionmark.circle", "play-results": "chart.bar.fill", "game-restart": "arrow.counterclockwise"]
        let rowSymbol = navigationRows[name]
        if name.hasPrefix("setting-") || rowSymbol != nil {
            // Quiet rows share the containing card; only the state badge is boxed.
            button.fillColor = .clear; button.strokeColor = .clear; button.fillTexture = nil
            button.userData?.removeObject(forKey: "glassRole")
            guard let words = button.children.first as? SKLabelNode else { return }
            words.fontSize = 18; words.horizontalAlignmentMode = .left
            if name.hasPrefix("setting-"), let separator = title.range(of: ": ", options: .backwards) {
                words.text = String(title[..<separator.lowerBound])
                words.position.x = -width / 2 + 10; fitLabel(words, width: width - 88)
                let state = String(title[separator.upperBound...])
                let on = state == "On"
                let track = SKShapeNode(rectOf: CGSize(width: 62, height: 28), cornerRadius: 14)
                track.position.x = width / 2 - 32
                finishControl(track, color: on ? FestivalStyle.jade : FestivalStyle.slate)
                button.addChild(track)
                let thumb = SKShapeNode(circleOfRadius: 9)
                thumb.position.x = on ? 17 : -17
                thumb.fillColor = .white; thumb.strokeColor = .clear
                track.addChild(thumb)
                label(state, size: 12, point: CGPoint(x: on ? -10 : 10, y: 0), parent: track)
                (track.children.last as? SKLabelNode)?.verticalAlignmentMode = .center
            } else if let symbol = rowSymbol {
                let icon = questIcon(symbol, size: 21, color: FestivalStyle.cream, bold: true)
                icon.position.x = -width / 2 + 15; button.addChild(icon)
                words.position.x = -width / 2 + 36; fitLabel(words, width: width - 58)
                let arrow = questIcon("chevron.right", size: 12, color: FestivalStyle.cream, bold: true)
                arrow.position.x = width / 2 - 10; button.addChild(arrow)
            }
            let line = SKShapeNode(rectOf: CGSize(width: width - 20, height: 0.5))
            line.position.y = -height / 2; line.fillColor = .white.withAlphaComponent(0.22)
            line.strokeColor = .clear; button.addChild(line)
        }
    }

    internal func isMenuControl(_ names: [String]) -> Bool {
        guard let overlay = levelMenu else { return false }
        return names.contains { name in
            overlay.childNode(withName: "//" + name)?.userData?["isControl"] as? Bool == true
        }
    }

    private func menuControlFeedback(_ names: [String]) {
        let now = ProcessInfo.processInfo.systemUptime
        guard progress.enabled(.vibration), now - lastMenuFeedback >= 0.12, isMenuControl(names) else { return }
        lastMenuFeedback = now; menuSelection.selectionChanged()
    }

    private func fitLabel(_ label: SKLabelNode, width: CGFloat) {
        let font = UIFont(name: label.fontName ?? "", size: label.fontSize) ?? .boldSystemFont(ofSize: label.fontSize)
        let measured = ((label.text ?? "") as NSString).size(withAttributes: [.font: font]).width
        if measured > width { label.fontSize *= width / measured }
    }

    private func decorateMenuIcon(_ symbol: String, name: String, parent: SKNode, x: CGFloat) {
        guard let button = parent.childNode(withName: name) else { return }
        let icon = questIcon(symbol, size: 22, color: .white, bold: true)
        icon.position.x = x; button.addChild(icon)
        (button.children.first as? SKLabelNode)?.position.x = 12
    }

    // Main navigation belongs to the four destinations only. Detail screens
    // keep a single way back, and gameplay owns its entire touch surface.
    @discardableResult
    private func menuText(_ text: String, at point: CGPoint, size: CGFloat, width: CGFloat,
                          color: UIColor = FestivalStyle.ink, in parent: SKNode) -> SKLabelNode {
        let words = SKLabelNode(fontNamed: FestivalStyle.controlFont)
        words.text = text; words.fontSize = size; words.fontColor = color
        words.position = point; words.verticalAlignmentMode = .center
        fitLabel(words, width: width)
        parent.addChild(words)
        return words
    }

    private func menuSurface(_ name: String, _ title: String, at point: CGPoint,
                             width: CGFloat, height: CGFloat, in parent: SKNode) -> SKShapeNode {
        let item = SKShapeNode(rectOf: CGSize(width: width, height: height), cornerRadius: min(26, height / 2))
        item.name = name; item.position = point
        item.strokeColor = .clear; item.fillColor = .clear
        item.userData = ["isControl": true] as NSMutableDictionary
        item.isAccessibilityElement = true; item.accessibilityLabel = title
        item.accessibilityTraits = .button
        parent.addChild(item)
        return item
    }

    private func paperFinish(_ card: SKShapeNode) {
        card.fillTexture = nil; card.strokeColor = .white; card.lineWidth = 2.5
        card.fillColor = FestivalStyle.paper
        card.userData?["glassRole"] = "light"
    }

    // Each five-level stretch ends in a paper lantern. Draw only earned progress,
    // even if the reveal is interrupted by a tap or a motion preference change.
    private func addFestivalLights(_ status: FestivalProjectStatus, y: CGFloat,
                                   to parent: SKNode, celebrate: Bool = false) {
        let strip = SKNode()
        strip.name = "festival-lights"
        strip.position.y = y
        // Home and Festival already speak the caption on their header.
        strip.isAccessibilityElement = parent.name == "result"
        strip.accessibilityLabel = "\(status.cleared) of \(status.project.levels.count) levels cleared. \(status.milestonePreview)"
        parent.addChild(strip)
        let stops = FestivalProject.thresholds
        let stride = CGFloat(276) / CGFloat(stops.count)
        var start = 0
        for (index, target) in stops.enumerated() {
            let lit = status.cleared >= target
            let group = SKNode()
            group.name = lit ? "festival-light-on" : "festival-light-off"
            group.position.x = -138 + stride * CGFloat(index)
            strip.addChild(group)
            let length = stride - 22
            let track = SKShapeNode(rectOf: CGSize(width: length, height: 5), cornerRadius: 2.5)
            track.position.x = length / 2
            track.fillColor = FestivalStyle.slate.withAlphaComponent(0.20)
            track.strokeColor = .clear
            group.addChild(track)
            let fraction = CGFloat(max(0, min(status.cleared, target) - start)) / CGFloat(target - start)
            if fraction > 0 {
                let width = length * fraction
                let fill = SKShapeNode(rectOf: CGSize(width: width, height: 5), cornerRadius: 2.5)
                fill.position.x = width / 2
                fill.fillColor = FestivalStyle.jade; fill.strokeColor = .clear
                group.addChild(fill)
            }
            let lamp = progressLantern(lit: lit)
            lamp.position.x = length + 11
            group.addChild(lamp)
            if celebrate && status.cleared == target && !FestivalStyle.quiet {
                let lift = SKAction.scale(to: 1.3, duration: 0.15)
                let land = SKAction.scale(to: 1, duration: 0.2)
                lift.timingMode = .easeOut; land.timingMode = .easeInEaseOut
                lamp.run(.sequence([.wait(forDuration: 0.52), lift, land]), withKey: "light-lantern")
            }
            start = target
        }
    }

    private func progressLantern(lit: Bool, onDark: Bool = false) -> SKShapeNode {
        let lamp = SKShapeNode(rectOf: CGSize(width: 13, height: 14), cornerRadius: 5)
        let outline: UIColor = onDark ? (lit ? FestivalStyle.selection : .white) : FestivalStyle.slate
        lamp.fillColor = lit ? FestivalStyle.vermilion : (onDark ? .clear : FestivalStyle.paper)
        lamp.strokeColor = lit && !onDark ? FestivalStyle.vermilion : outline
        lamp.lineWidth = 1.4
        for edge in [CGFloat(-7), 7] {
            let cap = SKShapeNode(rectOf: CGSize(width: 8, height: 2.5), cornerRadius: 1)
            cap.position.y = edge; cap.fillColor = onDark ? outline : FestivalStyle.ink
            cap.strokeColor = .clear
            lamp.addChild(cap)
        }
        if lit || onDark {
            let spark = feedbackStar(radius: 4.6, earned: true)
            spark.fillColor = lit ? FestivalStyle.cream : outline; spark.strokeColor = .clear
            lamp.addChild(spark)
        }
        return lamp
    }

    private func newTeamDot(at point: CGPoint, in parent: SKNode) {
        let dot = SKShapeNode(circleOfRadius: 5)
        dot.name = "team-unseen"
        dot.fillColor = FestivalStyle.selection; dot.strokeColor = FestivalStyle.ink
        dot.lineWidth = 1.5; dot.position = point; dot.zPosition = 1
        parent.addChild(dot)
    }

    private func addTabs(to overlay: SKNode) {
        let bar = SKSpriteNode(color: UIColor(red: 0.09, green: 0.19, blue: 0.30, alpha: 1),
                               size: CGSize(width: size.width, height: 104))
        bar.position = CGPoint(x: size.width / 2, y: 52); overlay.addChild(bar)
        let trim = SKSpriteNode(color: FestivalStyle.selection, size: CGSize(width: size.width, height: 3))
        trim.position.y = 52; bar.addChild(trim)
        let tabs: [(String, String, String, String?)] = [("title", "nav-play", "Home", "house.fill"),
                    ("levels", "all-levels", "Levels", "square.grid.2x2.fill"),
                    ("festival-hub", "nav-festival", "Festival", nil),
                    ("collection", "nav-collection", "Collection", "book.closed.fill")]
        let width = size.width / CGFloat(tabs.count)
        for (index, tab) in tabs.enumerated() {
            let active = menuKind == tab.0
            let tint = active ? FestivalStyle.selection : UIColor.white
            let item = menuSurface(tab.1, tab.2, at: CGPoint(x: width * (CGFloat(index) + 0.5), y: 66),
                                   width: width - 3, height: 76, in: overlay)
            if active {
                item.accessibilityTraits = [.button, .selected]
                let indicator = SKShapeNode(rectOf: CGSize(width: width - 10, height: 61), cornerRadius: 17)
                indicator.fillColor = tint.withAlphaComponent(0.13)
                indicator.strokeColor = tint.withAlphaComponent(0.5)
                indicator.lineWidth = 1
                item.addChild(indicator)
            }
            let icon: SKNode
            if let symbol = tab.3 {
                icon = questIcon(symbol, size: 23, color: tint, bold: true)
            } else {
                icon = progressLantern(lit: active, onDark: true)
                icon.setScale(1.37)
            }
            icon.position.y = 10; item.addChild(icon)
            if tab.1 == "nav-collection", !active, progress.pendingBuddy != nil {
                item.accessibilityValue = "New teammates available"
                newTeamDot(at: CGPoint(x: 17, y: 19), in: item)
            }
            menuText(tab.2, at: CGPoint(x: 0, y: -17), size: 15, width: width - 9, color: tint, in: item)
        }
    }

    private func resumeSummary(_ saved: GameCheckpoint) -> String {
        let goal = saved.goal ?? PuzzleGoal()
        let count = goal.kind == .clear ? saved.bubbles.count : goal.remaining.count
        let mission = Self.missionContext(level: saved.level, goal: goal, campaign: saved.challenge != true,
                                          version: saved.balanceVersion ?? 3).theme
        let noun = mission?.targetNoun(count: count) ?? goal.kind.targetNoun(count: count)
        let shots = saved.shots == 1 ? "1 shot" : "\(saved.shots) shots"
        return "\(shots) · \(count) \(noun) left"
    }

    private func showTitle() {
        leaveDailyPuzzle()
        menuKind = "title"
        let overlay = makeMenu(background: "festival-day")
        let saved = progress.checkpoint
        let current = saved?.level ?? progress.unlockedLevel
        mapArea = current / LevelCatalog.levelsPerArea
        let portrait = SKSpriteNode(imageNamed: "festival-title-group-logo")
        portrait.name = "title-illustration"; portrait.size = CGSize(width: 390, height: 260)
        portrait.position = CGPoint(x: 195, y: 570); overlay.addChild(portrait)

        let name = profiles.active.name
        let profile = menuSurface("profile-picker", "Profiles, currently \(name)", at: CGPoint(x: 109, y: 748),
                                  width: 170, height: 46, in: overlay)
        paperFinish(profile)
        let avatar = SKSpriteNode(texture: companionTexture(progress.selected(.animal), frame: 0))
        avatar.setScale(38 / max(1, avatar.size.width, avatar.size.height)); avatar.position.x = -61
        profile.addChild(avatar)
        var shortName = name
        let font = UIFont(name: FestivalStyle.controlFont, size: 15) ?? UIFont.boldSystemFont(ofSize: 15)
        while shortName.count > 1 && (shortName as NSString).size(withAttributes: [.font: font]).width > 90 {
            shortName.removeLast()
        }
        let welcome = menuText(shortName == name ? name : shortName + "…", at: CGPoint(x: 11, y: 0),
                               size: 17, width: 98, in: profile)
        welcome.name = "welcome-player"
        let chevron = questIcon("chevron.down", size: 11, color: FestivalStyle.ink, bold: true)
        chevron.position.x = 71; profile.addChild(chevron)
        let gear = menuSurface("settings", "Settings", at: CGPoint(x: 343, y: 748), width: 46, height: 46, in: overlay)
        paperFinish(gear)
        gear.addChild(questIcon("gearshape.fill", size: 26, color: FestivalStyle.ink, bold: true))

        let card = SKShapeNode(rectOf: CGSize(width: 342, height: 184), cornerRadius: 28)
        card.position = CGPoint(x: 195, y: 302)
        card.userData = NSMutableDictionary(); paperFinish(card); overlay.addChild(card)
        let place = LevelCatalog.areas[mapArea].name
        menuText(place, at: CGPoint(x: 0, y: 64), size: 24, width: 306, in: card)
        if let project = progress.festivalProject(area: mapArea) {
            let challenge = saved?.challenge == true
            let caption: String
            if let saved, saved.hasStartedTry {
                caption = resumeSummary(saved)
            } else if challenge {
                caption = "Earn five stars to win the ribbon"
            } else if mapArea == 0 && project.cleared == 0 {
                caption = "Help Hana prepare for the Grand Festival"
            } else {
                caption = project.complete ? project.project.finale : project.milestonePreview
            }
            let count = menuText(caption, at: CGPoint(x: 0, y: 34), size: 15, width: 298, color: FestivalStyle.jade, in: card)
            count.name = "play-milestone"
            count.isAccessibilityElement = true
            if challenge {
                let rules = "Ribbon challenge · No boosters"
                menuText(rules, at: CGPoint(x: 0, y: 10), size: 14, width: 298, color: FestivalStyle.slate, in: card)
                count.accessibilityLabel = "\(place). \(rules). \(caption)"
            } else {
                count.accessibilityLabel = "\(place), \(project.cleared) of \(project.project.levels.count) levels cleared. " + caption
                addFestivalLights(project, y: 10, to: card)
            }
        }
        let action: String
        if let saved {
            action = saved.challenge == true ? "Resume challenge" : "Resume level \(current + 1)"
        } else {
            action = (progress.stars(current) > 0 ? "Replay level " : "Play level ") + String(current + 1)
        }
        menuButton(action, name: "start-continue", point: CGPoint(x: 195, y: 258), parent: overlay, width: 300, height: 65)
        addTabs(to: overlay)
    }

    private func showPlayers(message: String? = nil) {
        menuKind = "players"
        let overlay = makeMenu(background: "festival-courtyard")
        panel(width: 342, height: 625, point: CGPoint(x: 195, y: 435), parent: overlay)
        label("Profiles", size: 27, point: CGPoint(x: 195, y: 708), parent: overlay)
        label(message ?? "Each profile has its own progress", size: 16, point: CGPoint(x: 195, y: 674), parent: overlay)
        if let subtitle = overlay.children.last as? SKLabelNode { fitLabel(subtitle, width: 312) }
        playersPage = min(max(0, playersPage), (profiles.players.count - 1) / 4)
        for (row, player) in profiles.players.dropFirst(playersPage * 4).prefix(4).enumerated() {
            let y = CGFloat(613 - row * 79)
            menuButton(player.name + (player.id == profiles.active.id ? " ✓" : ""), name: "player-\(player.id)", point: CGPoint(x: 195, y: y), parent: overlay, width: 300, height: 53)
            let playerProgress = GameProgress(defaults: profiles.defaults(for: player))
            let saved = playerProgress.checkpoint
            let levelNumber = (saved?.level ?? playerProgress.unlockedLevel) + 1
            let location = saved?.challenge == true ? "Challenge • Level \(levelNumber)" : "Level \(levelNumber)"
            if let slot = overlay.childNode(withName: "player-\(player.id)") as? SKShapeNode {
                let selected = player.id == profiles.active.id
                slot.accessibilityLabel = player.name
                slot.accessibilityValue = location
                slot.accessibilityTraits = selected ? [.button, .selected] : .button
                finishControl(slot, color: selected ? FestivalStyle.jade : FestivalStyle.slate, selected: selected)
            }
            label("\(location) • Saved on this device", size: 12, point: CGPoint(x: 195, y: y - 41), parent: overlay)
        }
        if profiles.players.count > 4 {
            if playersPage > 0 {
                menuButton("‹", name: "players-prev", point: CGPoint(x: 69, y: 291), parent: overlay, width: 60, height: 44)
            }
            label("\(playersPage + 1)/\((profiles.players.count + 3) / 4)", size: 16, point: CGPoint(x: 195, y: 285), parent: overlay)
            if (playersPage + 1) * 4 < profiles.players.count {
                menuButton("›", name: "players-next", point: CGPoint(x: 321, y: 291), parent: overlay, width: 60, height: 44)
            }
        }
        menuButton("Add profile", name: "player-create", point: CGPoint(x: 195, y: 231), parent: overlay, height: 48)
        menuButton("Manage active profile", name: "manage-profile", point: CGPoint(x: 195, y: 172), parent: overlay, height: 44)
        menuButton("Home", name: "home", point: CGPoint(x: 195, y: 65), parent: overlay, height: 44)
    }

    private func showProfileManagement(confirmDelete: Bool = false) {
        menuKind = confirmDelete ? "delete-confirm" : "profile-management"
        let overlay = makeMenu(background: "festival-courtyard")
        panel(width: 342, height: 450, point: CGPoint(x: 195, y: 430), parent: overlay)
        label(confirmDelete ? "Delete this profile?" : "Manage profile", size: 26, point: CGPoint(x: 195, y: 600), parent: overlay)
        label(profiles.active.name, size: 20, point: CGPoint(x: 195, y: 561), parent: overlay)
        if let name = overlay.children.last as? SKLabelNode { fitLabel(name, width: 290) }
        if !confirmDelete {
            menuButton("Rename profile", name: "player-rename", point: CGPoint(x: 195, y: 482), parent: overlay, height: 48)
            menuButton("Delete profile", name: "delete-profile", point: CGPoint(x: 195, y: 413), parent: overlay, height: 48)
            menuButton("Back to profiles", name: "profiles-back", point: CGPoint(x: 195, y: 255), parent: overlay, height: 46)
        } else {
            let levels = progress.completedCount
            let stars = progress.totalStars
            label("\(levels) \(levels == 1 ? "level" : "levels") cleared · \(stars) \(stars == 1 ? "star" : "stars")",
                  size: 17, point: CGPoint(x: 195, y: 519), parent: overlay)
            let next = profiles.players.count == 1 ? "A new Player 1 will start at level 1." : "Your other profiles will keep their progress."
            let detail = "Permanently delete this profile, its settings, and its saves from this device? \(next)"
            paragraph(detail, y: 449, parent: overlay, width: 295)
            menuButton("Delete profile", name: "confirm-erase-\(profiles.active.id)", point: CGPoint(x: 195, y: 284), parent: overlay, height: 48)
            menuButton("Cancel", name: "erase-back", point: CGPoint(x: 195, y: 352), parent: overlay, height: 48)
        }
    }

    // First launch and every profile change use the same home, regardless of tutorial progress.
    private func showProfileHome() {
        mapArea = progress.currentLevel / LevelCatalog.levelsPerArea
        questArea = mapArea
        briefingOrigin = "title"
        returnMenu = "title"
        showTitle()
    }

    private func enterPlayer(_ id: String) {
        saveCheckpoint()
        guard profiles.select(id) else { return }
        loadActivePlayer()
    }

    private func loadActivePlayer() {
        // Don't fade the previous player's menu over the new home screen.
        levelMenu?.removeFromParent()
        levelMenu = nil
        courtyardWelcomeArea = nil
        announcedWelcomeArea = nil
        welcomedCompanion = nil
        teamKind = .human
        replayFilter = .stars; replayingForGoals = false
        generatedLevel = nil
        progress = profiles.makeProgress()
        progress.adventure.synchronize(completedLevels: progress.completedCount)
        clearFinishedAttempt()
        selectedQuest = nil; introHost = nil; dialoguePage = 0
        gardenReturnArea = nil; gardenFromCollection = false
        questReturnMenu = "festival-hub"; returnMenu = "title"
        dailyPuzzle = nil; playingDailyKey = nil; earnedDailyReward = false
        gardenSelection = .blossoms
        challengeMode = false
        level = progress.currentLevel
        gameRoot.removeAllActions()
        showProfileHome()
    }

    private func namePlayer(rename: Bool) {
        requestPlayerName?(rename ? profiles.active.name : "") { [weak self] value in
            guard let self, let value else { return }
            guard let nickname = GameProfiles.cleanName(value) else {
                self.showPlayers(message: "Enter a valid name, up to 24 characters.")
                return
            }
            if rename {
                let taken = self.profiles.players.contains {
                    $0.id != self.profiles.active.id && $0.name.caseInsensitiveCompare(nickname) == .orderedSame
                }
                let failure = taken ? "That profile name is already in use." : "Couldn’t save the new name. Try again."
                self.showPlayers(message: self.profiles.renameActive(nickname) ? "Profile renamed" : failure)
            } else {
                // Creating a profile switches the active save immediately.
                self.saveCheckpoint()
                guard self.profiles.create(name: nickname) != nil else {
                    self.showPlayers(message: "That profile name is already in use.")
                    return
                }
                self.loadActivePlayer()
            }
        }
    }

    private func showFestival() { showFestivalHub(area: progress.currentLevel / LevelCatalog.levelsPerArea) }

    private func showSavedProgress(message: String? = nil) {
        menuKind = "saved-progress"
        let overlay = makeMenu(background: "festival-courtyard")
        panel(width: 342, height: 468, point: CGPoint(x: 195, y: 441), parent: overlay)
        label("Saved progress", size: 28, point: CGPoint(x: 195, y: 630), parent: overlay)
        paragraph("\(profiles.active.name)'s levels, stars, buddies, quests and prizes save separately on this iPhone.", y: 554, parent: overlay)
        label("\(progress.completedCount)/\(LevelCatalog.levelCount) stops • \(progress.totalStars)/\(LevelCatalog.maximumStars) stars", size: 19, point: CGPoint(x: 195, y: 468), parent: overlay)
        label(progress.checkpoint.map { "Puzzle \($0.level + 1) ready to resume" } ?? "No unfinished puzzle", size: 17, point: CGPoint(x: 195, y: 428), parent: overlay)
        let stamp = progress.lastSaved.map { DateFormatter.localizedString(from: $0, dateStyle: .short, timeStyle: .short) } ?? "Ready for your first adventure"
        label(stamp, size: 14, point: CGPoint(x: 195, y: 385), parent: overlay)
        if let message {
            let feedback = paragraph(message, y: 350, parent: overlay)
            feedback.name = "save-feedback"; feedback.fontSize = 12; feedback.fontColor = .systemYellow
        }
        menuButton("Save now", name: "save-now", point: CGPoint(x: 195, y: 306), parent: overlay, height: 50)
        label(profiles.active.fileName, size: 12, point: CGPoint(x: 195, y: 246), parent: overlay)
        if let fileName = overlay.children.last as? SKLabelNode { fitLabel(fileName, width: 306) }
        menuButton("Back to festival", name: "festival-menu", point: CGPoint(x: 195, y: 136), parent: overlay, height: 50)
    }

    private func shouldWelcomeCourtyard(_ area: Int) -> Bool {
        area > 0 && LevelCatalog.areas.indices.contains(area) &&
            area <= progress.unlockedLevel / LevelCatalog.levelsPerArea &&
            !progress.hasWelcomedCourtyard(area) &&
            !ProcessInfo.processInfo.arguments.contains(where: { $0.hasSuffix("-preview") })
    }

    private func showCourtyardWelcome(area: Int, action: String) {
        courtyardWelcomeArea = area
        courtyardWelcomeAction = action
        menuKind = "courtyard-welcome"
        let place = LevelCatalog.areas[area]
        let overlay = makeMenu(background: place.background)
        overlay.name = "courtyard-welcome"
        let title = panel(width: 348, height: 172, point: CGPoint(x: 195, y: 708), parent: overlay)
        title.name = "courtyard-welcome-introduction"
        title.strokeColor = .systemYellow
        if announcedWelcomeArea != area {
            announcedWelcomeArea = area
            audio.effect("map-chime", enabled: progress.enabled(.effects), volume: progress.effectsVolume * 0.5)
        }
        label("GRAND FESTIVAL · STOP \(area + 1) OF \(FestivalProject.all.count)", size: 12, point: CGPoint(x: 195, y: 771), parent: overlay)
        (overlay.children.last as? SKLabelNode)?.fontColor = .systemYellow
        label(place.name, size: 25, point: CGPoint(x: 195, y: 738), parent: overlay)
        overlay.children.last?.name = "courtyard-area-name"
        if let areaName = overlay.children.last as? SKLabelNode { fitLabel(areaName, width: 320) }
        let host = FestivalHost.all.first { $0.area == area }
        let neighbor = FestivalNeighbor.all.first { $0.area == area }
        let name = host?.name ?? neighbor?.name ?? "Your festival friends"
        let texture = host.map { atlasTexture("festival-hosts", index: $0.portraitIndex) }
            ?? neighbor.map { neighborTexture($0) }
        let divider = SKShapeNode(rectOf: CGSize(width: 268, height: 1))
        divider.name = "courtyard-introduction-divider"; divider.position = CGPoint(x: 195, y: 711)
        divider.fillColor = UIColor.white.withAlphaComponent(0.3); divider.strokeColor = .clear; overlay.addChild(divider)
        label("Meet \(name)", size: 24, point: CGPoint(x: 195, y: 675), parent: overlay)
        overlay.children.last?.name = "courtyard-resident-name"
        label(host?.role ?? neighbor?.role ?? "Your courtyard neighbor", size: 14, point: CGPoint(x: 195, y: 648), parent: overlay)
        if let role = overlay.children.last as? SKLabelNode {
            role.name = "courtyard-resident-role"; role.fontColor = UIColor(white: 0.92, alpha: 1)
            fitLabel(role, width: 310)
        }
        if let texture {
            // Bust artwork has a painted lower edge. Contain it inside a portrait
            // medallion rather than leaving that edge floating over the scenery.
            let frame = SKShapeNode(circleOfRadius: 116)
            frame.name = "courtyard-portrait-frame"; frame.position = CGPoint(x: 195, y: 478)
            frame.fillColor = UIColor(red: 1, green: 0.94, blue: 0.81, alpha: 1)
            frame.strokeColor = .systemYellow; frame.lineWidth = 3; overlay.addChild(frame)
            let crop = SKCropNode()
            let mask = SKShapeNode(circleOfRadius: 112)
            mask.fillColor = .white; mask.strokeColor = .clear; crop.maskNode = mask; frame.addChild(crop)
            let portrait = SKSpriteNode(texture: texture, size: CGSize(width: 232, height: 232))
            portrait.name = "courtyard-resident-portrait"; crop.addChild(portrait)
            if !UIAccessibility.isReduceMotionEnabled && !ProcessInfo.processInfo.isLowPowerModeEnabled {
                portrait.alpha = 0
                portrait.run(.fadeIn(withDuration: 0.3))
            }
        }
        addCourtyardRewardPreview(area: area, to: overlay)
        let continueTitle = action == "play" ? "Play level \(level + 1)" : action == "resume" ? "Resume level \(level + 1)" : "Levels"
        menuButton(continueTitle, name: "courtyard-welcome-explore", point: CGPoint(x: 195, y: 166), parent: overlay, width: 340, height: 54)
        menuButton("Home", name: "courtyard-welcome-back", point: CGPoint(x: 195, y: 87), parent: overlay, width: 176, height: 44)
        let quiet = UIAccessibility.isReduceMotionEnabled || ProcessInfo.processInfo.isLowPowerModeEnabled
        for index in 0..<(quiet ? 3 : 12) {
            let charm = questIcon(index % 2 == 0 ? "sparkles" : "star.fill", size: 15, color: index % 2 == 0 ? .systemYellow : .systemPink)
            charm.position = CGPoint(x: 34 + CGFloat(index) * (quiet ? 160 : 29), y: 598)
            overlay.addChild(charm)
            if !quiet {
                charm.run(.sequence([.group([.moveBy(x: 0, y: -75, duration: 1.2), .fadeOut(withDuration: 1.2)]), .removeFromParent()]))
            }
        }
    }

    private func addCourtyardRewardPreview(area: Int, to overlay: SKNode) {
        let rewards = Companion.all.filter { $0.unlockAfter == (area + 1) * LevelCatalog.levelsPerArea }
        let strip = panel(width: 344, height: 100, point: CGPoint(x: 195, y: 288), parent: overlay)
        strip.name = "courtyard-reward-preview"
        label(rewards.isEmpty ? "Area keepsake" : "Characters you can unlock", size: 13, point: CGPoint(x: 0, y: 29), parent: strip)
        strip.children.last?.name = "courtyard-reward-heading"
        if rewards.isEmpty {
            let keepsake = FestivalProject.forArea(area)?.keepsake ?? .blossom
            let icon = souvenirArt(keepsake, size: 36)
            icon.position = CGPoint(x: -143, y: -5); strip.addChild(icon)
            label("Clear all 20 levels for the " + keepsake.title, size: 12, point: CGPoint(x: 14, y: -5), parent: strip)
            if let words = strip.children.last as? SKLabelNode { fitLabel(words, width: 280) }
        } else {
            for (index, reward) in rewards.prefix(2).enumerated() {
                let x = rewards.count == 1 ? CGFloat(0) : CGFloat(index == 0 ? -83 : 83)
                let portrait = SKSpriteNode(texture: companionTexture(reward, frame: 0), size: CGSize(width: 37, height: 37))
                portrait.position = CGPoint(x: x - 55, y: -3); strip.addChild(portrait)
                label(reward.name + (reward.kind == .animal ? " • Helper" : " • Guide"), size: 13, point: CGPoint(x: x + 17, y: 8), parent: strip)
                if let words = strip.children.last as? SKLabelNode { fitLabel(words, width: 108) }
                label(progress.unlockLevelProgress(reward), size: 13, point: CGPoint(x: x + 17, y: -9), parent: strip)
                if let id = reward.unlockQuest, let quest = FestivalQuest.all.first(where: { $0.id == id }) {
                    let detail = progress.adventure.completed(quest) ? "Quest done" :
                        "Quest \(progress.adventure.count(quest))/\(quest.steps.count)"
                    label(detail, size: 13, point: CGPoint(x: x + 17, y: -25), parent: strip)
                }
                let preview = SKShapeNode(rectOf: CGSize(width: 164, height: 59), cornerRadius: 8)
                preview.name = "preview-companion-" + reward.id; preview.position = CGPoint(x: x, y: -3)
                preview.fillColor = .clear; preview.strokeColor = .clear; strip.addChild(preview)
            }
        }
        label("20 new levels • Side quests are optional", size: 13, point: CGPoint(x: 0, y: -44), parent: strip)
    }

    /// Frame a conversation across the width of the scene. The artwork ends at the
    /// footer, so the bottom of each painted portrait reads as a waist-up crop.
    @discardableResult
    private func addVisitArt(status: FestivalProjectStatus, portrait: SKTexture, id: String,
                             bottom: CGFloat, to overlay: SKNode) -> (art: SKCropNode, building: SKNode, resident: SKSpriteNode) {
        let isConversation = menuKind == "host" || menuKind == "neighbor-detail"
        let width = size.width
        if isConversation, let scenery = overlay.children.first as? SKSpriteNode, let texture = scenery.texture {
            // Fill the whole visit with one undistorted painting, including behind the controls.
            let source = texture.size()
            let zoom = max(width / source.width, size.height / (source.height * 0.66))
            scenery.size = CGSize(width: source.width * zoom, height: source.height * zoom)
            scenery.position = CGPoint(x: width / 2, y: scenery.size.height / 2)
            scenery.name = "visit-scenery"
        }

        let art = SKCropNode()
        let height = (isConversation ? size.height : 688) - bottom
        let mask = SKSpriteNode(color: .white, size: CGSize(width: width, height: height))
        mask.position = CGPoint(x: width / 2, y: bottom + height / 2)
        art.maskNode = mask
        overlay.addChild(art)

        let building = projectDisplay(status.project, stage: status.stage, includeGuests: false)
        let bounds = building.calculateAccumulatedFrame()
        let scale: CGFloat = isConversation ? 3.95 : min(1.82, 242 / max(1, bounds.width), 208 / max(1, bounds.height))
        building.setScale(scale)
        building.position = CGPoint(x: isConversation ? width / 2 : 256, y: isConversation ? bottom - 18 : 434)
        art.addChild(building)

        let standing = !isConversation && ["hana", "ren", "aki"].contains(id)
            ? UIImage(named: "festival-\(id)-standing") : nil
        let side = min(isConversation ? 368 : 194, height)
        let resident = SKSpriteNode(texture: portrait, size: CGSize(width: side, height: side))
        resident.name = "visit-portrait-" + id
        resident.anchorPoint = CGPoint(x: 0.5, y: 0)
        resident.position = CGPoint(x: isConversation ? width / 2 : 105, y: bottom - 5)
        if let standing {
            resident.texture = SKTexture(image: standing)
            let h: CGFloat = 202
            resident.size = CGSize(width: h * standing.size.width / max(1, standing.size.height), height: h)
            resident.position = CGPoint(x: 85, y: 447)
            let shadow = SKShapeNode(ellipseOf: CGSize(width: 76, height: 9))
            shadow.fillColor = FestivalStyle.shadow; shadow.strokeColor = .clear
            shadow.position = resident.position; art.addChild(shadow)
        }
        resident.zPosition = 2
        art.addChild(resident)
        return (art, building, resident)
    }

    private func showFestivalHub(area: Int, revealStage: Bool = false, now: Date = Date()) {
        guard let status = progress.festivalProject(area: area),
              area * LevelCatalog.levelsPerArea <= progress.unlockedLevel else { showTitle(); return }
        leaveDailyPuzzle()
        mapArea = area; questArea = area
        menuKind = "festival-hub"
        let overlay = makeMenu(background: LevelCatalog.level(area * LevelCatalog.levelsPerArea).gameplayBackground)
        overlay.name = menuKind
        prepareStage(overlay)
        let host = FestivalHost.all.first { $0.area == area }
        let neighbor = FestivalNeighbor.all.first { $0.area == area }
        let portrait = host.map { atlasTexture("festival-hosts", index: $0.portraitIndex) }
            ?? neighbor.map { neighborTexture($0) }
        guard let portrait else { showTitle(); return }
        let (art, pavilion, resident) = addVisitArt(status: status, portrait: portrait,
            id: host?.id ?? neighbor?.id ?? "", bottom: 393, to: overlay)
        let header = panel(width: 342, height: 104, point: CGPoint(x: 195, y: 723), parent: overlay)
        header.name = "festival-progress"
        paperFinish(header)
        header.userData?["isControl"] = true
        header.isAccessibilityElement = true; header.accessibilityTraits = .button
        let arrow = questIcon("chevron.right", size: 16, color: FestivalStyle.jade)
        arrow.position = CGPoint(x: 149, y: 24); header.addChild(arrow)
        let saved = progress.checkpoint
        let continueLevel = saved?.level ?? progress.unlockedLevel
        let place = area == 0 ? "Hana’s market stall" : area == 2 ? "Aki’s lantern walk" : LevelCatalog.areas[area].name
        menuText(place, at: CGPoint(x: 0, y: 24), size: 25, width: 272, in: header)
        header.accessibilityLabel = place
        let next = status.nextThreshold - status.cleared
        let milestones: [String]
        switch area {
        case 0: milestones = ["the stall goes up", "the decorations arrive", "the stall lights up", "the market opens"]
        case 2: milestones = ["the arch goes up", "the lanterns are hung", "the lanterns glow", "the lantern walk opens"]
        default: milestones = ["the pavilion goes up", "the pinwheels arrive", "the lanterns glow", "the parade begins"]
        }
        let caption: String
        if status.complete {
            caption = status.project.finale
        } else if area > 2 {
            caption = revealStage && status.stage > 0 ? status.project.story(stage: status.stage) : status.milestonePreview
        } else if revealStage && status.stage > 0 {
            let milestone = milestones[status.stage - 1]
            caption = milestone.prefix(1).uppercased() + String(milestone.dropFirst()) + "!"
        } else if let invitation = status.hostInvitation,
                  progress.advancesFestivalProject(status.project, level: continueLevel, challenge: saved?.challenge == true) {
            caption = (host?.name ?? "") + ": " + invitation
        } else if next == 1 {
            caption = "Clear one new level here and " + milestones[status.stage]
        } else {
            caption = "\(next) more levels until " + milestones[status.stage]
        }
        menuText(caption, at: CGPoint(x: 0, y: -6), size: 15, width: 312, color: FestivalStyle.jade, in: header).name = "host-milestone-caption"
        header.accessibilityValue = "\(status.cleared) of \(status.project.levels.count) levels cleared. " + caption
        addFestivalLights(status, y: -31, to: header, celebrate: revealStage)

        let lightingPavilion = area == Self.summerCourtyard && status.stage == 3 && revealStage
        let firstLight = 0.48, secondLight = 0.92
        if revealStage && status.stage > 0 && !FestivalStyle.quiet {
            let before = projectDisplay(status.project, stage: status.stage - 1, includeGuests: false)
            before.setScale(pavilion.xScale); before.position = pavilion.position; art.addChild(before)
            if lightingPavilion, let oldPainting = before.childNode(withName: "//project-painted-illustration") as? SKSpriteNode {
                let lamps = addPavilionLanterns(to: oldPainting, lit: false)
                for (lamp, delay) in zip(lamps, [firstLight, secondLight]) {
                    lamp.run(.sequence([.wait(forDuration: delay), .run { [weak lamp] in
                        lamp?.fillColor = .systemYellow; lamp?.strokeColor = .systemOrange; lamp?.glowWidth = 3
                    }]))
                }
            }
            let revealDelay = lightingPavilion ? secondLight : 0
            before.run(.sequence([.wait(forDuration: revealDelay), .fadeOut(withDuration: 0.4), .removeFromParent()]))
            pavilion.alpha = 0
            pavilion.run(.sequence([.wait(forDuration: revealDelay), .fadeIn(withDuration: 0.4)]))
        }

        let quests = FestivalQuest.all.filter { $0.area == area && progress.adventure.available($0, unlockedLevel: progress.unlockedLevel) }
        if area == Self.summerCourtyard && status.stage >= 2 {
            let wheel = courtyardPinwheel(color: pinwheelColor, unveiling: revealStage && status.stage == 2)
            wheel.name = "courtyard-pinwheel"; wheel.position = CGPoint(x: 298, y: pavilion.position.y + 35)
            wheel.zPosition = 1; art.addChild(wheel)
        }

        if area == Self.summerCourtyard && (status.stage == 2 || status.stage == 3),
           let painting = pavilion.childNode(withName: "//project-painted-illustration") as? SKSpriteNode {
            addPavilionLanterns(to: painting, lit: status.stage == 3)
        }
        if lightingPavilion {
            // Attach the cue to this visit so leaving early also cancels its sound.
            overlay.run(.sequence([.wait(forDuration: FestivalStyle.quiet ? 0 : secondLight), .run { [weak self] in
                guard let self else { return }
                self.audio.effect("map-chime", enabled: self.progress.enabled(.effects), volume: self.progress.effectsVolume * 0.5)
            }]), withKey: "pavilion-light-chime")
        }
        let parcelDelivery = area == 0 && status.stage == 2
        let lanternLighting = area == 2 && status.stage == 3
        if parcelDelivery || lanternLighting {
            let prop = parcelDelivery ? questIcon("shippingbox.fill", size: 22, color: FestivalStyle.brass) : rescueObject(kind: .lanterns)
            prop.name = parcelDelivery ? "market-parcel" : "walk-lantern"
            let destination = CGPoint(x: pavilion.position.x + 29, y: pavilion.position.y + (parcelDelivery ? 50 : 78))
            prop.position = destination
            prop.zPosition = 3; art.addChild(prop)
            if revealStage && !FestivalStyle.quiet {
                prop.position = CGPoint(x: resident.position.x + 54, y: resident.position.y + resident.size.height * 0.32)
                let lift = SKAction.move(to: CGPoint(x: destination.x, y: max(destination.y, prop.position.y) + 12), duration: 0.42)
                lift.timingMode = .easeOut
                prop.run(.sequence([lift, .move(to: destination, duration: 0.22)]))
            }
        }
        if revealStage && !FestivalStyle.quiet && (parcelDelivery || lanternLighting || (area == Self.summerCourtyard && (2...3).contains(status.stage))) {
            resident.run(.sequence([.wait(forDuration: lightingPavilion ? 0.1 : 0.45), .rotate(toAngle: -0.035, duration: 0.28),
                               .wait(forDuration: lightingPavilion ? 0.7 : 0.55), .rotate(toAngle: 0, duration: 0.3)]))
        }

        if let source = status.project.chapter.guestArea, progress.hasSouvenir(area: source),
           let guest = FestivalProject.forArea(source), let guestTexture = residentTexture(in: source) {
            let visit = panel(width: 166, height: 36, point: CGPoint(x: 279, y: 414), parent: art)
            visit.name = "festival-visitor-\(source)"
            visit.zPosition = 4
            let face = SKSpriteNode(texture: guestTexture, size: CGSize(width: 34, height: 34))
            face.position.x = -59
            visit.addChild(face)
            menuText(guest.residentName + " is visiting", at: CGPoint(x: 18, y: 0), size: 14, width: 116, color: .white, in: visit)
        }
        let pending = quests.contains { progress.adventure.hasPendingReward($0) }
        let active = quests.first { progress.adventure.accepted($0) && !progress.adventure.completed($0) }
        let hasQuest = !quests.isEmpty
        let questHint: String
        if pending { questHint = "See what you earned" }
        else if let active {
            questHint = "\(active.title) · \(progress.adventure.count(active)) of \(active.steps.count)"
        } else if quests.isEmpty { questHint = area == 0 ? "Side quests after level 3" : "Meet the festival team" }
        else if quests.allSatisfy({ progress.adventure.completed($0) }) { questHint = "All quests complete" }
        else { questHint = "Optional goals in regular levels" }
        dailyMenuDate = now
        let spins = progress.adventure.availableSpins
        addActivityCard(to: overlay)
        let first = activityRow(0, name: hasQuest ? "festival-quests" : "neighbors",
                                title: hasQuest ? "Side quests" : "Neighbors",
                                detail: questHint, image: SKSpriteNode(texture: portrait), to: overlay)
        if pending {
            let gift = questIcon("gift.fill", size: 20, color: FestivalStyle.actionCoral)
            gift.name = "quest-gift-badge"; gift.position = CGPoint(x: 115, y: 11); first.addChild(gift)
        }
        if hasQuest && neighborsAvailable(in: area) {
            let visit = menuSurface("neighbors", "Neighbors", at: CGPoint(x: 87, y: 423), width: 132, height: 44, in: overlay)
            visit.zPosition = 5
            visit.fillColor = FestivalStyle.ink; visit.strokeColor = FestivalStyle.selection; visit.lineWidth = 2
            menuText("Neighbors", at: .zero, size: 16, width: 112, color: .white, in: visit)
        }
        activityRow(1, name: "daily-open", title: "Daily puzzle",
                    detail: progress.activities.hasDailyReward(on: now) ? "Rainbow earned · Play again" : "Win a Rainbow · Free retries",
                    image: bubbleArt(index: 3), to: overlay)
        activityRow(2, name: "open-wheel", title: "Prize wheel",
                    detail: spins == 0 ? progress.adventure.nextSpinHint : "\(spins) free spin" + (spins == 1 ? "" : "s"),
                    image: prizeWheelIcon(), to: overlay)
        addTabs(to: overlay)
    }

    private func prizeWheelIcon() -> SKSpriteNode {
        let base = SKSpriteNode(color: .clear, size: CGSize(width: 52, height: 52))
        let colors: [UIColor] = [.systemPink, .systemYellow, .systemTeal, .systemPurple, .systemBlue, .systemOrange]
        for (i, color) in colors.enumerated() {
            let start = CGFloat(i) * .pi / 3
            let path = CGMutablePath(); path.move(to: .zero)
            path.addArc(center: .zero, radius: 21, startAngle: start, endAngle: start + .pi / 3, clockwise: false)
            path.closeSubpath()
            let slice = SKShapeNode(path: path); slice.fillColor = color
            slice.strokeColor = .clear; base.addChild(slice)
        }
        let rim = SKShapeNode(circleOfRadius: 21)
        rim.lineWidth = 3; rim.strokeColor = FestivalStyle.brass; base.addChild(rim)
        let hub = SKShapeNode(circleOfRadius: 7)
        hub.fillColor = FestivalStyle.cream; hub.strokeColor = FestivalStyle.brass; base.addChild(hub)
        let marker = questIcon("arrowtriangle.down.fill", size: 12, color: FestivalStyle.ink)
        marker.position.y = 20; base.addChild(marker)
        return base
    }

    private func addActivityCard(to overlay: SKNode) {
        let card = SKShapeNode(rectOf: CGSize(width: 348, height: 246), cornerRadius: 26)
        card.position = CGPoint(x: 195, y: 271)
        paperFinish(card); overlay.addChild(card)
        for y in [CGFloat(-41), 41] {
            let line = SKSpriteNode(color: FestivalStyle.brass.withAlphaComponent(0.65), size: CGSize(width: 252, height: 1))
            line.position = CGPoint(x: 26, y: y); card.addChild(line)
        }
    }

    @discardableResult
    private func activityRow(_ index: Int, name: String, title: String, detail: String,
                             image: SKSpriteNode, to overlay: SKNode) -> SKShapeNode {
        let row = menuSurface(name, title, at: CGPoint(x: 195, y: 353 - 82 * CGFloat(index)),
                              width: 342, height: 78, in: overlay)
        row.accessibilityValue = detail
        image.setScale(52 / max(1, image.size.width, image.size.height))
        image.position = CGPoint(x: -132, y: 0); row.addChild(image)
        let main = menuText(title, at: CGPoint(x: -94, y: 11), size: 20, width: 194, in: row)
        main.horizontalAlignmentMode = .left
        let hint = menuText(detail, at: CGPoint(x: -94, y: -13), size: 14, width: 222, color: FestivalStyle.slate, in: row)
        hint.horizontalAlignmentMode = .left
        let arrow = questIcon("chevron.right", size: 17, color: FestivalStyle.jade, bold: true)
        arrow.position.x = 145; row.addChild(arrow)
        return row
    }

    private func prepareStage(_ overlay: SKNode) {
        if let scenery = overlay.children.first as? SKSpriteNode, let source = scenery.texture?.size(), source.width > 0 {
            let scale = max(size.width / source.width, 480 / max(1, source.height))
            scenery.size = CGSize(width: scale * source.width, height: scale * source.height)
            scenery.position.y = 364 + scenery.size.height / 2
            scenery.name = "visit-scenery"
        }
        let floor = SKShapeNode(rectOf: CGSize(width: size.width, height: 448))
        floor.position = CGPoint(x: size.width / 2, y: 224)
        floor.fillColor = UIColor(red: 0.85, green: 0.57, blue: 0.32, alpha: 1)
        floor.strokeColor = FestivalStyle.brass
        FestivalStyle.finish(floor, as: .wood); overlay.addChild(floor)
        for i in 0..<13 {
            let x = CGFloat(i) * 31 + 9
            let y = 686 - 19 * sin(CGFloat(i) * .pi / 12)
            // Garden slots hang in order along the existing festival garland.
            if i % 2 == 1, let decoration = progress.activities.decoration(at: i / 2) {
                let medallion = SKShapeNode(circleOfRadius: 12)
                medallion.name = "festival-decoration-\(i / 2)"
                medallion.position = CGPoint(x: x, y: y - 9)
                medallion.fillColor = FestivalStyle.ink; medallion.strokeColor = FestivalStyle.selection
                medallion.lineWidth = 1.5
                medallion.isAccessibilityElement = true; medallion.accessibilityLabel = decoration.title
                medallion.addChild(gardenIcon(decoration, size: 16))
                overlay.addChild(medallion)
                continue
            }
            let path = CGMutablePath()
            path.move(to: CGPoint(x: x - 14, y: y))
            path.addLine(to: CGPoint(x: x + 14, y: y))
            path.addLine(to: CGPoint(x: x, y: y - 19)); path.closeSubpath()
            let flag = SKShapeNode(path: path)
            flag.fillColor = [FestivalStyle.coral, FestivalStyle.jade, FestivalStyle.cream, FestivalStyle.selection][i % 4]
            flag.strokeColor = .clear; overlay.addChild(flag)
        }
    }

    private func showCollection() {
        menuKind = "collection"
        let overlay = makeMenu(background: LevelCatalog.level(mapArea * LevelCatalog.levelsPerArea).gameplayBackground)
        overlay.name = "collection"
        prepareStage(overlay)
        let animal = progress.selected(.animal), friend = progress.selected(.human)
        let heading = panel(width: 342, height: 84, point: CGPoint(x: 195, y: 733), parent: overlay)
        paperFinish(heading)
        menuText("My collection", at: CGPoint(x: 0, y: 13), size: 27, width: 310, in: heading)
        menuText(animal.name + " & " + friend.name, at: CGPoint(x: 0, y: -17), size: 16, width: 308, in: heading)
        for member in [animal, friend] {
            let pet = member.kind == .animal
            let sprite = SKSpriteNode(texture: companionTexture(member, frame: 0))
            let limit: CGFloat = pet ? 166 : 224
            let scale = min(limit / max(1, sprite.size.height), (pet ? 165 : 214) / max(1, sprite.size.width))
            sprite.setScale(scale); sprite.anchorPoint = CGPoint(x: 0.5, y: 0)
            sprite.position = CGPoint(x: pet ? 102 : 272, y: 412)
            sprite.name = pet ? "collection-buddy" : "collection-friend"
            let shadow = SKShapeNode(ellipseOf: CGSize(width: 121, height: 12))
            shadow.fillColor = FestivalStyle.shadow; shadow.strokeColor = .clear
            shadow.position = CGPoint(x: sprite.position.x, y: 418)
            overlay.addChild(shadow); overlay.addChild(sprite)
            addTeamPin(to: sprite, animal: pet)
        }
        addActivityCard(to: overlay)
        let newMembers = progress.pendingTeammates
        let teamHint: String
        if let first = newMembers.first {
            teamHint = newMembers.count == 1 ? "New \(first.kind == .human ? "guide" : "helper") · \(first.name)"
                : "\(newMembers.count) new teammates to meet"
        } else { teamHint = "Choose a guide and an animal helper" }
        activityRow(0, name: "friends", title: "My team", detail: teamHint,
                    image: SKSpriteNode(texture: companionTexture(newMembers.first ?? animal, frame: 0)), to: overlay)
        activityRow(1, name: "album-open", title: "Festival Album", detail: "Souvenirs and portraits",
                    image: questIcon("book.closed.fill", size: 40, color: FestivalStyle.slate), to: overlay)
        activityRow(2, name: "garden-open", title: "Garden", detail: "Decorate the festival garland",
                    image: questIcon("leaf.fill", size: 40, color: FestivalStyle.jade), to: overlay)
        addTabs(to: overlay)
    }

    internal func showLevelPage(area: Int) {
        mapArea = min(max(0, area), progress.unlockedLevel / LevelCatalog.levelsPerArea)
        showLevels()
    }

    private func showLevels() {
        leaveDailyPuzzle()
        menuKind = "levels"
        let lastArea = progress.unlockedLevel / LevelCatalog.levelsPerArea
        mapArea = min(max(0, mapArea), lastArea)
        let area = LevelCatalog.areas[mapArea]
        let first = mapArea * LevelCatalog.levelsPerArea
        let page = first..<(first + LevelCatalog.levelsPerArea)
        let recentWin = progress.takeLanternWin(in: page)
        let overlay = makeMenu(background: area.background)
        let saved = progress.checkpoint
        let challenge = saved.flatMap { checkpoint in
            checkpoint.challenge == true && checkpoint.level / LevelCatalog.levelsPerArea == mapArea ? checkpoint : nil
        }
        let unlocked = progress.unlockedLevel
        let savedLevel = saved?.challenge == true ? nil : saved?.level
        let nextLevel: Int? = progress.stars(unlocked) == 0 ? unlocked : nil
        // When the saved and next levels are pages apart, offer a direct way to find the other one.
        let jump: (title: String, name: String)?
        if let savedLevel, let nextLevel, savedLevel / LevelCatalog.levelsPerArea != lastArea {
            if mapArea == lastArea { jump = ("Find saved level \(savedLevel + 1)", "find-saved-level") }
            else if mapArea == savedLevel / LevelCatalog.levelsPerArea { jump = ("Find next level \(nextLevel + 1)", "find-next-level") }
            else { jump = nil }
        } else { jump = nil }
        let hasShortcut = challenge != nil || jump != nil
        let rowSpacing = hasShortcut ? 84 : 96
        let tileHeight: CGFloat = hasShortcut ? 76 : 82
        let grid = panel(width: 362, height: 640, point: CGPoint(x: 195, y: 446), parent: overlay)
        grid.name = "level-grid"
        let ratings = page.map { progress.stars($0) }
        let cleared = ratings.filter { $0 > 0 }.count
        label("Levels \(first + 1)\u{2013}\(first + LevelCatalog.levelsPerArea)", size: 24,
              point: CGPoint(x: 0, y: 274), parent: grid)
        label("\(area.name) · \(cleared)/\(ratings.count) cleared", size: 15, point: CGPoint(x: 0, y: 245), parent: grid)
        if let title = grid.children.last as? SKLabelNode { fitLabel(title, width: 222) }
        if mapArea > 0 {
            menuButton("\u{2039}", name: "area-prev", point: CGPoint(x: -144, y: 270), parent: grid, width: 54, height: 56)
        }
        if mapArea < lastArea {
            menuButton("\u{203a}", name: "area-next", point: CGPoint(x: 144, y: 270), parent: grid, width: 54, height: 56)
        }
        for offset in 0..<LevelCatalog.levelsPerArea {
            let index = first + offset
            let available = index <= unlocked
            let current = index == (savedLevel ?? unlocked)
            let tile = SKShapeNode(rectOf: CGSize(width: 76, height: tileHeight), cornerRadius: 16)
            tile.name = available ? "level-\(index)" : "locked"
            tile.userData = ["isControl": available, "isCurrentLevel": current] as NSMutableDictionary
            finishControl(tile, color: current ? FestivalStyle.vermilion : available ? FestivalStyle.jade : FestivalStyle.slate, selected: current)
            if !current { tile.lineWidth = 0 }
            tile.position = CGPoint(x: CGFloat(-129 + offset % 4 * 86), y: CGFloat(180 - offset / 4 * rowSpacing))
            grid.addChild(tile)
            let role = index == savedLevel ? "Resume" : index == nextLevel ? "Next level" : nil
            tile.isAccessibilityElement = true
            tile.accessibilityLabel = "Level \(index + 1)"
            tile.accessibilityTraits = available ? .button : [.button, .notEnabled]
            var details = [String]()
            if !available { details.append("Locked") }
            if let role { details.append(role) }
            if ratings[offset] > 0 { details.append("\(ratings[offset]) of 5 stars") }
            tile.accessibilityValue = details.joined(separator: ", ")
            let objective = LevelCatalog.level(index).objective
            let hasSymbol = available && objective != .clear
            if let role {
                label(role, size: 13, point: CGPoint(x: hasSymbol ? -6 : 0, y: 14), parent: tile)
                if let caption = tile.children.last as? SKLabelNode { fitLabel(caption, width: hasSymbol ? 47 : 60) }
            }
            let hasRating = ratings[offset] > 0
            let numberY: CGFloat = role == nil ? 0 : hasRating ? -11 : -17
            label("\(index + 1)", size: 30, point: CGPoint(x: 0, y: numberY), parent: tile)
            if let number = tile.children.last as? SKLabelNode {
                number.fontName = FestivalStyle.controlFont
                if hasSymbol && role == nil { fitLabel(number, width: 52) }
            }
            if available {
                let stars = ratings[offset]
                if hasSymbol {
                    let symbol = questIcon(objective.symbol, size: 11, color: .white)
                    symbol.name = "map-objective-\(index)"
                    symbol.position = CGPoint(x: 26, y: tileHeight / 2 - 9)
                    tile.addChild(symbol)
                }
                if stars > 0 || role == nil {
                    label(stars > 0 ? "\(stars)/5 \u{2605}" : "Play", size: 14, point: CGPoint(x: 0, y: role == nil ? -23 : -29), parent: tile)
                    guard let caption = tile.children.last as? SKLabelNode else { continue }
                    caption.fontColor = FestivalStyle.cream
                    fitLabel(caption, width: 66)
                    if index == recentWin && !FestivalStyle.quiet {
                        caption.alpha = 0
                        caption.run(.fadeIn(withDuration: 0.4), withKey: "reveal-earned-stars")
                    }
                }
            } else {
                let lock = questIcon("lock.fill", size: 15, color: .white)
                lock.position.y = -17; tile.addChild(lock)
            }
        }
        if let challenge {
            menuButton("Resume challenge \(challenge.level + 1)", name: "resume-challenge",
                       point: CGPoint(x: 0, y: -226), parent: grid, width: 284, height: 44)
        } else if let jump {
            menuButton(jump.title, name: jump.name, point: CGPoint(x: 0, y: -226), parent: grid, width: 284, height: 44)
        }
        if cleared > 0 {
            menuButton("Replay goals", name: "replay-open", point: CGPoint(x: 0, y: -279),
                       parent: grid, width: 284, height: 46)
        } else if let project = progress.festivalProject(area: mapArea) {
            menuText(project.milestonePreview, at: CGPoint(x: 0, y: -278), size: 15,
                     width: 312, color: FestivalStyle.cream, in: grid)
        }
        addTabs(to: overlay)
    }

    private func availableColor() -> Int {
        if let dailyPuzzle {
            var seeded = LayoutRandom(state: dailyPuzzle.seed &+ UInt64(shotsFired) &* 997 &+ UInt64(colorBag.count))
            return BubbleColorQueue.draw(board: board, bag: &colorBag, using: &seeded)
        }
        var random = SystemRandomNumberGenerator()
        return BubbleColorQueue.draw(board: board, bag: &colorBag, using: &random)
    }

    private func reload(animateLoading: Bool = false) {
        loaded?.removeFromParent()
        nextNode?.removeFromParent()
        let node = shotNode(armed ?? .color(currentColor))
        let quiet = FestivalStyle.quiet
        let tossing = animateLoading && !quiet
        node.position = tossing ? FestivalMotion.queuePosition : origin
        node.setScale(tossing ? FestivalMotion.queueScale : 1)
        node.zPosition = tossing ? 5 : 1
        gameRoot.addChild(node)
        loaded = node
        let next = bubble(nextColor)
        next.isAccessibilityElement = !animateLoading; next.accessibilityLabel = "Swap bubbles"; next.accessibilityTraits = .button
        next.name = "swap-bubble"
        next.setScale(FestivalMotion.queueScale)
        let swap = SKShapeNode(circleOfRadius: 11)
        swap.name = "swap-icon"
        swap.fillColor = FestivalStyle.ink; swap.strokeColor = .white; swap.lineWidth = 1.5
        swap.position = CGPoint(x: 18, y: -13); swap.zPosition = 6
        swap.addChild(questIcon("arrow.left.arrow.right", size: 14, color: .white, bold: true))
        next.addChild(swap)
        let queueRing = SKShapeNode(circleOfRadius: 25)
        queueRing.name = "queue-ring"
        queueRing.fillColor = UIColor.white.withAlphaComponent(0.85); queueRing.strokeColor = .systemYellow
        queueRing.lineWidth = 2; queueRing.zPosition = -1; next.addChild(queueRing)
        next.position = FestivalMotion.queuePosition
        next.alpha = tossing ? 0 : 1
        gameRoot.addChild(next)
        nextNode = next

        loadingBubble = animateLoading
        guard animateLoading else { return }
        audio.effect("load", enabled: progress.enabled(.effects), volume: progress.effectsVolume)
        let socket = origin
        let transfer: SKAction
        if quiet {
            transfer = .wait(forDuration: 0.08)
        } else {
            animateCompanion(.animal, frames: BuddyPersonality.loadingFrames(id: progress.selected(.animal).id))
            if let helper = gameRoot.childNode(withName: "companion-0"), helper.action(forKey: "helper-cheer") == nil {
                // A small lean from the feet. A matching shot already has its own hop or tilt.
                let lean = SKAction.rotate(toAngle: -0.06, duration: 0.14)
                let settle = SKAction.rotate(toAngle: 0, duration: 0.23)
                lean.timingMode = .easeInEaseOut
                settle.timingMode = .easeInEaseOut
                helper.run(.sequence([lean, settle]), withKey: "helper-toss")
            }
            transfer = .customAction(withDuration: FestivalMotion.tossDuration) { [weak next] bubble, elapsed in
                let pose = FestivalMotion.toss(at: elapsed, into: socket)
                bubble.position = pose.position
                bubble.setScale(pose.scale)
                next?.alpha = pose.queueAlpha
            }
        }
        node.run(.sequence([transfer, .run { [weak self, weak node] in
            guard let node else { return }
            self?.finishHandoff(node)
        }]), withKey: "buddy-toss")
    }

    private func finishHandoff(_ node: SKNode) {
        guard loadingBubble, loaded === node else { return }
        node.position = origin
        node.setScale(1)
        node.zPosition = 1
        nextNode?.alpha = 1
        nextNode?.isAccessibilityElement = true
        loadingBubble = false
    }

    private func animateSwap() {
        guard !FestivalStyle.quiet, let incoming = loaded, let outgoing = nextNode else { return }
        let socket = origin
        incoming.zPosition = 5
        outgoing.zPosition = 4
        outgoing.isAccessibilityElement = false
        outgoing.childNode(withName: "swap-icon")?.isHidden = true
        outgoing.childNode(withName: "queue-ring")?.isHidden = true
        func apply(_ pose: FestivalMotion.SwapPose, to node: SKNode, and other: SKNode?) {
            node.position = pose.incoming
            node.setScale(pose.incomingScale)
            other?.position = pose.outgoing
            other?.setScale(pose.outgoingScale)
        }
        apply(FestivalMotion.swapPose(at: 0, socket: socket), to: incoming, and: outgoing)
        let duration = FestivalMotion.swapDuration
        let travel = SKAction.customAction(withDuration: duration) { [weak outgoing] node, elapsed in
            apply(FestivalMotion.swapPose(at: elapsed / CGFloat(duration), socket: socket), to: node, and: outgoing)
        }
        incoming.run(.sequence([travel, .run { [weak self, weak incoming] in
            guard let self, let incoming, self.loaded === incoming else { return }
            self.seatSwap()
        }]), withKey: "bubble-swap")
    }

    private func seatSwap() {
        loaded?.position = origin
        loaded?.zPosition = 1
        loaded?.setScale(1)
        nextNode?.position = FestivalMotion.queuePosition
        nextNode?.zPosition = 0
        nextNode?.setScale(FestivalMotion.queueScale)
        nextNode?.childNode(withName: "swap-icon")?.isHidden = false
        nextNode?.childNode(withName: "queue-ring")?.isHidden = false
        nextNode?.isAccessibilityElement = true
    }

    private func finishSwap() {
        guard let loaded, loaded.action(forKey: "bubble-swap") != nil else { return }
        loaded.removeAction(forKey: "bubble-swap")
        seatSwap()
    }

    private func refreshHUD() {
        updateDangerLine()
        refreshCounters()
        for (name, count) in [("rainbow", rainbowLeft), ("bomb", bombLeft)] {
            let box = gameRoot.childNode(withName: name) as? SKShapeNode
            if let label = box?.childNode(withName: "count") as? SKLabelNode {
                label.text = "\(count)"; label.fontSize = 13; fitLabel(label, width: 22)
            }
            box?.alpha = count > 0 ? 1 : 0.35
            box?.isAccessibilityElement = true
            box?.accessibilityLabel = name == "rainbow" ? "Rainbow" : "Bomb"
            box?.accessibilityHint = name == "rainbow" ? "Pops the largest neighboring color group." : "Clears nearby bubbles."
            box?.accessibilityValue = "\(count) left"
            let selected = (name == "rainbow" && armed == .rainbow) || (name == "bomb" && armed == .bomb)
            box?.accessibilityTraits = count == 0 ? [.button, .notEnabled] : selected ? [.button, .selected] : .button
            box?.strokeColor = selected ? FestivalStyle.selection : .clear
            box?.lineWidth = selected ? 4 : 1.5
        }
    }

    // Reuse the drawing nodes across drag events. Only the board simulation
    // decides where a shot sticks and which bubbles will fall.
    private static func guideCircle(_ pool: inout [SKShapeNode], index: Int, radius: CGFloat) -> SKShapeNode {
        if index == pool.count { pool.append(SKShapeNode(circleOfRadius: radius)) }
        return pool[index]
    }

    internal func updateAim(_ target: CGPoint) {
        guidedFlight = nil
        finishSwap()
        let location = BubblePoint(x: Double(target.x), y: Double(target.y))
        if aimGesture.isActive { aimGesture.update(at: location) }
        else { aimGesture.begin(at: location) }
        guide.removeAllChildren()
        gameRoot.childNode(withName: "cancel-cue")?.isHidden = !aimGesture.shouldCancel
        if aimGesture.shouldCancel { return }
        let angle = aimGesture.angle
        // The barrel and guide must track the finger exactly. Only the handwheel trails.
        gameRoot.childNode(withName: "cannon")?.zRotation = -CGFloat(angle)
        handwheelTarget = -CGFloat(angle) * 2.5
        clearShotFeedback()
        guard progress.enabled(.guide) else { return }
        let flight = BubbleGeometry.flight(angle: angle, board: board, ceilingOffset: ceilingOffset)
        guidedFlight = flight
        let contrast = progress.enabled(.contrast) || UIAccessibility.isDarkerSystemColorsEnabled
        for (index, point) in BubbleGeometry.bouncePoints(flight).enumerated() {
            let bounce = Self.guideCircle(&aimBounces, index: index, radius: 7)
            bounce.name = "aim-bounce"
            bounce.zPosition = 3
            bounce.position = CGPoint(x: point.x, y: point.y)
            bounce.fillColor = .systemYellow; bounce.strokeColor = FestivalStyle.ink; bounce.lineWidth = 2
            guide.addChild(bounce)
        }
        if let landing = flight.landing {
            var preview = board
            let result = preview.place(armed ?? .color(currentColor), at: landing)
            let removed = result.matched.union(result.dropped)
            var projectedGoal = puzzleGoal
            projectedGoal.collect(removed)
            // A winning shot ends the puzzle before the press advances.
            let danger = !projectedGoal.completed(on: preview) &&
                lowestCenter(in: preview, offset: offsetAfterShot(shotsFired + 1)) < BubbleGeometry.lossLine
            aimOutcome.fillColor = danger ? FestivalStyle.vermilion : FestivalStyle.ink
            landingRing.strokeColor = danger ? .systemRed : .systemYellow
            let rescuedCount = puzzleGoal.remaining.count - projectedGoal.remaining.count
            let noun = currentMission?.targetNoun(count: rescuedCount) ?? puzzleGoal.kind.targetNoun(count: rescuedCount)
            let cleared = removed.subtracting([landing]).count
            let text: String
            if danger { text = "Crosses danger line" }
            else if rescuedCount > 0 { text = "Free \(rescuedCount) \(noun)" }
            else if cleared > 0 { text = "Clear \(cleared) " + (cleared == 1 ? "bubble" : "bubbles") }
            else if !board.armor.isSubset(of: preview.armor) { text = "Crack the ice" }
            else { text = removed.isEmpty ? "Attach here" : "No bubbles cleared" }
            if aimWords.text != text {
                aimWords.text = text; aimWords.fontSize = 14
                fitLabel(aimWords, width: GameplayHUDLayout.feedbackTextWidth)
            }
            guide.addChild(aimOutcome)
            var highlighted = 0
            for cell in removed where board.bubbles[cell] != nil {
                let highlight = Self.guideCircle(&aimHighlights, index: highlighted, radius: 19)
                highlighted += 1
                highlight.position = point(cell); highlight.fillColor = .clear
                highlight.strokeColor = result.matched.contains(cell) ? .systemYellow : .systemTeal
                highlight.lineWidth = 3; guide.addChild(highlight)
            }
        }
        for (index, position) in FestivalMotion.guideDots(flight).enumerated() {
            let dot = Self.guideCircle(&aimDots, index: index, radius: 2.5)
            dot.fillColor = .white
            dot.strokeColor = FestivalStyle.ink.withAlphaComponent(contrast ? 1 : 0.78)
            dot.lineWidth = contrast ? 1.75 : 1
            dot.position = position
            guide.addChild(dot)
        }
        if let landing = flight.landing {
            landingRing.name = "aim-landing"
            // At the outermost cells a bank marker can share the landing space.
            // Keep the predicted bubble and its matching symbol in front.
            landingRing.zPosition = 4
            landingRing.position = point(landing)
            landingRing.fillColor = FestivalStyle.ink.withAlphaComponent(0.72)
            landingRing.lineWidth = contrast ? 4 : 3
            landingArt.texture = (loaded as? SKSpriteNode)?.texture
            landingArt.size = CGSize(width: 36, height: 36)
            landingArt.alpha = contrast ? 0.95 : 0.72
            if landingArt.parent == nil { landingRing.addChild(landingArt) }
            guide.addChild(landingRing)
        }
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard !suspended, !aiming, boosterPress == nil, touches.count == 1, let touch = touches.first else { return }
        if levelMenu != nil && ProcessInfo.processInfo.systemUptime < menuReadyAt { return }
        finishSwap()
        let location = touch.location(in: self)
        let names = interactionNames(at: location)
        if levelMenu != nil {
            guard !wheelSpinning else { return }
            if menuKind == "level-briefing", warnedSave != nil, names.contains("briefing-play"),
               ProcessInfo.processInfo.systemUptime < replacementReadyAt { return }
            menuControlFeedback(names)
            handleMenu(names); return
        }
        guard ProcessInfo.processInfo.systemUptime >= puzzleInputReadyAt else { return }
        if finished {
            if names.contains("result-play") { advanceCampaignPuzzle() }
            else if names.contains("result-next") { continueAfterResult() }
            else { dismissCelebrationEffects() }
            return
        }
        if names.contains("game-menu") || names.contains("quest-objective") {
            // Resolve a committed shot first. Never cover its result with a pause screen.
            if projectile != nil { saveCheckpoint() }
            guard !finished else { return }
            if names.contains("game-menu") { showGameMenu() } else { showObjectives() }
            return
        }

        if consumeReadyTap() { return }
        if names.contains("control-tip") {
            gameRoot.childNode(withName: "control-tip")?.removeFromParent()
            return
        }
        guard projectile == nil, !loadingBubble, !ceilingMoving else { return }
        if !challengeMode, let control = names.first(where: { ["rainbow", "bomb"].contains($0) }) {
            boosterPress = (touch, control, touch.timestamp, false)
            gameRoot.run(.sequence([.wait(forDuration: FestivalMotion.helpDelay), .run { [weak self] in
                guard let self, self.boosterPress?.name == control else { return }
                self.boosterPress?.explained = true
                self.showControlHelp(control)
            }]), withKey: "control-help")
            return
        }
        if names.contains("swap-bubble") { selectShotControl("swap-bubble"); return }
        guard location.y > CGFloat(AimGesture.cancelLine) && location.y < 722 else { return }
        aiming = true
        gameRoot.childNode(withName: "puzzle-coach")?.isHidden = true
        gameRoot.childNode(withName: "control-tip")?.removeFromParent()
        aimTouch = touch
        animateCompanion(.human, frames: [1, 2])
        aimGesture.begin(at: BubblePoint(x: Double(location.x), y: Double(location.y)))
        updateAim(location)
    }

    private func cancelBoosterPress() {
        boosterPress = nil
        gameRoot.removeAction(forKey: "control-help")
    }

    internal func endBoosterPress(_ name: String, duration: TimeInterval, inside: Bool) {
        guard inside, !challengeMode, ["rainbow", "bomb"].contains(name),
              !suspended, levelMenu == nil, !finished else { return }
        if duration >= FestivalMotion.helpDelay { showControlHelp(name) }
        else { selectShotControl(name) }
    }

    internal func selectShotControl(_ name: String) {
        guard hasStartedPuzzle, !awaitingReadyTap, !suspended, !finished, !aiming,
              levelMenu == nil, projectile == nil, !loadingBubble, !ceilingMoving else { return }
        finishSwap()
        let swapping = name == "swap-bubble" && armed == nil
        switch name {
        case "rainbow" where !challengeMode && rainbowLeft > 0:
            armed = armed == .rainbow ? nil : .rainbow
        case "bomb" where !challengeMode && bombLeft > 0:
            armed = armed == .bomb ? nil : .bomb
        case "swap-bubble":
            armed = nil
            swap(&currentColor, &nextColor)
        default: return
        }
        gameRoot.childNode(withName: "control-tip")?.removeFromParent()
        reload()
        if swapping { animateSwap() }
        refreshHUD()
        showPracticeHint()
    }

    private func restoreAimingHints() {
        guard levelMenu == nil, hasStartedPuzzle, !finished, !suspended else { return }
        gameRoot.childNode(withName: "puzzle-coach")?.isHidden = false
        showPracticeHint()
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        if let press = boosterPress, touches.contains(press.touch),
           !interactionNames(at: press.touch.location(in: self)).contains(press.name) {
            cancelBoosterPress()
        }
        guard aiming, let touch = aimTouch, touches.contains(touch) else { return }
        updateAim(touch.location(in: self))
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        // An empty set cancels the entire gesture, including any pending help timer.
        if touches.isEmpty || boosterPress.map({ touches.contains($0.touch) }) == true { cancelBoosterPress() }
        guard let touch = aimTouch, touches.isEmpty || touches.contains(touch) else { return }
        aiming = false
        guidedFlight = nil
        aimGesture.cancel()
        aimTouch = nil
        gameRoot.childNode(withName: "cancel-cue")?.isHidden = true
        guide.removeAllChildren()
        restoreAimingHints()
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        if let press = boosterPress, touches.contains(press.touch) {
            cancelBoosterPress()
            guard !press.explained else { return }
            endBoosterPress(press.name, duration: press.touch.timestamp - press.began,
                            inside: interactionNames(at: press.touch.location(in: self)).contains(press.name))
            return
        }
        guard aiming, let touch = aimTouch, touches.contains(touch), !finished, projectile == nil, !loadingBubble, levelMenu == nil else { return }
        releaseAim(at: touch.location(in: self))
    }

    internal func releaseAim(at lift: CGPoint) {
        aimTouch = nil
        aiming = false
        guide.removeAllChildren()
        gameRoot.childNode(withName: "cancel-cue")?.isHidden = true
        let preview = guidedFlight
        guidedFlight = nil
        guard let angle = aimGesture.end(at: BubblePoint(x: Double(lift.x), y: Double(lift.y))) else {
            restoreAimingHints()
            return
        }
        launchShot(angle: angle, preview: preview)
    }

    internal func continueAfterResult(showBuddy: Bool = true) {
        guard finished else { return }
        dismissCelebrationEffects()
        if dailyPuzzle != nil {
            if won { showFestivalHub(area: mapArea) } else { beginSelectedLevel() }
            return
        }
        let returnsToLevels = gameRoot.childNode(withName: "//result-next")?.userData?["returnsToLevels"] as? Bool ?? false
        if !won && (returnsToLevels || progress.lives(for: level, challenge: challengeMode).available == 0) {
            clearFinishedAttempt()
            showLevelPage(area: level / LevelCatalog.levelsPerArea)
            return
        }
        if won && milestoneVisitTitle != nil {
            milestoneVisitTitle = nil
            showFestivalHub(area: level / LevelCatalog.levelsPerArea, revealStage: true); return
        }
        if let first = completedQuests.first {
            if completedQuests.count > 1 { showQuests(area: first.area) }
            else { showQuest(first) }
            return
        }
        if let area = newlyCompletedProjectArea {
            newlyCompletedProjectArea = nil
            showFestivalProject(area: area, celebrating: true)
            return
        }
        if won && replayingForGoals {
            clearFinishedAttempt()
            replayingForGoals = false
            showAlbum()
            return
        }
        if won && !challengeMode && showBuddy, let buddy = resultCompanion { showBuddyWelcome(buddy); return }
        if challengeMode && won {
            challengeMode = false
            clearFinishedAttempt()
            showLevelPage(area: level / LevelCatalog.levelsPerArea)
            return
        }
        if won && level == LevelCatalog.levelCount - 1 { showEnding(); return }
        if won { advanceCampaignPuzzle(); return }
        beginSelectedLevel()
    }

    // Consume the result before changing levels or profiles. Persistent rewards live in progress.
    private func clearFinishedAttempt() {
        awaitingReadyTap = false
        gameRoot.childNode(withName: "puzzle-coach")?.removeFromParent()
        gameRoot.childNode(withName: "result")?.removeFromParent()
        finished = false; won = false; hasStartedPuzzle = false
        milestoneVisitTitle = nil; newlyCompletedProjectArea = nil
        completedQuests = []; residentMilestone = nil; resultCompanion = nil
    }

    private func advanceCampaignPuzzle() {
        if replayingForGoals && finished && won {
            dismissCelebrationEffects()
            clearFinishedAttempt()
            replayingForGoals = false
            showAlbum()
            return
        }
        guard finished, won, dailyPuzzle == nil, !challengeMode,
              level + 1 < LevelCatalog.levelCount else { return }
        dismissCelebrationEffects()
        clearFinishedAttempt()
        level += 1
        mapArea = level / LevelCatalog.levelsPerArea
        showLevelBriefing(restoring: false, quickPlay: true)
    }

    internal func launchShot(angle: Double) {
        launchShot(angle: angle, preview: nil)
    }

    private func launchShot(angle: Double, preview: BubbleFlight?) {
        guard hasStartedPuzzle, !suspended, angle.isFinite, abs(angle) <= BubbleGeometry.maxAngle, !finished, projectile == nil, !loadingBubble, !ceilingMoving, levelMenu == nil, let shot = loaded else { return }
        guard !awaitingReadyTap else { return }
        finishSwap()
        if !attemptCounted && !ProcessInfo.processInfo.arguments.contains(where: { $0.hasSuffix("-preview") }) {
            if dailyPuzzle == nil {
                guard progress.takeTry(for: level, challenge: challengeMode) else { showLives(); return }
            }
            if !challengeMode { progress.recordAttempt(level) }
            if !progress.tutorialSeen { progress.tutorialSeen = true }
            attemptCounted = true
            profiles.persistActive()
        }
        for name in ["level-arrival", "target-feedback", "character-reaction", "drop-feedback", "puzzle-coach"] {
            gameRoot.childNode(withName: name)?.removeFromParent()
        }
        clearShotEffects()
        let kind = armed ?? .color(currentColor)
        // Aiming holds the ceiling still. Animate and settle the exact path shown on release.
        let flight = preview ?? BubbleGeometry.flight(angle: angle, board: board, ceilingOffset: ceilingOffset)
        shotsFired += 1
        lastBankPoint = flight.bounces.last
        shotBankCount = BubbleGeometry.bouncePoints(flight).count
        questPlay.bounces += shotBankCount
        if kind == .rainbow || kind == .bomb { boosterShots += 1 }
        projectile = shot
        pendingFlight = (flight.landing, kind)
        shot.name = "flying-bubble"
        loaded = nil
        if kind == .rainbow { if freeRainbow { freeRainbow = false } else { pendingGift = .rainbow }; rainbowLeft -= 1 }
        if kind == .bomb { if freeBomb { freeBomb = false } else { pendingGift = .bomb }; bombLeft -= 1 }
        armed = nil
        shots -= 1
        cannonFeedback()
        audio.effect("launch", enabled: progress.enabled(.effects), volume: progress.effectsVolume)
        refreshHUD()
        let path = CGMutablePath()
        for (index, point) in flight.points.enumerated() {
            let position = CGPoint(x: point.x, y: point.y)
            if index == 0 { path.move(to: position) } else { path.addLine(to: position) }
        }
        shot.run(.sequence([.follow(path, asOffset: false, orientToPath: false, speed: 620), .run { [weak self, weak shot] in
            guard let self, let shot else { return }
            self.settle(shot, landing: flight.landing, kind: kind)
        }]))
    }

    private func distance(_ a: CGPoint, _ b: CGPoint) -> CGFloat { hypot(a.x - b.x, a.y - b.y) }

    private func settle(_ shot: SKNode, landing: Cell?, kind: BubbleShot) {
        guard projectile === shot else { return }
        pendingFlight = nil
        shot.name = nil
        if let pendingGift { progress.adventure.consumeGift(pendingGift); self.pendingGift = nil }
        guard let cell = landing else {
            shot.removeFromParent()
            projectile = nil
            finish(success: false)
            return
        }
        shot.removeFromParent()
        shot.position = point(cell)
        playfield.addChild(shot)
        nodes[cell] = shot
        projectile = nil
        let previousBoard = board
        let oldColors = previousBoard.bubbles
        let oldSpecials = previousBoard.specials
        let oldArmor = previousBoard.armor
        let result = board.place(kind, at: cell)
        let rescued = puzzleGoal.remaining.intersection(result.matched.union(result.dropped))
        let completingObjective = !puzzleGoal.remaining.isEmpty && rescued == puzzleGoal.remaining
        let orderedRescues = rescued.sorted { $0.row == $1.row ? $0.column < $1.column : $0.row < $1.row }
        let lastLantern = completingObjective && puzzleGoal.kind == .lanterns && dailyPuzzle == nil && !challengeMode
            ? orderedRescues.last : nil
        if lastLantern == nil {
            for (index, target) in orderedRescues.prefix(8).enumerated() {
                rescueEffect(at: point(target), order: index, completing: completingObjective)
            }
        }
        puzzleGoal.collect(result.matched.union(result.dropped))
        if !rescued.isEmpty && !puzzleGoal.completed(on: board) { showTargetFeedback() }
        for cracked in oldArmor.subtracting(board.armor) where board.bubbles[cracked] != nil {
            nodes[cracked]?.childNode(withName: "puzzle-armor")?.removeFromParent()
            armorCrackEffect(at: point(cracked))
        }
        let bankBonus = PuzzleRewards.bankBonus(bounces: shotBankCount, removed: result.matched.count + result.dropped.count)
        if bankBonus > 0 {
            bankMatches += 1; score += bankBonus
            if let contact = lastBankPoint, !FestivalStyle.quiet {
                let flash = SKShapeNode(circleOfRadius: 8)
                flash.name = "shot-accent"
                flash.strokeColor = .systemYellow; flash.fillColor = .clear; flash.lineWidth = 3
                flash.zPosition = 4; flash.position = CGPoint(x: contact.x, y: contact.y)
                gameRoot.addChild(flash)
                flash.run(.sequence([.group([.scale(to: 2.1, duration: 0.24), .fadeOut(withDuration: 0.24)]), .removeFromParent()]))
            }
        }
        let previousItems = questPlay.collected
        questPlay.recordRemoval(matched: result.matched, dropped: result.dropped, from: previousBoard)
        if !challengeMode && level == 0 && !result.matched.isEmpty {
            progress.practiceDone = true; gameRoot.childNode(withName: "practice-caption")?.removeFromParent()
        }
        let refunds = result.matched.filter { oldSpecials[$0] == .riverPearl }.count
        shots = min(attemptShotBudget, shots + refunds)
        if refunds > 0 { refreshCounters() }
        let quiet = FestivalStyle.quiet
        let lean = limitEffects
        let ordered: (Cell, Cell) -> Bool = { $0.row == $1.row ? $0.column < $1.column : $0.row < $1.row }
        let wave = result.matched.map { match in
            (cell: match, delay: FestivalMotion.popDelay(from: cell, to: match, quiet: quiet))
        }.sorted { a, b in
            a.delay == b.delay ? ordered(a.cell, b.cell) : a.delay < b.delay
        }
        for (index, ripple) in wave.enumerated() {
            let match = ripple.cell
            if index < (lean || quiet ? 6 : 10) {
                popEffect(at: point(match), color: palette[oldColors[match] ?? currentColor],
                          special: oldSpecials[match], quiet: quiet, delay: ripple.delay, fragments: index < (lean ? 2 : 4))
            }
            guard let node = nodes.removeValue(forKey: match) else { continue }
            node.name = "retiring-bubble"
            node.childNode(withName: "danger-glow")?.removeFromParent()
            let swell = SKAction.scale(to: quiet ? 1 : 1.15, duration: 0.10)
            swell.timingMode = .easeOut
            node.run(.sequence([.wait(forDuration: ripple.delay), .group([swell, .fadeOut(withDuration: 0.16)]), .removeFromParent()]))
        }
        for (index, dropped) in result.dropped.sorted(by: ordered).enumerated() {
            guard let node = nodes.removeValue(forKey: dropped) else { continue }
            node.name = "retiring-bubble"
            node.childNode(withName: "danger-glow")?.removeFromParent()
            guard !quiet else {
                node.run(.sequence([.fadeOut(withDuration: 0.16), .removeFromParent()]))
                continue
            }
            let start = point(dropped)
            let delay = FestivalMotion.fallDelay(index: index, quiet: quiet)
            if index < (lean ? 2 : 4) {
                dropTrail(at: start, color: palette[oldColors[dropped] ?? currentColor], delay: delay)
            }
            let direction: CGFloat = start.x < origin.x ? -1 : 1
            let fall = SKAction.moveBy(x: direction * 14, y: min(0, 285 - start.y), duration: FestivalMotion.fallDuration)
            fall.timingMode = .easeIn
            node.run(.sequence([.wait(forDuration: delay), .group([
                fall, .rotate(byAngle: direction * 0.75, duration: FestivalMotion.fallDuration), .fadeOut(withDuration: FestivalMotion.fallDuration)
            ]), .removeFromParent()]))
        }
        let wonShot = puzzleGoal.completed(on: board)
        if !quiet && (wonShot || bankBonus > 0 || result.dropped.count >= 5 || !rescued.isEmpty) {
            acknowledgeHelper(victory: wonShot)
        }
        score += result.matched.count * 10 + result.dropped.count * 20
        if !wonShot && !result.dropped.isEmpty && rescued.isEmpty {
            let cheers = panel(width: GameplayHUDLayout.feedbackWidth, height: 30, point: GameplayHUDLayout.feedbackCenter, parent: gameRoot)
            cheers.name = "drop-feedback"
            cheers.zPosition = 12
            let praise = result.dropped.count >= 5
                ? BuddyPersonality.cheer(id: progress.selected(.animal).id, event: .drop) : "Nice drop!"
            let words = feedbackText("\(praise) +\(result.dropped.count * 20)", size: 16, at: .zero, parent: cheers, color: FestivalStyle.selection)
            words.numberOfLines = 1; fitLabel(words, width: GameplayHUDLayout.feedbackTextWidth)
            cheers.run(.sequence([.wait(forDuration: 0.55), .fadeOut(withDuration: 0.35), .removeFromParent()]))
        }
        // One short message per shot keeps rescues, drops and buddy reactions legible.
        if !wonShot && result.dropped.isEmpty && rescued.isEmpty {
            if bankBonus > 0 { characterReaction(BuddyPersonality.cheer(id: progress.selected(.animal).id, event: .bank), quiet: quiet) }
            else if !warnedLowBoard && (shots <= 5 || board.bubbles.keys.contains(where: { point($0).y < 425 })) {
                warnedLowBoard = true
                characterReaction(BuddyPersonality.cheer(id: progress.selected(.animal).id, event: .low), quiet: quiet)
            }
        }
        if !result.matched.isEmpty {
            if !quiet, let animal = gameRoot.childNode(withName: "companion-0") {
                let action = BuddyPersonality.celebration(
                    id: progress.selected(.animal).id, dropped: result.dropped.count, bankMatch: bankBonus > 0,
                    foundItem: previousItems != questPlay.collected || (!rescued.isEmpty && puzzleGoal.kind == .charms),
                    waterMatch: [3, 5, 7, 8, 10].contains(activeLevel.area) && result.matched.contains { oldColors[$0] == 2 })
                animateHelper(animal, celebration: action ?? (wonShot ? .perkUp : nil))
            }
            if progress.enabled(.vibration) { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
        }
        let cracked = !oldArmor.subtracting(board.armor).isEmpty
        let cue = !rescued.isEmpty ? "rescue" : result.dropped.count >= 5 ? "big-drop" : cracked ? "armor-crack" : kind == .bomb ? "bomb" : !result.matched.isEmpty ? "pop" : "stick"
        audio.effect(cue, enabled: progress.enabled(.effects), volume: progress.effectsVolume)
        if result.matched.isEmpty && result.dropped.isEmpty && !cracked {
            stickFeedback(on: shot, quiet: quiet)
        }
        if wonShot { finish(success: true, lastLantern: lastLantern.map { point($0) }); return }
        let newOffset = offsetAfterShot(shotsFired)
        if newOffset > ceilingOffset {
            ceilingOffset = newOffset
            positionCeiling(animated: true)
        }
        if shots <= 0 || crossedDangerLine {
            updateDangerLine()
            finish(success: false)
            return
        }
        currentColor = board.playableColors.contains(nextColor) ? nextColor : availableColor()
        nextColor = availableColor()
        reload(animateLoading: true)
        refreshHUD()
        saveCheckpoint()
    }

    private func finish(success: Bool, lastLantern: CGPoint? = nil) {
        guard !finished else { return }
        cancelBoosterPress()
        puzzleInputReadyAt = ProcessInfo.processInfo.systemUptime + 0.25
        let previousBest = progress.bestScore(level)
        let firstClear = success && dailyPuzzle == nil && !challengeMode && progress.stars(level) == 0
        let spinsBeforePuzzle = progress.adventure.availableSpins
        var newChallengeRibbon = false
        residentMilestone = nil
        milestoneVisitTitle = nil
        newlyCompletedProjectArea = nil
        if firstClear, let stop = activeLevel.residentMilestone {
            let area = level / LevelCatalog.levelsPerArea
            let name = FestivalHost.all.first { $0.area == area }?.name ?? FestivalNeighbor.all.first { $0.area == area }?.name ?? "Your neighbor"
            let cheer = FestivalMoments.message(area: area, stop: stop)
            residentMilestone = "\(name): \(stop) levels cleared! \(cheer)"
        }
        let previousProject = progress.festivalProject(area: level / LevelCatalog.levelsPerArea)
        let hadSouvenir = progress.hasSouvenir(area: level / LevelCatalog.levelsPerArea)
        for name in ["level-arrival", "target-feedback", "control-tip", "puzzle-coach"] { gameRoot.childNode(withName: name)?.removeFromParent() }
        if let dailyPuzzle { progress.activities.clearCheckpoint(for: dailyPuzzle) }
        else { progress.clearCheckpoint() }
        if !challengeMode && !ProcessInfo.processInfo.arguments.contains(where: { $0.hasSuffix("-preview") }) {
            progress.recordOutcome(index: level, won: success, shotsRemaining: shots, shotsFired: shotsFired, bankMatches: bankMatches, boosterShots: boosterShots)
        }
        finished = true
        won = success
        aimTouch = nil
        guidedFlight = nil
        aimGesture.cancel()
        for name in ["rainbow", "bomb", "game-menu"] { gameRoot.childNode(withName: name)?.isHidden = true }
        aiming = false
        guide.removeAllChildren()
        loaded?.removeFromParent()
        nextNode?.removeFromParent()
        clearShotFeedback()
        // Hold the painted cheer, then let the guide answer the helper's hop.
        animateCompanion(.animal, frames: success ? [3, 3, 0] : [0])
        animateCompanion(.human, frames: success ? [0, 3, 3, 0] : [0])
        if success {
            if !challengeMode && !ProcessInfo.processInfo.arguments.contains(where: { $0.hasSuffix("-preview") }) {
                earnedMedals = progress.recordCollection(level: level, stars: PuzzleRating.stars(shotsRemaining: shots, budget: attemptShotBudget), boosters: boosterShots, banks: bankMatches)
            }
            if dailyPuzzle == nil && challengeMode && PuzzleRating.stars(shotsRemaining: shots, budget: attemptShotBudget) == PuzzleRating.maximumStars {
                let area = level / LevelCatalog.levelsPerArea
                newChallengeRibbon = !progress.challengeWon(area)
                if newChallengeRibbon { progress.recordChallenge(area) }
            }
            if let dailyPuzzle {
                earnedDailyReward = progress.activities.complete(dailyPuzzle, adventure: progress.adventure)
                status.text = earnedDailyReward ? "Daily puzzle complete! A Rainbow is saved for your journey." : "Daily puzzle complete! Today's reward is already collected."
            }
            score += shots * 25
            if dailyPuzzle == nil { status.text = level % 3 == 0 && FestivalHost.all.indices.contains(level / LevelCatalog.levelsPerArea) ? FestivalHost.all[level / LevelCatalog.levelsPerArea].encouragement : "Beautiful popping!" }
            let unlocked = challengeMode ? [] : progress.recordVictory(index: level, score: score,
                                                   stars: PuzzleRating.stars(shotsRemaining: shots, budget: attemptShotBudget))
            if !challengeMode, let project = progress.festivalProject(area: level / LevelCatalog.levelsPerArea),
               project.stage > (previousProject?.stage ?? 0) {
                milestoneVisitTitle = project.complete ? nil : project.project.milestoneVisitTitle
                let name = project.project.residentName
                residentMilestone = "\(name): \(project.cleared) levels cleared! " + project.project.story(stage: project.stage)
            }
            if !challengeMode, progress.claimProjectReward(area: level / LevelCatalog.levelsPerArea) {
                newlyCompletedProjectArea = level / LevelCatalog.levelsPerArea
            }
            earnedCourtyardSouvenir = !challengeMode && !hadSouvenir && progress.hasSouvenir(area: level / LevelCatalog.levelsPerArea)
            let advanced = challengeMode ? [] : FestivalQuest.all.filter { quest in
                guard let goal = progress.adventure.activeStep(quest, level: level) else { return false }
                return questPlay.satisfies(goal, for: quest)
            }
            completedQuests = challengeMode ? [] : progress.adventure.recordWin(level: level, play: questPlay, completedLevels: progress.completedCount)
            if !replayingForGoals && completedQuests.isEmpty && milestoneVisitTitle == nil &&
                newlyCompletedProjectArea == nil && level + 1 < LevelCatalog.levelCount {
                resultCompanion = unlocked.first
            }
            if let quest = advanced.first {
                let count = progress.adventure.count(quest)
                let note = advanced.count > 1 ? "Two side quests advanced" : "\(quest.title) · \(count)/\(quest.steps.count)"
                questProgressLine = note
                status.text = note
            }
            if !unlocked.isEmpty && completedQuests.isEmpty { status.text = "New team member: \(unlocked.map { $0.name }.joined(separator: ", "))" }
            if progress.enabled(.vibration) { UINotificationFeedbackGenerator().notificationOccurred(.success) }
            audio.effect(activeLevel.number.isMultiple(of: 10) ? "milestone" : "victory", enabled: progress.enabled(.effects), volume: progress.effectsVolume)
            if activeLevel.number.isMultiple(of: 10) { celebrateArea() }
            if !FestivalStyle.quiet, let helper = gameRoot.childNode(withName: "companion-0") {
                // A final match can already have a hop in progress.
                animateHelper(helper, celebration: .perkUp)
            }
        } else if !FestivalStyle.quiet, let helper = gameRoot.childNode(withName: "companion-0"),
                  helper.action(forKey: "helper-cheer") == nil {
            let tilt = SKAction.rotate(toAngle: 0.08, duration: 0.15)
            let rest = SKAction.rotate(toAngle: 0, duration: 0.15)
            tilt.timingMode = .easeInEaseOut; rest.timingMode = .easeInEaseOut
            helper.run(.sequence([tilt, rest]), withKey: "helper-cheer")
        }
        showPuzzleResult(success: success, firstClear: firstClear, newBest: success && !challengeMode && score > previousBest, newChallengeRibbon: newChallengeRibbon,
                         earnedSpins: progress.adventure.availableSpins - spinsBeforePuzzle, lastLantern: lastLantern)
        refreshCounters()
        profiles.persistActive()
    }
}

private extension FestivalScene {
    internal func interactionNames(at location: CGPoint) -> [String] {
        let parent = levelMenu ?? gameRoot
        let point = convert(location, to: parent)
        let hits = parent.nodes(at: point)
        let names = hits.flatMap { node -> [String] in
            var result: [String] = []; var current: SKNode? = node
            while let value = current { if let name = value.name { result.append(name) }; current = value.parent }
            return result
        }
        // Keep controls at least 44 physical points tall on compact iPhones.
        let scale = min((view?.bounds.width ?? size.width) / size.width, (view?.bounds.height ?? size.height) / size.height)
        let minimum = 44 / max(0.1, scale)
        if levelMenu == nil, !finished, let gear = gameRoot.childNode(withName: "game-menu"),
           abs(point.x - gear.position.x) <= max(54, minimum) / 2,
           abs(point.y - gear.position.y) <= max(54, minimum) / 2 {
            return ["game-menu"]
        }
        if levelMenu == nil, !finished, let next = nextNode,
           CGRect(x: next.position.x - minimum / 2, y: next.position.y - minimum / 2,
                  width: minimum, height: minimum).contains(point) {
            return names + ["swap-bubble"]
        }
        let decorationNames: Set<String> = ["shot-accent", "result", "control-tip", "level-grid", "courtyard-resident",
                                            "map-area-header", "map-activities", "map-journey-header", "courtyard-welcome-introduction",
                                            "courtyard-portrait-frame", "courtyard-reward-preview", "companion-preview-card", "reward-medallion",
                                            "wheel-information", "map-reward-caption", "quest-information", "quest-heading"]
        var targets: [SKNode] = []
        func collectTargets(_ container: SKNode) {
            for node in container.children where !node.isHidden && node.alpha > 0 && node.zPosition >= 0 {
                if node.name?.hasPrefix("journey-") == true { continue }
                if node is SKShapeNode, let name = node.name, !decorationNames.contains(name) { targets.append(node) }
                if levelMenu != nil || node.name == "result" { collectTargets(node) }
            }
        }
        collectTargets(parent)
        func frame(of node: SKNode) -> CGRect {
            guard let container = node.parent else { return .zero }
            let rect = node.calculateAccumulatedFrame()
            let corners = [CGPoint(x: rect.minX, y: rect.minY), CGPoint(x: rect.maxX, y: rect.minY),
                           CGPoint(x: rect.minX, y: rect.maxY), CGPoint(x: rect.maxX, y: rect.maxY)]
                .map { container.convert($0, to: parent) }
            let xs = corners.map(\.x), ys = corners.map(\.y)
            return CGRect(x: xs.min()!, y: ys.min()!, width: xs.max()! - xs.min()!, height: ys.max()! - ys.min()!)
        }
        if targets.contains(where: { names.contains($0.name!) }) { return names }
        let nearby = targets.filter { node in
            let rect = frame(of: node)
            return rect.insetBy(dx: -max(0, (minimum - rect.width) / 2), dy: -max(0, (minimum - rect.height) / 2)).contains(point)
        }.min { a, b in
            let x = frame(of: a), y = frame(of: b)
            return hypot(x.midX - point.x, x.midY - point.y) < hypot(y.midX - point.x, y.midY - point.y)
        }
        return nearby?.name.map { names + [$0] } ?? names
    }

    func questIcon(_ name: String, size: CGFloat, color: UIColor = .white, bold: Bool = false) -> SKSpriteNode {
        let resolvedColor = color.resolvedColor(with: view?.traitCollection ?? UITraitCollection.current)
        let key = "\(name)|\(size)|\(resolvedColor.cgColor)|\(bold)"
        let canvas = CGSize(width: size, height: size)
        if let texture = symbolTextures[key] { return SKSpriteNode(texture: texture, size: canvas) }
        let configuration = bold ? UIImage.SymbolConfiguration(weight: .bold) : nil
        let image = (UIImage(systemName: name, withConfiguration: configuration) ?? UIImage(systemName: "star.fill")!)
            .withTintColor(resolvedColor, renderingMode: .alwaysOriginal)
        // Rasterize symbol tint before SpriteKit uploads the texture. Keeping a
        // template symbol image can lose its tint and show black on device.
        let format = UIGraphicsImageRendererFormat()
        format.scale = 3
        let raster = UIGraphicsImageRenderer(size: canvas, format: format).image { _ in
            let scale = min(size / image.size.width, size / image.size.height)
            let width = image.size.width * scale, height = image.size.height * scale
            image.draw(in: CGRect(x: (size - width) / 2, y: (size - height) / 2, width: width, height: height))
        }
        let texture = SKTexture(image: raster)
        if symbolTextures.count >= 128 { symbolTextures.removeAll() }
        symbolTextures[key] = texture
        return SKSpriteNode(texture: texture, size: canvas)
    }

    func showQuests(area: Int) {
        questArea = area
        menuKind = "quests"
        let overlay = makeMenu(background: LevelCatalog.areas[area].background)
        panel(width: 342, height: 82, point: CGPoint(x: 195, y: 705), parent: overlay)
        menuText("Side quests", at: CGPoint(x: 195, y: 718), size: 26, width: 300, color: .white, in: overlay)
        menuText("Optional goals in regular levels", at: CGPoint(x: 195, y: 687), size: 15, width: 300, color: FestivalStyle.cream, in: overlay)
        let quests = FestivalQuest.all.filter { $0.area == area && progress.adventure.available($0, unlockedLevel: progress.unlockedLevel) }
        if quests.isEmpty {
            let message = area == 0 && progress.unlockedLevel < 3 ? "Enjoy the first three levels. Your first side quest appears afterward." : "No side quests in this courtyard yet. Keep playing levels!"
            paragraph(message, y: 520, parent: overlay)
        }
        for (index, quest) in quests.enumerated() {
            let card = panel(width: 342, height: 112, point: CGPoint(x: 195, y: 555 - CGFloat(index) * 136), parent: overlay)
            card.name = "quest-\(quest.id)"
            finishControl(card, color: FestivalStyle.slate)
            label(quest.title, size: 20, point: CGPoint(x: 0, y: 25), parent: card)
            let count = progress.adventure.count(quest)
            let text = progress.adventure.hasPendingReward(quest) ? "New reward · " + quest.rewardItem :
                progress.adventure.completed(quest) ? "Complete · " + quest.rewardItem :
                progress.adventure.accepted(quest) ? "\(count)/\(quest.steps.count) done · \(quest.steps[count])" : quest.objectiveSummary
            card.isAccessibilityElement = true
            card.accessibilityLabel = quest.title
            card.accessibilityValue = text
            card.accessibilityTraits = .button
            let detail = SKLabelNode(fontNamed: "AvenirNext-Medium")
            detail.text = text; detail.fontSize = 15; detail.numberOfLines = 2
            detail.preferredMaxLayoutWidth = 290; detail.verticalAlignmentMode = .center
            detail.position = CGPoint(x: 0, y: -17); card.addChild(detail)
        }
        menuButton(celebrationAfterQuest ? "See the celebration" : "Back to festival",
                   name: "quest-back", point: CGPoint(x: 195, y: 130), parent: overlay)
    }

    private func neighborsAvailable(in area: Int) -> Bool {
        area * LevelCatalog.levelsPerArea <= progress.unlockedLevel && FestivalNeighbor.all.contains { $0.area == area }
    }

    func showNeighbors() {
        guard neighborsAvailable(in: questArea) else { showLevels(); return }
        menuKind = "neighbors"
        let overlay = makeMenu(background: LevelCatalog.areas[questArea].background)
        panel(width: 342, height: 85, point: CGPoint(x: 195, y: 732), parent: overlay)
        label("Our festival neighbors", size: 26, point: CGPoint(x: 195, y: 748), parent: overlay)
        label(LevelCatalog.areas[questArea].name, size: 17, point: CGPoint(x: 195, y: 714), parent: overlay)
        if let host = FestivalHost.all.first(where: { $0.area == questArea }) {
            menuButton("Meet " + host.name, name: "courtyard-greeting", point: CGPoint(x: 195, y: 250),
                       parent: overlay, width: 270, height: 54)
        }
        for (index, neighbor) in FestivalNeighbor.all.filter({ $0.area == questArea }).enumerated() {
            let tile = panel(width: 342, height: 145, point: CGPoint(x: 195, y: 592 - CGFloat(index) * 170), parent: overlay)
            tile.name = "neighbor-\(neighbor.id)"
            finishControl(tile, color: FestivalStyle.slate)
            let portrait = SKSpriteNode(texture: neighborTexture(neighbor), size: CGSize(width: 128, height: 128))
            portrait.position.x = -96; tile.addChild(portrait)
            for (text, fontSize, y) in [(neighbor.name, CGFloat(23), CGFloat(29)), (neighbor.role, 12, 0), (progress.hasMet(neighbor) ? "Say hello again" : "Tap to meet", 14, -32)] {
                label(text, size: fontSize, point: CGPoint(x: -12, y: y), parent: tile)
                if let words = tile.children.last as? SKLabelNode { words.horizontalAlignmentMode = .left; fitLabel(words, width: 164) }
            }
        }
        menuButton("Back to festival", name: "quest-back", point: CGPoint(x: 195, y: 140), parent: overlay)
    }

    internal func showNeighbor(_ neighbor: FestivalNeighbor) {
        guard progress.neighborIsAvailable(neighbor), let project = progress.festivalProject(area: neighbor.area) else { return }
        questArea = neighbor.area
        let met = progress.hasMet(neighbor)
        progress.markMet(neighbor)
        menuKind = "neighbor-detail"
        let overlay = makeMenu(background: LevelCatalog.areas[neighbor.area].background)
        addVisitArt(status: project, portrait: neighborTexture(neighbor), id: neighbor.id, bottom: conversationBase, to: overlay)
        let update = neighbor.name == project.project.residentName ? project.returningGreeting : nil
        addSpeechBubble(name: neighbor.name, role: neighbor.role, words: met ? (update ?? neighbor.greeting) : neighbor.introduction,
                        below: conversationBase, to: overlay)
        conversationButtons("Done", action: "neighbor-back", on: overlay)
    }

    func neighborTexture(_ neighbor: FestivalNeighbor) -> SKTexture {
        if neighbor.portraitIndex >= 8 {
            let index = neighbor.portraitIndex - 8
            return SKTexture(rect: CGRect(x: CGFloat(index % 3) / 3, y: CGFloat(1 - index / 3) / 2,
                                          width: 1.0 / 3, height: 0.5),
                             in: SKTexture(imageNamed: "festival-summer-neighbors"))
        }
        if neighbor.portraitIndex >= 6 {
            return SKTexture(rect: CGRect(x: CGFloat(neighbor.portraitIndex - 6) / 2, y: 0, width: 0.5, height: 1),
                             in: SKTexture(imageNamed: "festival-neighbors-extra"))
        }
        return atlasTexture("festival-neighbors", index: neighbor.portraitIndex)
    }

    internal func showQuest(_ quest: FestivalQuest) {
        guard progress.adventure.available(quest, unlockedLevel: progress.unlockedLevel) else { return }
        if progress.adventure.hasPendingReward(quest) {
            progress.adventure.acknowledgeReward(quest)
            profiles.persistActive()
        }
        if menuKind != "quest-detail" && menuKind != "level-briefing" { questReturnMenu = menuKind }
        selectedQuest = quest; questArea = quest.area; menuKind = "quest-detail"
        let overlay = makeMenu(background: LevelCatalog.areas[quest.area].background)
        let heading = panel(width: 342, height: 84, point: CGPoint(x: 195, y: 736), parent: overlay)
        heading.name = "quest-heading"
        label(quest.title, size: 24, point: CGPoint(x: 195, y: 748), parent: overlay)
        if let title = overlay.children.last as? SKLabelNode { fitLabel(title, width: 310) }
        label("Optional side quest", size: 15, point: CGPoint(x: 195, y: 715), parent: overlay)
        let portrait = SKSpriteNode(texture: atlasTexture("festival-hosts", index: quest.area))
        portrait.size = CGSize(width: 190, height: 190); portrait.position = CGPoint(x: 195, y: 595)
        overlay.addChild(portrait)
        let completed = progress.adventure.completed(quest)
        let details = panel(width: 342, height: completed ? 276 : 234, point: CGPoint(x: 195, y: completed ? 350 : 368), parent: overlay)
        details.name = "quest-information"
        if completed && quest.id == "toy" {
            portrait.position.y = 600
            let floor = SKShapeNode(rectOf: CGSize(width: 210, height: 12), cornerRadius: 4)
            floor.position = CGPoint(x: 195, y: 501); floor.fillColor = .brown; floor.strokeColor = .systemYellow
            overlay.addChild(floor)
            let toy = questIcon("tennisball.fill", size: 27, color: .systemYellow)
            toy.position = CGPoint(x: 247, y: 518); overlay.addChild(toy)
        }
        if completed && quest.id == "picnic" {
            portrait.removeFromParent()
            let cloth = SKShapeNode(rectOf: CGSize(width: 220, height: 20), cornerRadius: 6)
            cloth.position = CGPoint(x: 195, y: 510); cloth.fillColor = .systemPink; cloth.strokeColor = .white
            overlay.addChild(cloth)
            for (index, kind) in [Companion.Kind.animal, .human].enumerated() {
                let friend = progress.selected(kind)
                let sprite = SKSpriteNode(texture: companionTexture(friend, frame: 0), size: CGSize(width: 90, height: 90))
                sprite.anchorPoint = CGPoint(x: 0.5, y: 0); sprite.position = CGPoint(x: index == 0 ? 145 : 245, y: 513)
                overlay.addChild(sprite)
            }
            let basket = questIcon("basket.fill", size: 28, color: .systemYellow)
            basket.position = CGPoint(x: 195, y: 526); overlay.addChild(basket)
        }
        let guide = Companion.all.first { $0.unlockQuest == quest.id }
        let item = quest.decoration?.title ?? "Garden decoration"
        if completed {
            let thanks = paragraph(quest.thanks, y: 446, parent: overlay)
            thanks.fontSize = 16
            let bonus: String
            if let guide {
                bonus = progress.unlocked(guide) ? "\(guide.name) is ready in My team." :
                    "Clear \(guide.unlockAfter) levels to unlock \(guide.name)."
            } else if quest.id == "toy" {
                bonus = "Star Pin unlocked · Find it in My team"
            } else { bonus = "Place your new decoration in the garden." }
            menuText(bonus, at: CGPoint(x: 195, y: 403), size: 14, width: 308, color: .white, in: overlay)
            let reward = SKShapeNode(rectOf: CGSize(width: 310, height: 64), cornerRadius: 16)
            reward.name = "quest-earned-reward"; reward.position = CGPoint(x: 195, y: 354)
            reward.fillColor = UIColor(red: 1, green: 0.88, blue: 0.46, alpha: 1)
            FestivalStyle.finish(reward, as: .reward); overlay.addChild(reward)
            let gift = questIcon(quest.decoration?.symbol ?? "gift.fill", size: 27, color: FestivalStyle.ink)
            gift.position.x = -128; reward.addChild(gift)
            menuText(item + " for your garden", at: CGPoint(x: 14, y: 12), size: 16, width: 246, in: reward)
            menuText("1 spin earned on the Prize wheel", at: CGPoint(x: 14, y: -12), size: 13, width: 246, in: reward)
            menuText("Choose a decoration color", at: CGPoint(x: 195, y: 293), size: 16, width: 304, color: .white, in: overlay)
            for (index, color) in Self.decorationColors.enumerated() {
                let option = SKShapeNode(circleOfRadius: 22)
                option.position = CGPoint(x: 125 + CGFloat(index) * 70, y: 242)
                option.name = "quest-style-\(index)"
                let selected = progress.adventure.style(quest) == index
                option.userData = ["isControl": true] as NSMutableDictionary
                option.isAccessibilityElement = true
                option.accessibilityLabel = ["Pink", "Yellow", "Teal"][index]
                option.accessibilityTraits = selected ? [.button, .selected] : .button
                finishControl(option, color: color, selected: selected)
                if selected {
                    let disc = SKShapeNode(circleOfRadius: 10)
                    disc.fillColor = FestivalStyle.ink; disc.strokeColor = .clear
                    disc.addChild(questIcon("checkmark", size: 12, bold: true))
                    option.addChild(disc)
                }
                overlay.addChild(option)
            }
            menuButton("Place in garden", name: "quest-garden", point: CGPoint(x: 195, y: 172), parent: overlay, height: 44)
        } else {
            let step = progress.adventure.count(quest)
            let saved = progress.checkpoint
            let next = progress.adventure.nextLevel(quest, unlockedLevel: progress.unlockedLevel, saved: saved)
            let accepted = progress.adventure.accepted(quest)
            let title = quest.conversation(step: step)
            menuText(title, at: CGPoint(x: 195, y: 458), size: 17, width: 308, color: FestivalStyle.selection, in: overlay)
            let symbol = quest.stepSymbol(step)
            var tint = FestivalStyle.cream
            if case .color(let color) = quest.goals[step] { tint = palette[color] }
            let sample = questIcon(symbol, size: 22, color: tint)
            sample.position = CGPoint(x: 60, y: 412); overlay.addChild(sample)
            let instruction = paragraph(quest.instruction(step: step), y: 412, parent: overlay, width: 254)
            instruction.name = "quest-action"; instruction.fontSize = 16; instruction.position.x = 213
            menuText("Step \(step + 1) of \(quest.steps.count) · Do this and win the level.", at: CGPoint(x: 195, y: 367),
                     size: 14, width: 308, color: .white, in: overlay)
            menuText("Each step needs a different level in this area.", at: CGPoint(x: 195, y: 346),
                     size: 14, width: 308, color: .white, in: overlay)
            menuText("Garden gift · " + item + " + 1 wheel spin", at: CGPoint(x: 195, y: 308),
                     size: 15, width: 308, color: FestivalStyle.selection, in: overlay).name = "quest-prize"
            let extra = guide.map { "For \($0.name), finish this quest and clear \($0.unlockAfter) levels." }
                ?? (quest.id == "toy" ? "You also get a Star Pin for your team." : "Use this decoration in your garden.")
            menuText(extra, at: CGPoint(x: 195, y: 281), size: 14, width: 308, color: .white, in: overlay)
            if let next {
                let resume = saved?.level == next && saved?.challenge != true
                let verb = resume ? "Resume" : "Play"
                let action = accepted ? verb : "Accept & " + verb.lowercased()
                menuButton("\(action) level \(next + 1)", name: accepted ? "quest-play" : "quest-accept",
                           point: CGPoint(x: 195, y: 204), parent: overlay, height: 54)
            } else {
                let note = panel(width: 330, height: 52, point: CGPoint(x: 195, y: 204), parent: overlay)
                menuText("Finish your saved level first.", at: CGPoint(x: 0, y: 9), size: 16,
                         width: 300, color: .white, in: note)
                menuText("Then return here for the next step.", at: CGPoint(x: 0, y: -10), size: 14,
                         width: 300, color: .white, in: note)
            }
        }
        let exit = questReturnMenu == "quests" ? "Back to quests" : "Back to festival"
        menuButton(celebrationAfterQuest ? "See the celebration" : exit, name: "quest-dialogue-back",
                   point: CGPoint(x: 195, y: 104), parent: overlay, width: 248, height: 44)
    }

    private func pavilionLantern(size: CGSize, lit: Bool) -> SKShapeNode {
        let lamp = SKShapeNode(ellipseOf: size)
        lamp.name = lit ? "pavilion-lantern-lit" : "pavilion-lantern-unlit"
        lamp.fillColor = lit ? .systemYellow : UIColor(red: 0.72, green: 0.65, blue: 0.53, alpha: 1)
        lamp.strokeColor = lit ? .systemOrange : FestivalStyle.brass
        lamp.glowWidth = lit ? 3 : 0
        lamp.blendMode = lit ? .add : .alpha
        lamp.alpha = lit ? 0.42 : 0.85
        if !lit {
            let hanger = SKShapeNode(rectOf: CGSize(width: 1.5, height: size.height * 0.7))
            hanger.fillColor = .brown; hanger.strokeColor = .clear
            hanger.position.y = size.height * 0.82; lamp.addChild(hanger)
            let seam = SKShapeNode(ellipseOf: CGSize(width: size.width * 0.41, height: size.height))
            seam.strokeColor = .brown; seam.lineWidth = 0.6; lamp.addChild(seam)
        }
        return lamp
    }

    @discardableResult
    private func addPavilionLanterns(to painting: SKSpriteNode, lit: Bool) -> [SKShapeNode] {
        // Centers of the two lanterns in the painted pavilion, measured from its bottom left.
        [CGFloat(0.19), 0.75].map { x in
            let lamp = pavilionLantern(size: CGSize(width: painting.size.width * 0.11, height: painting.size.height * 0.10), lit: lit)
            lamp.position = CGPoint(x: (x - 0.5) * painting.size.width, y: painting.size.height * 0.57)
            lamp.zPosition = 1
            painting.addChild(lamp)
            return lamp
        }
    }

    private static let decorationColors: [UIColor] = [.systemPink, .systemYellow, .systemTeal]

    private var pinwheelColor: UIColor {
        guard let quest = FestivalQuest.all.first(where: { $0.id == "pinwheels" }),
              progress.adventure.completed(quest) else { return FestivalStyle.coral }
        return Self.decorationColors[progress.adventure.style(quest)]
    }

    func courtyardPinwheel(color: UIColor, unveiling: Bool = false) -> SKNode {
        let pinwheel = SKNode()
        let stem = SKShapeNode(rectOf: CGSize(width: 2, height: 66))
        stem.position.y = -34; stem.fillColor = .white; stem.strokeColor = .clear; pinwheel.addChild(stem)
        let head = SKNode(); head.name = "pinwheel-head"; pinwheel.addChild(head)
        for blade in 0..<4 {
            let path = CGMutablePath(); path.move(to: .zero); path.addLine(to: CGPoint(x: 0, y: 13)); path.addLine(to: CGPoint(x: 11, y: 8)); path.closeSubpath()
            let shape = SKShapeNode(path: path); shape.fillColor = blade % 2 == 0 ? color : .white
            shape.strokeColor = .clear; shape.zRotation = CGFloat(blade) * .pi / 2; head.addChild(shape)
        }
        if !FestivalStyle.quiet {
            let breeze = SKAction.repeatForever(.rotate(byAngle: .pi * 2, duration: 4))
            if unveiling { head.run(.sequence([.rotate(byAngle: .pi * 2, duration: 0.65), breeze])) }
            else { head.run(breeze) }
        }
        return pinwheel
    }

    private func gardenIcon(_ decoration: GardenDecoration, size: CGFloat) -> SKSpriteNode {
        let quest = decoration.questID.flatMap { id in FestivalQuest.all.first { $0.id == id } }
        let style = quest.map { progress.adventure.style($0) } ?? 0
        let tint = Self.decorationColors[style]
        return questIcon(decoration.symbol, size: size, color: tint)
    }

    private var boosterSupply: String {
        "Saved boosters: Rainbow ×\(progress.adventure.rainbowGifts) • Bomb ×\(progress.adventure.bombGifts)"
    }

    private func updateSpinCount(_ label: SKLabelNode) {
        let spins = progress.adventure.availableSpins
        label.text = spins == 0 ? progress.adventure.nextSpinHint : "Free spins: \(spins)"
        label.fontSize = 20
        fitLabel(label, width: 304)
    }

    func showWheel() {
        menuKind = "wheel"
        pendingWheelPrize = nil
        let overlay = makeMenu(background: LevelCatalog.areas[mapArea].background)
        panel(width: 342, height: 112, point: CGPoint(x: 195, y: 718), parent: overlay)
        label("Festival Prize Wheel", size: 26, point: CGPoint(x: 195, y: 731), parent: overlay)
        let credits = SKLabelNode(fontNamed: "AvenirNext-Bold")
        credits.name = "wheel-credits"
        updateSpinCount(credits)
        credits.position = CGPoint(x: 195, y: 694); overlay.addChild(credits)
        let wheel = SKNode(); wheel.name = "prize-wheel"; wheel.position = CGPoint(x: 195, y: 478)
        overlay.addChild(wheel)
        let colors: [UIColor] = [.systemPink, .systemYellow, .systemTeal, .systemPurple, .systemBlue, .systemOrange]
        for (index, prize) in FestivalPrize.allCases.enumerated() where progress.adventure.wheelWeight(prize) > 0 {
            let sector = progress.adventure.wheelSector(for: prize)
            let start = CGFloat(sector.lowerBound), end = CGFloat(sector.upperBound)
            let center = (start + end) / 2
            let path = CGMutablePath(); path.move(to: .zero)
            path.addArc(center: .zero, radius: 139, startAngle: start, endAngle: end, clockwise: false)
            path.closeSubpath()
            let wedge = SKShapeNode(path: path); wedge.fillColor = colors[index]; wedge.strokeColor = .white; wedge.lineWidth = 2
            wheel.addChild(wedge)
            let icon: SKNode = prize == .rainbow ? shotNode(.rainbow) : prize == .bomb ? shotNode(.bomb) : questIcon(prize.symbol, size: 22)
            icon.position = CGPoint(x: cos(center) * 93, y: sin(center) * 93)
            wheel.addChild(icon)
        }
        let pointer = SKShapeNode(path: { let p = CGMutablePath(); p.move(to: CGPoint(x: -13, y: 14)); p.addLine(to: CGPoint(x: 13, y: 14)); p.addLine(to: CGPoint(x: 0, y: -9)); p.closeSubpath(); return p }())
        pointer.position = CGPoint(x: 195, y: 624); pointer.fillColor = .white; pointer.strokeColor = .systemYellow; overlay.addChild(pointer)
        let information = panel(width: 342, height: 134, point: CGPoint(x: 195, y: 255), parent: overlay)
        information.name = "wheel-information"; information.fillColor = FestivalStyle.ink
        let result = SKLabelNode(fontNamed: "AvenirNext-Bold")
        result.name = "wheel-result"; result.fontSize = 20
        result.text = progress.adventure.lastPrize.map { "Last prize · \($0.title)" } ?? "What can I win?"
        fitLabel(result, width: 310)
        result.position = CGPoint(x: 195, y: 291); overlay.addChild(result)
        let prizes = progress.adventure.wheelPrizes
        var hints = ["Boosters help in levels."]
        if prizes.contains(.lanternColors) { hints.append("Bunting decorates your garden.") }
        if prizes.contains(where: { $0 == .starPin || $0 == .blossomPin || $0 == .riverPin }) {
            hints.append("Pins dress your team.")
        }
        let instructions = paragraph(hints.joined(separator: " "), y: 255, parent: overlay, width: 306)
        instructions.fontSize = 14
        menuText("1 spin per 5 new levels or 1 side quest", at: CGPoint(x: 195, y: 207),
                 size: 14, width: 312, color: FestivalStyle.cream, in: overlay)
        if progress.adventure.availableSpins > 0 {
            menuButton("Spin", name: "wheel-spin", point: CGPoint(x: 195, y: 158), parent: overlay, height: 44)
        }
        menuButton("Back to festival", name: "quest-back", point: CGPoint(x: 195, y: 92), parent: overlay, height: 44)
    }

    func spinWheel() {
        guard !wheelSpinning, let overlay = levelMenu, let wheel = overlay.childNode(withName: "prize-wheel") else { return }
        var random = SystemRandomNumberGenerator()
        // Capture sectors before draw changes ownership and therefore future odds.
        let sectors = Dictionary(uniqueKeysWithValues: FestivalPrize.allCases.map { ($0, progress.adventure.wheelSector(for: $0)) })
        guard let prize = progress.adventure.draw(using: &random), let sector = sectors[prize] else { return }
        pendingWheelPrize = prize
        if let credits = overlay.childNode(withName: "wheel-credits") as? SKLabelNode {
            updateSpinCount(credits)
        }
        overlay.childNode(withName: "wheel-spin")?.alpha = 0.4
        let quiet = FestivalStyle.quiet
        if !quiet { view?.preferredFramesPerSecond = 60 }
        let start = wheel.zRotation
        let center = CGFloat((sector.lowerBound + sector.upperBound) / 2)
        let angle = FestivalMotion.spinAngle(from: start, sectorCenter: center, quiet: quiet)
        let duration: TimeInterval = quiet ? 0.3 : 2.8
        let spin = SKAction.customAction(withDuration: duration) { node, elapsed in
            let t = elapsed / CGFloat(duration)
            node.zRotation = start + angle * FestivalMotion.spinProgress(t)
        }
        wheel.run(.sequence([spin, .run { [weak self, weak overlay, weak wheel] in
            guard let self, let overlay, self.levelMenu === overlay else { return }
            wheel?.zRotation = start + angle
            self.finishWheelSpin()
        }]), withKey: "prize-spin")
    }

    private func finishWheelSpin() {
        // The draw already spent the credit and saved the reward. Only present it once.
        guard menuKind == "wheel", let prize = pendingWheelPrize else { return }
        pendingWheelPrize = nil
        showWheelReward(prize)
        audio.effect("victory", enabled: progress.enabled(.effects), volume: progress.effectsVolume)
    }

    func showCompanionPreview(_ companion: Companion) {
        menuKind = "companion-preview"
        let area = previewReturnMenu == "courtyard-welcome" ? courtyardWelcomeArea ?? mapArea : mapArea
        let overlay = makeMenu(background: LevelCatalog.areas[area].background)
        let card = panel(width: 344, height: 560, point: CGPoint(x: 195, y: 455), parent: overlay)
        card.name = "companion-preview-card"
        label(companion.name, size: 28, point: CGPoint(x: 195, y: 682), parent: overlay)
        label(companion.kind == .animal ? "Animal helper • loads bubbles" : "Guide • aims the cannon", size: 15, point: CGPoint(x: 195, y: 648), parent: overlay)
        let portrait = SKSpriteNode(texture: companionTexture(companion, frame: 0), size: CGSize(width: 210, height: 210))
        portrait.name = "companion-preview-portrait"; portrait.position = CGPoint(x: 195, y: 513); overlay.addChild(portrait)
        label(progress.unlockLevelProgress(companion), size: 19, point: CGPoint(x: 195, y: 361), parent: overlay)
        if let requirement = progress.unlockQuestProgress(companion) {
            label(requirement, size: 15, point: CGPoint(x: 195, y: 328), parent: overlay)
            if let words = overlay.children.last as? SKLabelNode { fitLabel(words, width: 302) }
        }
        label(progress.unlocked(companion) ? "Choose in Collection under My team" : companion.unlockDescription, size: 14, point: CGPoint(x: 195, y: 273), parent: overlay)
        if let words = overlay.children.last as? SKLabelNode { fitLabel(words, width: 302) }
        menuButton("Back", name: "preview-back", point: CGPoint(x: 195, y: 131), parent: overlay, height: 48)
    }

    internal func dismissCelebrationEffects() {
        for name in ["victory-confetti", "rescue-flight", "last-lantern-flight", "area-celebration", "reward-delivery"] { gameRoot.enumerateChildNodes(withName: "//" + name) { node, _ in node.removeFromParent() } }
        if let window = gameRoot.childNode(withName: "//rescue-window") {
            window.removeAllActions(); window.alpha = 1
        }
        levelMenu?.enumerateChildNodes(withName: "//unlock-confetti") { node, _ in node.removeFromParent() }
        levelMenu?.enumerateChildNodes(withName: "//reward-delivery") { node, _ in node.removeFromParent() }
        gameRoot.enumerateChildNodes(withName: "//result-star-*") { node, _ in node.removeAllActions(); node.setScale(1) }
        for parent in [gameRoot, levelMenu].compactMap({ $0 }) {
            parent.enumerateChildNodes(withName: "//festival-light-on") { light, _ in
                for lamp in light.children where lamp.action(forKey: "light-lantern") != nil {
                    lamp.removeAction(forKey: "light-lantern")
                    lamp.setScale(1)
                }
            }
        }
    }

    func showBuddyWelcome(_ buddy: Companion) {
        welcomedCompanion = buddy
        menuKind = "buddy-welcome"
        let overlay = makeMenu(background: LevelCatalog.areas[level / LevelCatalog.levelsPerArea].background)
        panel(width: 342, height: 74, point: CGPoint(x: 195, y: 729), parent: overlay)
        label(buddy.kind == .human ? "New guide unlocked!" : "New animal helper!", size: 25, point: CGPoint(x: 195, y: 727), parent: overlay)
        if !UIAccessibility.isReduceMotionEnabled && !ProcessInfo.processInfo.isLowPowerModeEnabled {
            for index in 0..<16 {
                let piece = SKShapeNode(rectOf: CGSize(width: 5, height: 8))
                piece.fillColor = palette[index % palette.count]; piece.strokeColor = .clear
                piece.position = CGPoint(x: 30 + CGFloat(index) * 22, y: 805)
                piece.name = "unlock-confetti"; overlay.addChild(piece)
                piece.run(.sequence([.group([.moveBy(x: index % 2 == 0 ? 20 : -20, y: -450, duration: 2), .rotate(byAngle: .pi * 2, duration: 2), .fadeOut(withDuration: 2)]), .removeFromParent()]))
            }
        }
        let portrait = SKSpriteNode(texture: companionTexture(buddy, frame: 0), size: CGSize(width: 280, height: 280))
        portrait.position = CGPoint(x: 195, y: 549); overlay.addChild(portrait)
        panel(width: 342, height: 147, point: CGPoint(x: 195, y: 351), parent: overlay)
        label(buddy.name, size: 28, point: CGPoint(x: 195, y: 389), parent: overlay)
        paragraph(buddy.kind == .human ? "Your guide aims the cannon. Add \(buddy.name) to your team for the next puzzle!" : "Your animal helper loads bubbles into the cannon. Add \(buddy.name) to your team for the next puzzle!", y: 341, parent: overlay)
        menuButton("Add to team", name: "buddy-choose", point: CGPoint(x: 195, y: 201), parent: overlay, height: 52)
        menuButton("Maybe later", name: "buddy-later", point: CGPoint(x: 195, y: 128), parent: overlay, height: 48)
    }

    internal func showWheelReward(_ prize: FestivalPrize) {
        menuKind = "wheel-reward"
        let overlay = makeMenu(background: LevelCatalog.areas[mapArea].background)
        panel(width: 342, height: 420, point: CGPoint(x: 195, y: 472), parent: overlay)
        label(prize.category, size: 27, point: CGPoint(x: 195, y: 640), parent: overlay)
        let icon: SKNode = prize == .rainbow ? shotNode(.rainbow) : prize == .bomb ? shotNode(.bomb) : questIcon(prize.symbol, size: 72, color: .systemYellow)
        icon.setScale(prize == .rainbow || prize == .bomb ? 2 : 1)
        icon.position = CGPoint(x: 195, y: 548); overlay.addChild(icon)
        let rewardName = SKLabelNode(fontNamed: "AvenirNext-Bold")
        rewardName.name = "wheel-reward-quantity"; rewardName.text = prize.title + " ×1"
        rewardName.fontSize = 25; rewardName.position = CGPoint(x: 195, y: 470)
        fitLabel(rewardName, width: 304); overlay.addChild(rewardName)
        let medallion = SKShapeNode(circleOfRadius: 55)
        medallion.name = "reward-medallion"; medallion.position = CGPoint(x: 195, y: 548)
        medallion.zPosition = 0.1; icon.zPosition = 0.2; medallion.fillColor = FestivalStyle.cream
        FestivalStyle.finish(medallion, as: .reward); overlay.addChild(medallion)
        deliverRewardArtwork(icon, on: overlay, to: CGPoint(x: 195, y: 299))
        let message: String
        switch prize {
        case .rainbow, .bomb:
            message = prize == .rainbow
                ? "Pops the largest nearby color group. Your free Rainbow goes first."
                : "Clears nearby bubbles. Your free Bomb goes first."
        case .lanternColors:
            message = "Open Garden in Collection and place the bunting in a spot to hang it at the festival."
        default:
            message = "Your guide and animal helper now wear this pin. Change it in My team."
        }
        paragraph(message, y: 392, parent: overlay)
        let destination = prize == .rainbow || prize == .bomb ? boosterSupply :
            (prize == .lanternColors ? "Collection › Garden" : "Collection › My team › Pins")
        menuText(destination, at: CGPoint(x: 195, y: 299), size: 15, width: 306, color: .white, in: overlay)
        let anotherSpin = progress.adventure.availableSpins > 0
        menuButton(anotherSpin ? "Back to the wheel" : "Back to festival", name: anotherSpin ? "wheel-return" : "quest-back", point: CGPoint(x: 195, y: 115), parent: overlay, height: 48)
    }

    private var puzzleTitle: String {
        if dailyPuzzle != nil { return "Daily puzzle" }
        return challengeMode ? "Challenge • Level \(level + 1)" : "Level \(level + 1)"
    }

    internal func showGameMenu() {
        menuKind = "game-menu"; returnMenu = "game"
        let overlay = makeMenu(background: activeLevel.background)
        panel(width: 330, height: 430, point: CGPoint(x: 195, y: 440), parent: overlay)
        label("Paused", size: 28, point: CGPoint(x: 195, y: 600), parent: overlay)
        let goalProgress = objectiveProgress
        let goalRow = SKShapeNode(rectOf: CGSize(width: 294, height: 44), cornerRadius: 4)
        goalRow.name = "pause-objective"; goalRow.position = CGPoint(x: 195, y: 548)
        goalRow.fillColor = .clear; goalRow.strokeColor = .clear; overlay.addChild(goalRow)
        goalRow.userData = ["isControl": true] as NSMutableDictionary
        goalRow.isAccessibilityElement = true
        goalRow.accessibilityLabel = puzzleTitle + ", " + goalProgress
        goalRow.accessibilityHint = "Opens puzzle instructions"
        goalRow.accessibilityTraits = .button
        for (text, name, size, y) in [(puzzleTitle, "pause-puzzle-title", CGFloat(14), CGFloat(11)),
                                      (goalProgress, "pause-objective-text", CGFloat(17), CGFloat(-10))] {
            let line = SKLabelNode(fontNamed: "AvenirNext-Bold")
            line.name = name
            line.text = text
            line.fontSize = size
            line.horizontalAlignmentMode = .left
            line.verticalAlignmentMode = .center
            line.position = CGPoint(x: -134, y: y)
            fitLabel(line, width: 250)
            goalRow.addChild(line)
        }
        let info = questIcon("info.circle", size: 22, color: .white)
        info.position = CGPoint(x: 134, y: 0); goalRow.addChild(info)
        menuButton("Resume puzzle", name: "game-resume", point: CGPoint(x: 195, y: 464), parent: overlay, width: 284, height: 56)
        menuButton(progress.soundMuted ? "Unmute" : "Mute all", name: "quick-sound", point: CGPoint(x: 120, y: 379), parent: overlay, width: 134, height: 48)
        menuButton("Settings", name: "settings", point: CGPoint(x: 270, y: 379), parent: overlay, width: 134, height: 48)
        menuButton(dailyPuzzle == nil ? "Back to levels" : "Back to festival", name: "game-map", point: CGPoint(x: 195, y: 285), parent: overlay, width: 284, height: 48)
    }

    func showRetryPrompt() {
        menuKind = "retry-prompt"; returnMenu = "game"
        let overlay = makeMenu(background: activeLevel.background)
        panel(width: 340, height: 260, point: CGPoint(x: 195, y: 434), parent: overlay)
        label("Restart this puzzle?", size: 24, point: CGPoint(x: 195, y: 515), parent: overlay)
        let detail = dailyPuzzle != nil ? "Daily puzzles have free retries. Restart with the same layout and bubble sequence." : attemptCounted ? "This try is already used. Your first shot after restarting uses another try." : "Your first shot uses one try. Each level has five tries. One returns every five minutes."
        let explanation = paragraph(detail, y: 456, parent: overlay)
        explanation.fontSize = 15
        menuButton("Restart", name: "retry-confirm", point: CGPoint(x: 195, y: 392), parent: overlay, height: 44)
        menuButton("Keep playing", name: "retry-cancel", point: CGPoint(x: 195, y: 334), parent: overlay, height: 44)
    }

    func showControlHelp(_ control: String) {
        gameRoot.childNode(withName: "control-tip")?.removeFromParent()
        gameRoot.childNode(withName: "puzzle-coach")?.removeFromParent()
        let tip = panel(width: 320, height: 46, point: CGPoint(x: 195, y: 298), parent: gameRoot)
        tip.name = "control-tip"; tip.zPosition = 25
        let text = SKLabelNode(fontNamed: "AvenirNext-Medium")
        if control == "rainbow" {
            text.text = "Rainbow pops the largest neighboring color group."
        } else {
            text.text = progress.enabled(.guide) ? "Bomb pops nearby bubbles. Aim to preview its reach." : "Bomb pops bubbles near where it lands."
        }
        text.fontSize = 15; text.numberOfLines = 2; text.preferredMaxLayoutWidth = 296
        text.verticalAlignmentMode = .center; text.horizontalAlignmentMode = .center
        tip.isAccessibilityElement = true; tip.accessibilityLabel = text.text
        tip.addChild(text)
        if UIAccessibility.isVoiceOverRunning { UIAccessibility.post(notification: .announcement, argument: text.text) }
        tip.run(.sequence([.wait(forDuration: 3), .fadeOut(withDuration: 0.3), .removeFromParent()]))
    }

    func showPracticeHint() {
        for node in guide.children where node.name == "practice-match" { node.removeFromParent() }
        guard hasStartedPuzzle, !finished, levelMenu == nil, !challengeMode, level == 0,
              armed == nil, projectile == nil, !aiming, progress.enabled(.guide),
              !progress.practiceDone, progress.stars(0) == 0 else { return }
        var best: (Int, Set<Cell>)?
        for angle in stride(from: -1.2, through: 1.2, by: 0.08) {
            guard let landing = BubbleGeometry.flight(angle: angle, board: board, ceilingOffset: ceilingOffset).landing else { continue }
            var preview = board
            let result = preview.place(currentColor, at: landing)
            if best == nil || result.matched.count > best!.0 { best = (result.matched.count, result.matched) }
        }
        for cell in best?.1 ?? [] where board.bubbles[cell] != nil {
            let glow = SKShapeNode(circleOfRadius: 24)
            glow.name = "practice-match"
            glow.position = point(cell); glow.strokeColor = .systemYellow; glow.lineWidth = 3; glow.fillColor = .clear
            guide.addChild(glow)
            if !FestivalStyle.quiet { glow.run(.repeatForever(.sequence([.fadeAlpha(to: 0.45, duration: 0.6), .fadeAlpha(to: 1, duration: 0.6)]))) }
        }
    }

    func showSpecialHelp(_ kind: SpecialBubble) {
        specialToLearn = kind; menuKind = "special-help"
        let overlay = makeMenu(background: activeLevel.background)
        panel(width: 342, height: 360, point: CGPoint(x: 195, y: 434), parent: overlay)
        label("A new festival bubble", size: 25, point: CGPoint(x: 195, y: 568), parent: overlay)
        let color = board.specials.first(where: { $0.value == kind }).flatMap { board.bubbles[$0.key] } ?? currentColor
        let sample = bubble(color, special: kind); sample.setScale(2); sample.position = CGPoint(x: 195, y: 496); overlay.addChild(sample)
        paragraph(kind.explanation, y: 400, parent: overlay)
        menuButton("Let's try it", name: "special-ready", point: CGPoint(x: 195, y: 310), parent: overlay, height: 44)
    }

    private var savedAreaChallenge: GameCheckpoint? {
        guard let saved = progress.checkpoint, saved.challenge == true,
              saved.level == questArea * LevelCatalog.levelsPerArea else { return nil }
        return saved
    }

    func showChallenge() {
        guard (questArea * LevelCatalog.levelsPerArea..<questArea * LevelCatalog.levelsPerArea + LevelCatalog.levelsPerArea).allSatisfy({ progress.stars($0) > 0 }) else { return }
        menuKind = "challenge"
        let overlay = makeMenu(background: LevelCatalog.areas[questArea].background)
        panel(width: 342, height: 62, point: CGPoint(x: 195, y: 723), parent: overlay)
        label("Ribbon challenge", size: 25, point: CGPoint(x: 195, y: 720), parent: overlay)
        panel(width: 342, height: 300, point: CGPoint(x: 195, y: 470), parent: overlay)
        let openingLevel = LevelCatalog.level(questArea * LevelCatalog.levelsPerArea)
        let saved = savedAreaChallenge
        let budget = openingLevel.shotLimit(challenge: true, restoring: saved)
        let goal = PuzzleRating.fiveStarHint(budget: budget)
        paragraph("Replay level \(openingLevel.number) with fewer shots and no boosters. \(goal)", y: 510, parent: overlay)
        label(progress.challengeWon(questArea) ? "Challenge ribbon earned ✓" : "Earn a ribbon with 5 stars", size: 17, point: CGPoint(x: 195, y: 375), parent: overlay)
        menuButton(saved == nil ? "Try the challenge" : "Resume challenge", name: "challenge-play", point: CGPoint(x: 195, y: 248), parent: overlay)
        menuButton("Back to replay goals", name: "challenge-back", point: CGPoint(x: 195, y: 160), parent: overlay, height: 44)
    }

    func saveCheckpoint(writeSnapshot: Bool = true) {
        // A menu already saved the board on entry. Browsing must not overwrite a newer checkpoint.
        guard levelMenu == nil, generatedLevel?.index == level, playingChallenge == challengeMode, playingDailyKey == dailyPuzzle?.day else { return }
        // Finish an already committed shot before pausing or leaving the puzzle.
        if let shot = projectile, let flight = pendingFlight {
            shot.removeAllActions()
            settle(shot, landing: flight.landing, kind: flight.kind)
        }
        guard hasStartedPuzzle, !finished, projectile == nil, !board.bubbles.isEmpty, !ProcessInfo.processInfo.arguments.contains(where: { $0.hasSuffix("-preview") }) else { return }
        let checkpoint = GameCheckpoint(level: level, board: board, shots: shots, score: score,
                                     current: currentColor, next: nextColor, bag: colorBag,
                                     rainbow: rainbowLeft, bomb: bombLeft, play: questPlay, challenge: challengeMode,
                                     freeRainbow: freeRainbow, freeBomb: freeBomb, ceilingOffset: ceilingOffset, shotsFired: shotsFired, pressureSeed: pressureSeed, layoutSeed: layoutSeed, goal: puzzleGoal, bankMatches: bankMatches, boosterShots: boosterShots, balanceVersion: pressureBalanceVersion, shotBudget: attemptShotBudget, tryStarted: attemptCounted, timedCeilingElapsed: timedPressure.elapsed, timedCeilingDrops: timedPressure.drops)
        if let dailyPuzzle { progress.activities.save(checkpoint, for: dailyPuzzle) }
        else { progress.save(checkpoint) }
        if writeSnapshot { profiles.persistActive() }
    }

    func specialBubble(_ kind: SpecialBubble) -> SKNode {
        let xs: [CGFloat] = [94, 774, 1456]
        let rectangle = CGRect(x: xs[kind.artIndex] / 2172, y: 64.0 / 724,
                               width: 620.0 / 2172, height: 620.0 / 724)
        let texture = SKTexture(rect: rectangle, in: SKTexture(imageNamed: "festival-special-bubbles"))
        let sprite = SKSpriteNode(texture: texture, size: CGSize(width: 42, height: 42))
        let rim = SKShapeNode(circleOfRadius: CGFloat(BubbleGeometry.radius))
        rim.name = "bubble-rim"; rim.strokeColor = .white; rim.lineWidth = 1.5; rim.fillColor = .clear
        sprite.addChild(rim)
        return sprite
    }

    func addQuestMarker() {
        guard !challengeMode else { return }
        let quests = progress.adventure.placeQuestMarkers(level: level, board: board, goal: puzzleGoal, play: &questPlay)
        for quest in quests {
            guard let cell = questPlay.markers?[quest.id], let bubble = nodes[cell] else { continue }
            let marker = SKShapeNode(circleOfRadius: 8)
            marker.name = "quest-badge-" + quest.id
            marker.fillColor = FestivalStyle.ink; marker.strokeColor = FestivalStyle.cream; marker.lineWidth = 1
            marker.addChild(questIcon(quest.artifact(step: progress.adventure.count(quest)), size: 11, color: .white))
            marker.position = CGPoint(x: 10, y: -10); marker.zPosition = 1; bubble.addChild(marker)
        }
    }

    func applyCompanionPins() {
        for index in 0..<2 {
            guard let sprite = gameRoot.childNode(withName: "companion-\(index)") else { continue }
            sprite.childNode(withName: "prize-pin")?.removeFromParent()
            if let prize = progress.adventure.equippedPin {
                let pin = questIcon(prize.symbol, size: 13, color: .systemYellow)
                pin.name = "prize-pin"; pin.position = CGPoint(x: index == 0 ? 13 : -10, y: index == 0 ? 56 : 65)
                sprite.addChild(pin)
            }
        }
    }

    func updateControlLayout() {
        var pause = GameplayHUDLayout.settingsCenter
        if progress.enabled(.leftHand) { pause.x = size.width - pause.x }
        gameRoot.childNode(withName: "game-menu")?.position = pause
        gameRoot.childNode(withName: "shots-counter")?.position = CGPoint(x: 195, y: 126)
        gameRoot.childNode(withName: "quest-objective")?.position = GameplayHUDLayout.goalCenter
        let boosterNames = ["rainbow", "bomb"]
        let leftHanded = progress.enabled(.leftHand)
        // Anchor the last slot at the right edge; each additional slot grows leftward.
        for (index, name) in boosterNames.enumerated() {
            let x = CGFloat(330 - (boosterNames.count - 1 - index) * 67)
            gameRoot.childNode(withName: name)?.position = CGPoint(x: leftHanded ? size.width - x : x, y: 76)
        }
        gameRoot.childNode(withName: "booster-tray")?.position.x = leftHanded ? 93.5 : 296.5
        gameRoot.childNode(withName: "control-dock")?.position.x = 195
        let quiet = FestivalStyle.quiet
        updateMotionPreference(quiet: quiet)
        let animating = levelMenu == nil || (menuKind == "wheel" && wheelSpinning && !quiet)
        view?.preferredFramesPerSecond = animating && !ProcessInfo.processInfo.isLowPowerModeEnabled ? 60 : 30
        let contrast = progress.enabled(.contrast) || UIAccessibility.isDarkerSystemColorsEnabled
        for node in Array(nodes.values) + [loaded, nextNode].compactMap({ $0 }) {
            let rim = node.childNode(withName: "bubble-rim") as? SKShapeNode
            rim?.strokeColor = UIColor.white.withAlphaComponent(contrast ? 1 : 0.5)
            rim?.lineWidth = contrast ? 2 : 1
        }
    }

    internal func updateMotionPreference(quiet: Bool) {
        scenery.isHidden = quiet || progress.enabled(.contrast) || UIAccessibility.isDarkerSystemColorsEnabled
        scenery.isPaused = scenery.isHidden || aiming
        updateCompanionMotion(quiet: quiet)
        let enteringQuietMode = quiet && !wasQuiet
        wasQuiet = quiet
        guard enteringQuietMode else { return }

        finishSwap()
        childNode(withName: "outgoing-menu")?.removeFromParent()
        for node in [gameRoot, levelMenu, gameRoot.childNode(withName: "result")].compactMap({ $0 }) {
            node.removeAction(forKey: "interface-reveal")
            node.alpha = 1
        }
        dismissCelebrationEffects()
        if ceilingMoving {
            gameRoot.removeAction(forKey: "ceiling-move")
            positionCeiling(animated: false)
            ceilingMoving = false
        }
        for hint in guide.children where hint.name == "practice-match" {
            hint.removeAllActions(); hint.alpha = 1
        }
        clearShotEffects()
        playfield.enumerateChildNodes(withName: "retiring-bubble") { node, _ in node.removeFromParent() }
        // Finish only the artwork. Never launch another shot, replace a color or redraw a prize.
        if loadingBubble, let loaded {
            loaded.removeAction(forKey: "buddy-toss")
            finishHandoff(loaded)
        }
        if let target = handwheelTarget {
            gameRoot.childNode(withName: "handwheel")?.zRotation = target
            handwheelTarget = nil
        }
        if let cannon = gameRoot.childNode(withName: "cannon") {
            cannon.removeAction(forKey: "cannon-recoil")
            cannon.position = origin
        }
        if wheelSpinning {
            levelMenu?.childNode(withName: "prize-wheel")?.removeAction(forKey: "prize-spin")
            finishWheelSpin()
        }
    }

    private func acknowledgeHelper(victory: Bool) {
        guard let guide = gameRoot.childNode(withName: "companion-1") else { return }
        let nod = SKAction.rotate(toAngle: victory ? 0.085 : 0.05, duration: 0.12)
        let rest = SKAction.rotate(toAngle: 0, duration: 0.20)
        nod.timingMode = .easeInEaseOut; rest.timingMode = .easeInEaseOut
        guide.run(.sequence([.wait(forDuration: 0.14), nod, rest]), withKey: "guide-nod")
    }

    private func animateHelper(_ animal: SKNode, celebration: BuddyPersonality.Celebration?) {
        guard animal.action(forKey: "helper-cheer") == nil else { return }
        func easedPair(_ lift: SKAction, _ land: SKAction) -> SKAction {
            lift.timingMode = .easeInEaseOut
            land.timingMode = .easeInEaseOut
            return .sequence([lift, land])
        }
        func hop(_ amount: CGFloat) -> SKAction {
            easedPair(.moveBy(x: 0, y: amount, duration: 0.12), .moveBy(x: 0, y: -amount, duration: 0.12))
        }
        func tilt(_ angle: CGFloat) -> SKAction {
            easedPair(.rotate(byAngle: angle, duration: 0.12), .rotate(byAngle: -angle, duration: 0.12))
        }
        let cheer: SKAction
        switch celebration {
        case .wag: cheer = .sequence([tilt(-0.065), tilt(0.065)])
        case .perkUp: cheer = .group([hop(6), tilt(-0.10)])
        case .doubleHop: cheer = .sequence([hop(11), hop(6)])
        case .splash: cheer = .sequence([.group([hop(9), tilt(0.08)]), tilt(-0.04)])
        case nil: cheer = hop(7)
        }
        animal.run(cheer, withKey: "helper-cheer")
    }

    private func breathe(_ character: SKNode, height: CGFloat, duration: TimeInterval) {
        let inhale = SKAction.scaleY(to: height, duration: duration)
        let exhale = SKAction.scaleY(to: 1, duration: duration)
        inhale.timingMode = .easeInEaseOut; exhale.timingMode = .easeInEaseOut
        character.run(.repeatForever(.sequence([inhale, exhale])), withKey: "breathing")
    }

    internal func updateCompanionMotion(quiet: Bool) {
        if quiet, let animal = gameRoot.childNode(withName: "companion-0") as? SKSpriteNode {
            animal.removeAllActions(); animal.position.y = 134; animal.setScale(1); animal.zRotation = 0
            animal.texture = companionTexture(progress.selected(.animal), frame: 0)
        } else if !quiet, let animal = gameRoot.childNode(withName: "companion-0"), animal.action(forKey: "breathing") == nil {
            breathe(animal, height: 1.012, duration: 1.65)
        }
        if let animal = gameRoot.childNode(withName: "companion-0") as? SKSpriteNode {
            animal.removeAction(forKey: "idle-expression")
            // A pause may have interrupted a blink before its restore frame.
            if animal.action(forKey: "loading") == nil {
                animal.texture = companionTexture(progress.selected(.animal), frame: 0)
            }
            if !quiet {
                animal.run(.repeatForever(.sequence([
                    .wait(forDuration: 6.5, withRange: 2),
                    .run { [weak self, weak animal] in
                        guard let self, !self.aiming, !self.finished, animal?.action(forKey: "helper-cheer") == nil,
                              animal?.action(forKey: "loading") == nil else { return }
                        animal?.texture = self.idleExpressionTexture(self.progress.selected(.animal))
                    },
                    .wait(forDuration: 0.22),
                    .run { [weak self, weak animal] in
                        guard let self, animal?.action(forKey: "loading") == nil else { return }
                        animal?.texture = self.companionTexture(self.progress.selected(.animal), frame: 0)
                    }
                ])), withKey: "idle-expression")
            }
        }
        updateOperatorAppearance(quietMotion: quiet)
    }

    private func addTeamPin(to sprite: SKSpriteNode, animal: Bool) {
        guard let pin = progress.adventure.equippedPin else { return }
        let badge = SKShapeNode(circleOfRadius: 11)
        badge.name = "team-pin"
        badge.fillColor = FestivalStyle.ink; badge.strokeColor = FestivalStyle.selection
        badge.addChild(questIcon(pin.symbol, size: 14, color: FestivalStyle.selection))
        badge.setScale(1 / max(0.001, sprite.xScale))
        badge.position = CGPoint(x: sprite.size.width * (animal ? 0.09 : -0.08),
                                 y: sprite.size.height * (animal ? 0.41 : 0.47))
        sprite.addChild(badge)
    }

    func showAccessories() {
        menuKind = "accessories"
        let overlay = makeMenu(background: "festival-courtyard")
        panel(width: 342, height: 628, point: CGPoint(x: 195, y: 450), parent: overlay)
        menuText("Team pins", at: CGPoint(x: 195, y: 724), size: 28, width: 304, color: .white, in: overlay)
        menuText("Pins change how your team looks.", at: CGPoint(x: 195, y: 685), size: 16, width: 300, color: .white, in: overlay)
        for kind in [Companion.Kind.animal, .human] {
            let pet = kind == .animal
            let sprite = SKSpriteNode(texture: companionTexture(progress.selected(kind), frame: 0))
            sprite.anchorPoint = CGPoint(x: 0.5, y: 0)
            sprite.setScale(min(136 / max(1, sprite.size.width), (pet ? 136 : 170) / max(1, sprite.size.height)))
            sprite.position = CGPoint(x: pet ? 115 : 275, y: 480)
            overlay.addChild(sprite)
            addTeamPin(to: sprite, animal: pet)
        }
        let equipped = progress.adventure.equippedPin
        let options: [FestivalPrize?] = [nil] + progress.adventure.unlockedPins.map { Optional($0) }
        for (index, pin) in options.enumerated() {
            let selected = pin == equipped
            let title = pin?.title ?? "No pin"
            let item = menuSurface("pin-" + (pin?.rawValue ?? "none"), title, at: CGPoint(x: 195, y: 431 - CGFloat(index) * 63),
                                   width: 290, height: 52, in: overlay)
            finishControl(item, color: selected ? FestivalStyle.jade : FestivalStyle.slate, selected: selected)
            item.accessibilityTraits = selected ? [.button, .selected] : .button
            let icon = questIcon(pin?.symbol ?? "minus", size: 22, color: FestivalStyle.selection)
            icon.position.x = -116; item.addChild(icon)
            menuText(title, at: .zero, size: 18, width: 184, color: .white, in: item)
            if selected {
                let check = questIcon("checkmark", size: 18, bold: true)
                check.position.x = 116; item.addChild(check)
            }
        }
        if options.count < 4 {
            let text = paragraph("Find more pins on the prize wheel or by helping Hana find her missing toy.", y: 209, parent: overlay, width: 278)
            text.fontSize = 15
        }
        menuButton("Back to my team", name: "accessory-back", point: CGPoint(x: 195, y: 90), parent: overlay, height: 48)
    }

    // Size each pose from its own atlas cell. The rows have different heights
    // for ears and hair, so a fixed square stretches some of the characters.
    private func companionSize(_ friend: Companion) -> CGSize {
        let source = companionTexture(friend, frame: 0).size()
        let limit: CGFloat = friend.kind == .animal ? 106 : 132
        let scale = limit / max(1, source.width, source.height)
        return CGSize(width: source.width * scale, height: source.height * scale)
    }

    func companionTexture(_ friend: Companion, frame: Int, glance: Bool = false) -> SKTexture {
        let frame = min(3, max(0, frame))
        let key = "\(friend.id):\(frame):\(glance)"
        if let cached = companionTextures[key] { return cached }
        let texture = makeCompanionTexture(friend, frame: frame, glance: glance)
        companionTextures[key] = texture
        return texture
    }

    func makeCompanionTexture(_ friend: Companion, frame: Int, glance: Bool) -> SKTexture {
        if friend.kind == .animal && friend.atlasIndex >= 12 {
            let row = friend.atlasIndex - 12
            let columns: [CGFloat] = [0, 362, 736, 1086, 1448]
            let column = min(3, max(0, frame))
            let rowSplits: [CGFloat] = [394, 398, 394, 398]
            let boundaries: [CGFloat] = [0, rowSplits[column], 755, 1086]
            return SKTexture(rect: CGRect(x: columns[column] / 1448,
                                          y: (1086 - boundaries[row + 1]) / 1086,
                                          width: (columns[column + 1] - columns[column]) / 1448,
                                          height: (boundaries[row + 1] - boundaries[row]) / 1086),
                             in: SKTexture(imageNamed: "festival-summer-buddy-motion"))
        }
        if friend.atlasIndex >= 6 {
            let boundaries: [CGFloat] = [0, 260, 516, 770, 1028, 1287, 1536]
            let row = friend.atlasIndex - 6
            return SKTexture(rect: CGRect(x: CGFloat(frame) / 4, y: (1536 - boundaries[row + 1]) / 1536,
                                          width: 0.25, height: (boundaries[row + 1] - boundaries[row]) / 1536),
                             in: SKTexture(imageNamed: "festival-new-human-motion"))
        }
        // The painted atlas uses different row heights for ears and human hairstyles.
        let boundaries: [CGFloat] = [0, 245, 481, 713, 976, 1254, 1536]
        let top = boundaries[friend.atlasIndex]
        let bottom = boundaries[friend.atlasIndex + 1]
        return SKTexture(rect: CGRect(x: CGFloat(frame) / 4, y: (1536 - bottom) / 1536,
                                      width: 0.25, height: (bottom - top) / 1536),
                         in: SKTexture(imageNamed: glance ? "festival-companion-glance" : "festival-companion-motion"))
    }

    internal func animateCompanion(_ kind: Companion.Kind, frames: [Int], repeating: Bool = false) {
        let index = kind == .animal ? 0 : 1
        guard let sprite = gameRoot.childNode(withName: "companion-\(index)") as? SKSpriteNode else { return }
        let key = kind == .animal ? "loading" : "operating"
        guard !UIAccessibility.isReduceMotionEnabled && !ProcessInfo.processInfo.isLowPowerModeEnabled else {
            sprite.removeAction(forKey: key)
            sprite.removeAction(forKey: "expression")
            sprite.texture = companionTexture(progress.selected(kind), frame: 0); return
        }
        if frames == [1, 2], sprite.action(forKey: key) != nil { return }
        sprite.removeAction(forKey: key)
        let friend = progress.selected(kind)
        let loading = kind == .animal && loadingBubble
        let frameTime = loading ? FestivalMotion.tossDuration / Double(max(1, frames.count)) : 0.16
        let textures = frames.map { companionTexture(friend, frame: $0, glance: kind == .human && frames == [1, 2]) }
        let animation = SKAction.animate(with: textures, timePerFrame: frameTime, resize: false, restore: false)
        // Returning to the base pose explicitly avoids restoring an interrupted blink or glance.
        let rest = SKAction.setTexture(companionTexture(friend, frame: 0))
        sprite.run(repeating ? .repeatForever(animation) : .sequence([animation, rest]), withKey: key)
    }

    func updateMachineStyle() {
        guard let cannon = gameRoot.childNode(withName: "cannon") as? SKShapeNode else { return }
        let colors: [UIColor] = [
            UIColor(red: 0.62, green: 0.16, blue: 0.13, alpha: 1),
            UIColor(red: 0.18, green: 0.38, blue: 0.30, alpha: 1),
            UIColor(red: 0.63, green: 0.30, blue: 0.13, alpha: 1),
            UIColor(red: 0.18, green: 0.30, blue: 0.48, alpha: 1),
            UIColor(red: 0.39, green: 0.23, blue: 0.43, alpha: 1)
        ]
        let brass = UIColor(red: 0.93, green: 0.73, blue: 0.38, alpha: 1)
        let lacquer = colors[(level / LevelCatalog.levelsPerArea) % colors.count]
        counterLacquer = lacquer
        // Keep the counter in the fixed lower housing, independent of barrel aiming/recoil.
        if let housing = gameRoot.childNode(withName: "shots-counter") as? SKShapeNode {
            housing.fillColor = lacquer; FestivalStyle.finish(housing, as: .lacquer)
        }
        cannon.fillColor = UIColor(red: 0.70, green: 0.91, blue: 0.96, alpha: 0.14)
        cannon.strokeColor = brass
        cannon.removeAllChildren()
        // The bubble sits behind a faint glass wall; the framing stays outside its symbol.
        let glass = SKShapeNode(); glass.path = cannon.path
        glass.name = "cannon-glass"; glass.zPosition = 2
        glass.fillColor = UIColor(red: 0.78, green: 0.95, blue: 1, alpha: 0.10)
        glass.strokeColor = UIColor.white.withAlphaComponent(0.32); glass.lineWidth = 1
        cannon.addChild(glass)
        let shine = SKShapeNode(rectOf: CGSize(width: 3, height: 47), cornerRadius: 1.5)
        shine.position = CGPoint(x: -22, y: 3); shine.zPosition = 3
        shine.fillColor = UIColor.white.withAlphaComponent(0.40)
        shine.strokeColor = .clear; cannon.addChild(shine)
        let base = SKShapeNode(rectOf: CGSize(width: 42, height: 15), cornerRadius: 3)
        base.position.y = -30; base.fillColor = lacquer; base.strokeColor = brass
        FestivalStyle.finish(base, as: .lacquer)
        cannon.addChild(base)
        let crest = questIcon("sun.max.fill", size: 10, color: FestivalStyle.cream)
        crest.position.y = -30; crest.zPosition = 1; cannon.addChild(crest)
        for y in [CGFloat(-37), -22] {
            let band = SKShapeNode(rectOf: CGSize(width: y == -37 ? 41 : 45, height: 6), cornerRadius: 2)
            band.name = "barrel-band"; band.position.y = y
            band.fillColor = brass; band.strokeColor = UIColor(red: 0.47, green: 0.30, blue: 0.12, alpha: 1)
            FestivalStyle.finish(band, as: .brass)
            cannon.addChild(band)
        }
        let muzzle = SKShapeNode(ellipseOf: CGSize(width: 60, height: 13))
        muzzle.name = "fireworks-muzzle"; muzzle.position.y = 30
        muzzle.fillColor = UIColor(red: 0.70, green: 0.91, blue: 0.96, alpha: 0.12)
        muzzle.strokeColor = brass; muzzle.lineWidth = 4; cannon.addChild(muzzle)
        let fusePath = CGMutablePath()
        fusePath.move(to: CGPoint(x: -20, y: -28))
        fusePath.addCurve(to: CGPoint(x: -35, y: -17), control1: CGPoint(x: -40, y: -33), control2: CGPoint(x: -42, y: -24))
        let fuse = SKShapeNode(path: fusePath)
        fuse.name = "festival-fuse"; fuse.strokeColor = UIColor(red: 0.89, green: 0.80, blue: 0.58, alpha: 1)
        fuse.lineWidth = 3; cannon.addChild(fuse)
        gameRoot.childNode(withName: "machine-trim")?.removeFromParent()
        let stand = SKNode(); stand.name = "machine-trim"; stand.zPosition = -0.1
        gameRoot.addChild(stand)
        let neck = SKShapeNode(rectOf: CGSize(width: 62, height: 14), cornerRadius: 3)
        neck.name = "cannon-housing-neck"; neck.position = CGPoint(x: 195, y: 149)
        neck.fillColor = lacquer; neck.strokeColor = brass; neck.lineWidth = 2
        FestivalStyle.finish(neck, as: .lacquer)
        stand.addChild(neck)
        for x in [CGFloat(167), 223] {
            let foot = SKShapeNode(rectOf: CGSize(width: 13, height: 27), cornerRadius: 3)
            foot.position = CGPoint(x: x, y: 147); foot.fillColor = UIColor(red: 0.39, green: 0.23, blue: 0.13, alpha: 1)
            FestivalStyle.finish(foot, as: .wood); stand.addChild(foot)
        }
        let cradle = SKShapeNode(rectOf: CGSize(width: 78, height: 11), cornerRadius: 4)
        cradle.position = CGPoint(x: 195, y: 139); cradle.fillColor = .brown; cradle.strokeColor = brass
        FestivalStyle.finish(cradle, as: .wood); stand.addChild(cradle)
    }

    internal func idleExpressionTexture(_ friend: Companion) -> SKTexture {
        // Newer sheets have no glance atlas. Use their connected, open-eyed gesture
        // instead of asking for a glance texture that would silently stay unchanged.
        if friend.kind == .animal && friend.atlasIndex >= 12 {
            // The two middle poses on this sheet already contain a painted blue bubble.
            return companionTexture(friend, frame: 0)
        }
        return friend.atlasIndex >= 6 ? companionTexture(friend, frame: 1) : companionTexture(friend, frame: 0, glance: true)
    }

    func updateOperatorAppearance(quietMotion: Bool? = nil) {
        guard let buddy = gameRoot.childNode(withName: "companion-1") as? SKSpriteNode else { return }
        buddy.removeAction(forKey: "operating"); buddy.removeAction(forKey: "breathing")
        buddy.removeAction(forKey: "guide-nod"); buddy.zRotation = 0
        buddy.yScale = 1
        // One complete painted pose keeps the arms attached; the wheel covers the hands.
        buddy.texture = companionTexture(progress.selected(.human), frame: 0)
        buddy.removeAction(forKey: "expression")
        let quiet = quietMotion ?? (UIAccessibility.isReduceMotionEnabled || ProcessInfo.processInfo.isLowPowerModeEnabled)
        guard !quiet else { return }
        breathe(buddy, height: 1.007, duration: 2.1)
        // Swap complete painted poses, never detach or stretch an individual limb.
        buddy.run(.repeatForever(.sequence([
            .wait(forDuration: 4.8, withRange: 2.0),
            .run { [weak self, weak buddy] in
                guard let self, !self.aiming, !self.finished, buddy?.action(forKey: "operating") == nil else { return }
                buddy?.texture = self.idleExpressionTexture(self.progress.selected(.human))
            },
            .wait(forDuration: 0.3),
            .run { [weak self, weak buddy] in
                guard let self, buddy?.action(forKey: "operating") == nil else { return }
                buddy?.texture = self.companionTexture(self.progress.selected(.human), frame: 0)
            }
        ])), withKey: "expression")
    }

    internal func characterReaction(_ text: String, quiet: Bool) {
        let now = ProcessInfo.processInfo.systemUptime
        guard now - lastCharacterReactionTime >= 3 else { return }
        lastCharacterReactionTime = now
        clearShotFeedback()
        let words = SKLabelNode(fontNamed: "AvenirNext-Bold")
        words.text = text; words.fontSize = 14; words.verticalAlignmentMode = .center
        fitLabel(words, width: GameplayHUDLayout.feedbackTextWidth)
        let width = min(GameplayHUDLayout.feedbackWidth, ceil(words.frame.width) + 12)
        let note = panel(width: width, height: 32, point: GameplayHUDLayout.feedbackCenter, parent: gameRoot)
        note.name = "character-reaction"; note.zPosition = 14
        note.addChild(words)
        note.run(.sequence([.wait(forDuration: quiet ? 2.2 : 1.8), .fadeOut(withDuration: 0.2), .removeFromParent()]))
    }

    private var limitEffects: Bool {
        let device = ProcessInfo.processInfo
        return device.activeProcessorCount <= 4 || device.thermalState == .serious || device.thermalState == .critical
    }

    private func playAccent(_ node: SKShapeNode, after delay: TimeInterval, action: SKAction) {
        node.name = "shot-accent"
        node.isHidden = delay > 0
        gameRoot.addChild(node)
        node.run(.sequence([.wait(forDuration: delay), .unhide(), action, .removeFromParent()]))
    }

    func popEffect(at location: CGPoint, color: UIColor, special: SpecialBubble?, quiet: Bool, delay: TimeInterval, fragments: Bool) {
        let ring = SKShapeNode(circleOfRadius: 19)
        ring.position = location; ring.zPosition = 12; ring.strokeColor = special == nil ? color : .systemYellow
        ring.lineWidth = special == nil ? 3 : 5; ring.fillColor = .clear
        let swell = SKAction.scale(to: quiet ? 1 : special == nil ? 1.5 : 1.95, duration: 0.23)
        swell.timingMode = .easeOut
        playAccent(ring, after: delay, action: .group([swell, .fadeOut(withDuration: 0.23)]))
        guard !quiet, fragments else { return }
        for index in 0..<(special == nil ? 5 : 8) {
            let fragment = SKShapeNode(ellipseOf: index.isMultiple(of: 2) ? CGSize(width: 4, height: 8) : CGSize(width: 3, height: 3))
            fragment.zRotation = CGFloat(index) * .pi / 4
            fragment.fillColor = index % 2 == 0 ? color : .white; fragment.strokeColor = .clear
            fragment.position = location; fragment.zPosition = 13
            let angle = CGFloat(index) * .pi * 2 / CGFloat(special == nil ? 5 : 8)
            let flick = SKAction.moveBy(x: cos(angle) * 39, y: sin(angle) * 39, duration: 0.27)
            flick.timingMode = .easeOut
            playAccent(fragment, after: delay, action: .group([flick, .fadeOut(withDuration: 0.27), .scale(to: 0.2, duration: 0.27)]))
        }
    }

    func dropTrail(at location: CGPoint, color: UIColor, delay: TimeInterval) {
        for index in 0..<3 {
            let glint = SKShapeNode(circleOfRadius: 2)
            glint.position = CGPoint(x: location.x + CGFloat(index - 1) * 7, y: location.y + CGFloat(index) * 8)
            glint.fillColor = color; glint.strokeColor = .white; glint.zPosition = 11
            let fall = SKAction.moveBy(x: 0, y: -min(130, max(0, location.y - 285)), duration: FestivalMotion.fallDuration)
            fall.timingMode = .easeIn
            playAccent(glint, after: delay, action: .group([fall, .fadeOut(withDuration: FestivalMotion.fallDuration)]))
        }
    }

    private var objectiveProgress: String {
        if let event = currentMission {
            return event.progressText(goal: puzzleGoal, bubblesLeft: board.bubbles.count)
        }
        if puzzleGoal.kind == .clear {
            let remaining = board.bubbles.count
            return "\(remaining) \(puzzleGoal.kind.targetNoun(count: remaining)) left"
        }
        return puzzleGoal.progressText
    }

    private func refreshCounters() {
        shotsLabel.text = "\(shots)"
        if let housing = shotsLabel.parent as? SKShapeNode {
            housing.accessibilityValue = "\(shots)"
            let caption = housing.childNode(withName: "shots-caption") as? SKLabelNode
            caption?.text = shots == 1 ? "LAST SHOT" : "SHOTS LEFT"
            switch FestivalMotion.warning(for: shots) {
            case .normal:
                housing.fillColor = counterLacquer
                housing.strokeColor = FestivalStyle.brass
            case .low:
                housing.fillColor = UIColor(red: 0.53, green: 0.28, blue: 0.02, alpha: 1)
                housing.strokeColor = .systemYellow
            case .critical:
                housing.fillColor = UIColor(red: 0.65, green: 0.08, blue: 0.12, alpha: 1)
                housing.strokeColor = FestivalStyle.cream
            }
        }
        refreshQuestBadge()
    }

    func refreshQuestBadge() {
        guard !finished else {
            gameRoot.childNode(withName: "quest-objective")?.removeFromParent()
            return
        }
        let clear = puzzleGoal.kind == .clear
        let count = clear ? "\(board.bubbles.count)" : "\(puzzleGoal.total - puzzleGoal.remaining.count)/\(puzzleGoal.total)"
        if let text = gameRoot.childNode(withName: "quest-objective/goal-count") as? SKLabelNode {
            text.text = count
            text.parent?.accessibilityLabel = objectiveProgress
            text.fontSize = 21; fitLabel(text, width: 47)
            return
        }
        let box = panel(width: GameplayHUDLayout.goalSize.width, height: GameplayHUDLayout.goalSize.height,
                        point: GameplayHUDLayout.goalCenter, parent: gameRoot)
        box.name = "quest-objective"; box.zPosition = 11
        box.isAccessibilityElement = true
        box.accessibilityLabel = objectiveProgress
        box.accessibilityHint = "Opens puzzle instructions"
        box.accessibilityTraits = .button
        let icon = currentMission.map { questIcon($0.targetSymbol, size: 21, color: .systemYellow) }
            ?? rescueObject(kind: puzzleGoal.kind)
        icon.position.x = GameplayHUDLayout.rescueDestination.x - box.position.x; box.addChild(icon)
        let title = currentMission?.hudTitle ?? puzzleGoal.kind.hudTitle
        menuText(title, at: CGPoint(x: -11, y: 0), size: 17, width: 172, color: .white, in: box).name = "goal-title"
        menuText(count, at: CGPoint(x: 104, y: 0), size: 21, width: 47, color: FestivalStyle.selection, in: box).name = "goal-count"
    }

    internal func showObjectives() {
        let fromPause = menuKind == "game-menu"
        menuKind = "objectives"
        let overlay = makeMenu(background: activeLevel.background)
        panel(width: 342, height: 550, point: CGPoint(x: 195, y: 443), parent: overlay)
        label(currentMission?.mission ?? puzzleGoal.kind.title, size: 25, point: CGPoint(x: 195, y: 675), parent: overlay)
        if let title = overlay.children.last as? SKLabelNode { title.name = "objective-title"; fitLabel(title, width: 306) }
        let instructions = paragraph(activeLevel.objectiveHelp(board: board, goal: puzzleGoal, event: currentFestivalEvent, theme: currentMission, canUseBomb: bombLeft > 0), y: 640, parent: overlay)
        instructions.text = (instructions.text ?? "") + " " + PuzzleRating.fiveStarHint(budget: attemptShotBudget)
        instructions.verticalAlignmentMode = .top
        instructions.name = "objective-instructions"
        let quests = challengeMode ? [] : FestivalQuest.all.filter { progress.adventure.activeStep($0, level: level) != nil }
        // Leave space inside the card for the heading and each two-line quest description.
        let minimumY: CGFloat = quests.isEmpty ? 188 : 230 + CGFloat(quests.count) * 96
        while instructions.fontSize > 14 && instructions.frame.minY < minimumY { instructions.fontSize -= 0.5 }
        var cursor = instructions.frame.minY - 30
        if !quests.isEmpty {
            label("Optional side quests", size: 16, point: CGPoint(x: 195, y: cursor), parent: overlay)
            cursor -= 32
        }
        for quest in quests {
            label(quest.title, size: 17, point: CGPoint(x: 195, y: cursor), parent: overlay)
            let step = progress.adventure.count(quest)
            let done = questPlay.satisfies(quest.goals[step], for: quest)
            let task: String
            if done { task = "Done! Win this level to count the step." }
            else if questPlay.canPursue(quest.goals[step], for: quest, on: board, current: currentColor, next: nextColor, shots: shots) {
                task = quest.instruction(step: step)
            } else { task = "Try this step in another level here." }
            let detail = paragraph("Step \(step + 1)/\(quest.steps.count) · " + task, y: cursor - 20, parent: overlay)
            detail.fontSize = 15; detail.verticalAlignmentMode = .top
            cursor = detail.frame.minY - 30
        }
        menuButton(fromPause ? "Back to pause" : "Keep playing", name: fromPause ? "objective-back" : "objective-close", point: CGPoint(x: 195, y: 110), parent: overlay, height: 50)
    }

    func cannonFeedback() {
        guard !UIAccessibility.isReduceMotionEnabled && !ProcessInfo.processInfo.isLowPowerModeEnabled,
              let cannon = gameRoot.childNode(withName: "cannon") else { return }
        let offset = CGPoint(x: origin.x + 4 * sin(cannon.zRotation),
                             y: origin.y - 4 * cos(cannon.zRotation))
        let kick = SKAction.move(to: offset, duration: 0.05)
        let recover = SKAction.move(to: origin, duration: 0.14)
        kick.timingMode = .easeOut
        recover.timingMode = .easeInEaseOut
        cannon.run(.sequence([kick, recover]), withKey: "cannon-recoil")
        let glow = SKShapeNode(circleOfRadius: 18)
        glow.name = "shot-accent"
        glow.position = cannon.convert(CGPoint(x: 0, y: 30), to: gameRoot)
        glow.strokeColor = .systemYellow; glow.fillColor = .clear; glow.lineWidth = 3; glow.alpha = 0.55
        glow.zPosition = 5; gameRoot.addChild(glow)
        glow.run(.sequence([.group([.scale(to: 1.25, duration: 0.18), .fadeOut(withDuration: 0.18)]), .removeFromParent()]))
    }

    func stickFeedback(on node: SKNode, quiet: Bool) {
        let ring = SKShapeNode(circleOfRadius: 23)
        ring.strokeColor = .white; ring.lineWidth = 2; ring.fillColor = .clear
        ring.zPosition = 5; node.addChild(ring)
        ring.run(.sequence([.fadeOut(withDuration: 0.45), .removeFromParent()]))
        if !quiet { node.run(.sequence([.scale(to: 0.92, duration: 0.07), .scale(to: 1, duration: 0.12)])) }
    }

    func armorCrackEffect(at location: CGPoint) {
        let quiet = UIAccessibility.isReduceMotionEnabled || ProcessInfo.processInfo.isLowPowerModeEnabled
        for index in 0..<(quiet ? 1 : 4) {
            let shard = SKShapeNode(rectOf: CGSize(width: 3, height: 10), cornerRadius: 1)
            shard.name = "shot-accent"
            shard.fillColor = .systemGray3; shard.strokeColor = .white; shard.position = location; shard.zPosition = 13
            gameRoot.addChild(shard)
            let drift = quiet ? SKAction.wait(forDuration: 0.2) : .moveBy(x: index % 2 == 0 ? -16 : 16, y: index < 2 ? 13 : -13, duration: 0.25)
            shard.run(.sequence([.group([drift, .fadeOut(withDuration: 0.25)]), .removeFromParent()]))
        }
    }

    @discardableResult
    func feedbackText(_ text: String, size: CGFloat, at point: CGPoint, parent: SKNode, color: UIColor = UIColor(red: 0.29, green: 0.20, blue: 0.15, alpha: 1)) -> SKLabelNode {
        let words = SKLabelNode(fontNamed: "AvenirNext-Bold")
        words.text = text; words.fontSize = size; words.fontColor = color
        words.position = point; words.verticalAlignmentMode = .center
        words.numberOfLines = 2; words.preferredMaxLayoutWidth = 282
        parent.addChild(words); return words
    }

    func feedbackStar(radius: CGFloat, earned: Bool) -> SKShapeNode {
        let path = CGMutablePath()
        for index in 0..<10 {
            let angle = CGFloat.pi / 2 + CGFloat(index) * .pi / 5
            let length = index.isMultiple(of: 2) ? radius : radius * 0.47
            let point = CGPoint(x: cos(angle) * length, y: sin(angle) * length)
            if index == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        path.closeSubpath()
        let star = SKShapeNode(path: path)
        star.fillColor = earned ? .systemYellow : UIColor(white: 0.8, alpha: 1)
        star.strokeColor = earned ? .systemOrange : .systemGray; star.lineWidth = 2
        return star
    }

    private func clearShotEffects() {
        gameRoot.enumerateChildNodes(withName: "shot-accent") { node, _ in node.removeFromParent() }
    }

    private func clearShotFeedback() {
        for name in ["target-feedback", "character-reaction", "drop-feedback"] {
            gameRoot.childNode(withName: name)?.removeFromParent()
        }
    }

    internal func showTargetFeedback() {
        clearShotFeedback()
        let banner = SKShapeNode(rectOf: CGSize(width: GameplayHUDLayout.feedbackWidth, height: 34), cornerRadius: 17)
        banner.name = "target-feedback"; banner.position = GameplayHUDLayout.feedbackCenter; banner.zPosition = 15
        banner.fillColor = UIColor(red: 1, green: 0.91, blue: 0.57, alpha: 0.98)
        banner.strokeColor = .white; banner.lineWidth = 2; gameRoot.addChild(banner)
        let title = currentMission.map { "\($0.targetNoun(count: 1).capitalized) ready!" } ?? (puzzleGoal.kind == .lanterns ? "Lantern rescued!" : puzzleGoal.kind == .charms ? "Charm collected!" : "Target reached!")
        let words = feedbackText(title, size: 15, at: .zero, parent: banner)
        words.numberOfLines = 1; fitLabel(words, width: GameplayHUDLayout.feedbackTextWidth)
        banner.run(.sequence([.wait(forDuration: 0.9), .fadeOut(withDuration: 0.2), .removeFromParent()]))
    }

    func showPuzzleResult(success: Bool, firstClear: Bool, newBest: Bool, newChallengeRibbon: Bool, earnedSpins: Int, lastLantern: CGPoint? = nil) {
        let quiet = FestivalStyle.quiet
        let area = level / LevelCatalog.levelsPerArea
        let project = progress.festivalProject(area: area)
        // One featured message leaves room for the rating and the actual next action.
        let feature: String?
        var rewardArt: SKNode?
        var previewLanterns = false
        var countdownOnly = false
        if !success { feature = nil }
        else if dailyPuzzle != nil {
            feature = earnedDailyReward ? "Rainbow added to your saved boosters" : "Today's reward is already collected"
            if earnedDailyReward { rewardArt = shotNode(.rainbow) }
        }
        else if completedQuests.count > 1 {
            feature = "\(completedQuests.count) side quests complete!\n" + completedQuests.map(\.rewardItem).joined(separator: "\n")
            rewardArt = questIcon("gift.fill", size: 32, color: FestivalStyle.selection)
        }
        else if milestoneVisitTitle != nil { feature = residentMilestone }
        else if let quest = completedQuests.first {
            // The score line already includes this quest's spin in the total.
            feature = quest.title + "\n" + quest.rewardItem
            rewardArt = questIcon(quest.decoration?.symbol ?? quest.symbol, size: 32, color: FestivalStyle.selection)
        }
        else if newlyCompletedProjectArea != nil {
            if earnedCourtyardSouvenir, let project {
                rewardArt = souvenirArt(project.project.keepsake, size: 42)
                feature = project.project.keepsake.title + " saved in Album\nRainbow and Bomb added"
            } else { feature = "Rainbow and Bomb added" }
        }
        else if let residentMilestone { feature = residentMilestone }
        else if newChallengeRibbon {
            feature = "Challenge ribbon earned!"
            rewardArt = questIcon("rosette", size: 36, color: FestivalStyle.selection)
        }
        else if challengeMode {
            feature = progress.challengeWon(area) ? nil : "For the ribbon, save \(PuzzleRating.minimumSaved(for: 5, budget: attemptShotBudget)) shots on your next try."
        }
        else if replayingForGoals {
            if let questProgressLine { feature = questProgressLine }
            else if replayFilter == .medals, let earned = ChallengeMedal.allCases.first(where: { earnedMedals.contains($0) }) {
                feature = "Medal earned · " + earned.title
            } else { feature = nil }
        }
        else if firstClear, let project, let invitation = project.hostInvitation,
                progress.advancesFestivalProject(project.project, level: level + 1, challenge: challengeMode) {
            previewLanterns = area == Self.summerCourtyard && project.stage == 2
            feature = previewLanterns ? "Ren: " + invitation : invitation
        }
        else if let questProgressLine { feature = questProgressLine }
        else if earnedMedals.contains(.bankArtist) { feature = "Medal earned • Three bank matches" }
        else {
            countdownOnly = firstClear
            feature = firstClear ? project?.milestonePreview : nil
        }
        let optionalVisit = success && dailyPuzzle == nil && !challengeMode && level + 1 < LevelCatalog.levelCount &&
            (milestoneVisitTitle != nil || !completedQuests.isEmpty || newlyCompletedProjectArea != nil || resultCompanion != nil)
        let baseHeight: CGFloat = countdownOnly ? 334 : feature != nil ? 402 : success ? 286 : 316
        let height = baseHeight + (optionalVisit ? 68 : 0)
        let top = height / 2
        let card = SKShapeNode(rectOf: CGSize(width: 344, height: height), cornerRadius: 28)
        card.name = "result"; card.position = CGPoint(x: 195, y: 425); card.zPosition = 20
        paperFinish(card)
        gameRoot.addChild(card)
        FestivalStyle.reveal(card, quiet: quiet)
        let ribbon = SKShapeNode(rectOf: CGSize(width: 354, height: 51), cornerRadius: 12)
        ribbon.position.y = top - 24
        finishControl(ribbon, color: success ? FestivalStyle.jade : FestivalStyle.ink)
        card.addChild(ribbon)
        let eventTitle = success && currentFestivalEvent != nil ? project?.project.finale : nil
        let title: String
        if let eventTitle { title = eventTitle }
        else if dailyPuzzle != nil { title = success ? "Daily puzzle complete!" : "Try the daily puzzle again" }
        else if challengeMode { title = success ? "Puzzle cleared!" : "Try the challenge again" }
        else { title = success ? "Level \(level + 1) complete!" : "Try level \(level + 1) again" }
        let titleLabel = feedbackText(title, size: 24, at: .zero, parent: ribbon, color: .white)
        titleLabel.name = "result-heading"
        titleLabel.numberOfLines = 1; titleLabel.preferredMaxLayoutWidth = 0
        fitLabel(titleLabel, width: 324)
        if success {
            let summary = currentMission?.completionSummary(bubblesLeft: board.bubbles.count) ?? puzzleGoal.victorySummary(on: board)
            let objective = feedbackText(summary, size: 13, at: CGPoint(x: 0, y: top - 80), parent: card)
            objective.name = "result-objective-summary"
            if puzzleGoal.kind != .clear {
                objective.position.x = 12
                objective.preferredMaxLayoutWidth = 258
                if let lastLantern, let project,
                   let building = FestivalProjectArtwork.node(style: project.project.displayStyle, stage: 2,
                                                             fitting: CGSize(width: 64, height: 46)) {
                    objective.position.x = 33
                    objective.preferredMaxLayoutWidth = 244
                    building.name = "result-objective-icon"
                    building.position = CGPoint(x: -127, y: objective.position.y - building.size.height / 2)
                    card.addChild(building)
                    lightRescueWindow(in: building, from: lastLantern, on: card, quiet: quiet)
                } else {
                    let object: SKNode
                    if let mission = currentMission {
                        object = questIcon(mission.targetSymbol, size: 22, color: .systemYellow)
                    } else { object = rescueObject(kind: puzzleGoal.kind) }
                    object.name = "result-objective-icon"; object.position = CGPoint(x: -142, y: objective.position.y)
                    card.addChild(object)
                }
            }
            let stars = PuzzleRating.stars(shotsRemaining: shots, budget: attemptShotBudget)
            let rating = SKNode()
            rating.name = "result-star-rating"
            rating.isAccessibilityElement = true
            rating.accessibilityLabel = "\(stars) out of \(PuzzleRating.maximumStars) stars"
            card.addChild(rating)
            for index in 0..<PuzzleRating.maximumStars {
                let star = feedbackStar(radius: index == 2 ? 24 : 20, earned: index < stars)
                star.name = "result-star-\(index)"; star.position = CGPoint(x: CGFloat(index - 2) * 47, y: top - 132); rating.addChild(star)
                if !quiet && index < stars {
                    star.setScale(0.05)
                    star.run(.sequence([.wait(forDuration: 0.08 + Double(index) * 0.08), .scale(to: 1.1, duration: 0.12), .scale(to: 1, duration: 0.1)]))
                }
            }
            // The stars already show the rating. Keep one score line and reserve
            // the illustrated message for the main outcome of this level.
            var scoreLine = (newBest ? "New best · " : "Score ") + String(score)
            if earnedSpins > 0 {
                scoreLine += earnedSpins == 1 ? "   ·   +1 spin" : "   ·   +\(earnedSpins) spins"
            }
            let points = feedbackText(scoreLine, size: 16, at: CGPoint(x: 0, y: top - 174), parent: card, color: FestivalStyle.ink)
            points.numberOfLines = 1
            fitLabel(points, width: 300)
            points.name = "result-score"
            points.isAccessibilityElement = true
            points.accessibilityLabel = scoreLine
            if firstClear, let project {
                addFestivalLights(project, y: top - 203, to: card, celebrate: true)
            }
            if countdownOnly, let feature {
                let caption = menuText(feature, at: CGPoint(x: 0, y: top - 231), size: 15,
                                       width: 304, color: FestivalStyle.jade, in: card)
                caption.name = "result-milestone"
            } else if let feature {
                let highlight = panel(width: 302, height: 64, point: CGPoint(x: 0, y: top - (firstClear ? 261 : 246)), parent: card)
                highlight.fillColor = FestivalStyle.ink
                highlight.name = "result-earned"
                let hasHost = rewardArt == nil && (milestoneVisitTitle != nil || (residentMilestone != nil && completedQuests.isEmpty && newlyCompletedProjectArea == nil))
                let resident = FestivalHost.all.first { $0.area == area }
                let neighbor = FestivalNeighbor.all.first { $0.area == area }
                let portrait = hasHost ? resident.map { atlasTexture("festival-hosts", index: $0.portraitIndex) } ?? neighbor.map { neighborTexture($0) } : nil
                if let portrait {
                    let sprite = SKSpriteNode(texture: portrait, size: CGSize(width: 48, height: 48))
                    sprite.name = "milestone-resident"; sprite.position.x = -119; highlight.addChild(sprite)
                }
                if previewLanterns {
                    for x in [CGFloat(-131), -109] {
                        let lamp = pavilionLantern(size: CGSize(width: 17, height: 18), lit: false)
                        lamp.position = CGPoint(x: x, y: -5)
                        highlight.addChild(lamp)
                    }
                }
                if let rewardArt {
                    rewardArt.position.x = -119
                    if rewardArt.name == nil { rewardArt.name = "result-reward-art" }
                    highlight.addChild(rewardArt)
                }
                highlight.isAccessibilityElement = true
                highlight.accessibilityLabel = feature.replacingOccurrences(of: "\n", with: ". ")
                let illustrated = portrait != nil || previewLanterns || rewardArt != nil
                let words = feedbackText(feature, size: 14, at: CGPoint(x: illustrated ? 24 : 0, y: 0), parent: highlight, color: .white)
                words.name = dailyPuzzle != nil ? "result-reward-caption" : "result-detail"
                words.numberOfLines = 3
                words.preferredMaxLayoutWidth = illustrated ? 230 : 278
                while words.fontSize > 12 && words.frame.height > 56 { words.fontSize -= 0.5 }
            }
        } else {
            let count = puzzleGoal.kind == .clear ? board.bubbles.count : puzzleGoal.remaining.count
            let noun = currentMission?.targetNoun(count: count) ?? puzzleGoal.kind.targetNoun(count: count)
            let objective = feedbackText("\(count) \(noun) left", size: 23, at: CGPoint(x: 0, y: 58), parent: card)
            objective.name = "result-objective-summary"
            let losses = challengeMode ? 0 : progress.levelResults(level).consecutiveLosses
            let tip = currentMission?.retryTip ?? activeLevel.retryHint(board: board, goal: puzzleGoal, consecutiveLosses: losses, canUseBomb: !challengeMode)
                ?? (puzzleGoal.kind == .clear ? "Match a group supporting other bubbles to drop them together." : "Clear the bubbles supporting a marked target to bring it down.")
            let words = feedbackText(crossedDangerLine ? "The hanging bubbles crossed the red line. Clear the lowest group before the press comes down again." : tip, size: 15, at: .zero, parent: card)
            words.name = "result-detail"; words.numberOfLines = 3
        }
        let lossLives = !success && dailyPuzzle == nil ? progress.lives(for: level, challenge: challengeMode) : nil
        let next: String
        if dailyPuzzle != nil { next = success ? "Back to festival" : "Try again" }
        else if let lossLives { next = lossLives.available > 0 ? "Try again" : "Back to levels" }
        else if let milestoneVisitTitle { next = milestoneVisitTitle }
        else if !completedQuests.isEmpty { next = "View quest rewards" }
        else if newlyCompletedProjectArea != nil { next = "See the celebration!" }
        else if replayingForGoals { next = "Back to replay goals" }
        else if challengeMode { next = "Levels" }
        else if let buddy = resultCompanion { next = "Meet " + buddy.name }
        else if level == LevelCatalog.levelCount - 1 { next = "Celebrate!" }
        else { next = "Next level" }
        if let state = lossLives {
            let tries = feedbackText("\(state.available)/5 tries" + (state.available < 5 ? " • +1 in " + state.countdown(at: Date()) : ""), size: 15, at: CGPoint(x: 0, y: -59), parent: card)
            tries.name = "result-tries"
        }
        if !success && dailyPuzzle != nil {
            let freeRetry = feedbackText("Free retry • same puzzle", size: 13, at: CGPoint(x: 0, y: -59), parent: card)
            freeRetry.name = "daily-retry-info"
        }
        if optionalVisit {
            menuButton(replayingForGoals ? "Back to replay goals" : "Next level", name: "result-play", point: CGPoint(x: 0, y: 110 - top),
                       parent: card, width: 284, height: 56)
        }
        menuButton(next, name: "result-next", point: CGPoint(x: 0, y: 42 - top), parent: card, width: optionalVisit ? 228 : 284, height: optionalVisit ? 44 : 52)
        if let lossLives { card.childNode(withName: "result-next")?.userData?["returnsToLevels"] = lossLives.available == 0 }
        if success {
            for bubble in nodes.values { bubble.run(.fadeAlpha(to: 0.25, duration: quiet ? 0 : 0.25)) }
            guard !quiet else { return }
            let perfect = PuzzleRating.stars(shotsRemaining: shots, budget: attemptShotBudget) == PuzzleRating.maximumStars
            let special = challengeMode || activeLevel.isPrecision || activeLevel.isBankRoute || activeLevel.isMilestone ||
                !completedQuests.isEmpty || newlyCompletedProjectArea != nil || milestoneVisitTitle != nil || currentFestivalEvent != nil
            // Milestones already have a themed shower of area charms.
            let count = activeLevel.number.isMultiple(of: 10) ? 6 : (perfect || special ? (limitEffects ? 12 : 22) : 6)
            let confetti = SKNode()
            confetti.name = "victory-confetti"; confetti.zPosition = 18
            gameRoot.addChild(confetti)
            let colors: [UIColor] = [.systemPink, .systemYellow, .systemTeal, .systemOrange]
            for index in 0..<count {
                let piece = SKShapeNode(rectOf: CGSize(width: 5, height: 9), cornerRadius: 1)
                piece.position = CGPoint(x: 26 + 338 * CGFloat(index) / CGFloat(count - 1), y: 677 + CGFloat(index % 3) * 19)
                piece.fillColor = colors[index % colors.count]; piece.strokeColor = .clear; confetti.addChild(piece)
                piece.run(.sequence([.group([.moveBy(x: index.isMultiple(of: 2) ? -20 : 20, y: -390, duration: 1.25), .rotate(byAngle: 3, duration: 1.25), .fadeOut(withDuration: 1.25)]), .removeFromParent()]))
            }
            confetti.run(.sequence([.wait(forDuration: 1.4), .removeFromParent()]))
        }
    }

    func deliverRewardArtwork(_ artwork: SKNode, on parent: SKNode, to destination: CGPoint) {
        guard !FestivalStyle.quiet, let delivery = artwork.copy() as? SKNode else { return }
        delivery.name = "reward-delivery"; delivery.zPosition = 8
        delivery.removeAllActions(); parent.addChild(delivery)
        let scale = delivery.xScale
        let travel = SKAction.move(to: destination, duration: 0.5); travel.timingMode = .easeInEaseOut
        delivery.run(.sequence([.wait(forDuration: 0.9), .group([travel, .scale(to: scale * 0.24, duration: 0.5), .fadeOut(withDuration: 0.5)]), .removeFromParent()]))
    }

    func rescueObject(kind: PuzzleObjective, onBubble: Bool = false) -> SKNode {
        if !onBubble, levelMenu == nil, let mission = currentMission, kind == mission.objective, kind != .clear {
            return questIcon(mission.targetSymbol, size: 22, color: .systemYellow)
        }
        if kind == .charms {
            let object = SKNode()
            let pouch = SKShapeNode(rectOf: CGSize(width: 17, height: 21), cornerRadius: 4)
            pouch.fillColor = onBubble ? .white : .systemPink; pouch.strokeColor = onBubble ? .white : .systemPurple; pouch.lineWidth = 1.5
            object.addChild(pouch)
            let flower = questIcon("sparkles", size: 10, color: onBubble ? FestivalStyle.ink : .white); object.addChild(flower)
            let cord = SKShapeNode(ellipseOf: CGSize(width: 9, height: 7))
            cord.position.y = 13; cord.strokeColor = onBubble ? .white : .systemOrange; cord.lineWidth = 2
            object.addChild(cord)
            return object
        }
        guard kind == .lanterns else { return questIcon(kind.symbol, size: 22, color: onBubble ? .white : .systemPink) }
        let object = SKNode()
        let lantern = SKShapeNode(rectOf: CGSize(width: 17, height: 21), cornerRadius: 6)
        lantern.fillColor = onBubble ? .white : .systemOrange; lantern.strokeColor = onBubble ? .white : .systemRed; lantern.lineWidth = 1.5
        object.addChild(lantern)
        for x in [CGFloat(-4), 0, 4] {
            let rib = SKShapeNode(rectOf: CGSize(width: 1, height: 17))
            rib.position.x = x; rib.fillColor = onBubble ? FestivalStyle.ink : .systemYellow; rib.strokeColor = .clear; object.addChild(rib)
        }
        for y in [CGFloat(-11), 11] {
            let cap = SKShapeNode(rectOf: CGSize(width: 12, height: 3), cornerRadius: 1)
            cap.position.y = y; cap.fillColor = onBubble ? .white : .brown; cap.strokeColor = .clear; object.addChild(cap)
        }
        return object
    }

    private func lightRescueWindow(in building: SKSpriteNode, from origin: CGPoint, on card: SKNode, quiet: Bool) {
        let window = SKShapeNode(rectOf: CGSize(width: 8, height: 10), cornerRadius: 2)
        window.name = "rescue-window"
        window.position = CGPoint(x: 0, y: building.size.height * 0.42)
        window.fillColor = .systemYellow
        window.strokeColor = FestivalStyle.brass
        window.glowWidth = 2
        building.addChild(window)
        guard !quiet else { return }
        window.alpha = 0
        let lantern = rescueObject(kind: .lanterns)
        lantern.name = "last-lantern-flight"
        lantern.zPosition = 2
        let start = card.convert(origin, from: gameRoot)
        let end = card.convert(CGPoint.zero, from: window)
        lantern.position = start
        card.addChild(lantern)
        let path = CGMutablePath()
        path.move(to: start)
        path.addQuadCurve(to: end, control: CGPoint(x: end.x, y: max(start.y, end.y) + 24))
        lantern.run(.sequence([.group([.follow(path, asOffset: false, orientToPath: false, duration: 0.48),
                                        .scale(to: 0.45, duration: 0.48)]), .removeFromParent()]))
        window.run(.sequence([.wait(forDuration: 0.48), .fadeIn(withDuration: 0.12)]))
    }

    func rescueEffect(at location: CGPoint, order: Int = 0, completing: Bool = false) {
        let icon = rescueObject(kind: puzzleGoal.kind)
        // Keep flights above the board but beneath the result card, including a
        // partial rescue on the last shot of a lost puzzle.
        icon.name = "rescue-flight"; icon.position = location; icon.zPosition = 16; icon.setScale(1.3)
        gameRoot.addChild(icon)
        let halo = SKShapeNode(circleOfRadius: 22)
        halo.name = "shot-accent"
        halo.position = location; halo.strokeColor = .systemYellow; halo.lineWidth = 3; halo.zPosition = 14
        gameRoot.addChild(halo)
        let quietHalo = UIAccessibility.isReduceMotionEnabled || ProcessInfo.processInfo.isLowPowerModeEnabled
        halo.run(.sequence([.group([.scale(to: quietHalo ? 1 : 1.7, duration: 0.3), .fadeOut(withDuration: 0.3)]), .removeFromParent()]))
        let quiet = UIAccessibility.isReduceMotionEnabled || ProcessInfo.processInfo.isLowPowerModeEnabled
        if quiet { icon.run(.sequence([.fadeOut(withDuration: 0.2), .removeFromParent()])); return }
        let path = CGMutablePath(); path.move(to: location)
        path.addQuadCurve(to: completing ? CGPoint(x: 50, y: 583) : GameplayHUDLayout.rescueDestination, control: CGPoint(x: 52, y: max(710, location.y + 35)))
        icon.run(.sequence([.wait(forDuration: Double(order) * 0.07), .group([.follow(path, asOffset: false, orientToPath: false, duration: 0.48), .scale(to: 0.8, duration: 0.48)]), .run { [weak self] in
            guard !completing else { return }
            self?.gameRoot.childNode(withName: "target-feedback")?.run(.sequence([.scale(to: GameplayHUDLayout.rescuePulseScale, duration: 0.1), .scale(to: 1, duration: 0.1)]), withKey: "rescue-pulse")
        }, .fadeOut(withDuration: 0.1), .removeFromParent()]))
    }

    func celebrateArea() {
        let style = FestivalCelebration.forArea(level / LevelCatalog.levelsPerArea)
        let quiet = UIAccessibility.isReduceMotionEnabled || ProcessInfo.processInfo.isLowPowerModeEnabled
        let colors: [UIColor] = [.systemPink, .systemOrange, .systemTeal, .systemGreen, .systemYellow]
        let count = quiet ? 3 : (limitEffects ? 7 : 14)
        for index in 0..<count {
            let charm = questIcon(style.symbol, size: quiet ? 15 : 12, color: colors[style.rawValue])
            charm.position = CGPoint(x: 44 + CGFloat(index) * 302 / CGFloat(count - 1), y: 710)
            charm.name = "area-celebration"; charm.zPosition = 19; gameRoot.addChild(charm)
            let drift = quiet ? SKAction.wait(forDuration: 0.6) : .moveBy(x: index % 2 == 0 ? 18 : -18, y: style == .lanterns ? 60 : -220, duration: 1.25)
            charm.run(.sequence([.group([drift, .fadeOut(withDuration: quiet ? 0.6 : 1.25)]), .removeFromParent()]))
        }
    }

    @discardableResult
    private func lastReplayPage(in area: Int) -> Int {
        max(0, progress.replayLevels(area: area, filter: replayFilter).count - 1) / replaysPerPage
    }

    private var canReplayNextArea: Bool {
        albumArea < progress.unlockedLevel / LevelCatalog.levelsPerArea &&
            !progress.replayLevels(area: albumArea + 1, filter: .all).isEmpty
    }

    private func turnAlbumPage(by step: Int) {
        if albumTab == "replay", step < 0, albumPage == 0, albumArea > 0 {
            albumArea -= 1
            albumPage = lastReplayPage(in: albumArea)
        } else if albumTab == "replay", step > 0, albumPage == lastReplayPage(in: albumArea),
                  canReplayNextArea {
            albumArea += 1
            albumPage = 0
        } else {
            albumPage += step
        }
        showAlbum()
    }

    // Small enamel-style illustrations share one coordinate space in the
    // level preview, project celebration and Album. Each fits a 48pt square.
    func souvenirArt(_ item: FestivalProject.Keepsake, size: CGFloat) -> SKNode {
        let root = SKNode()
        root.setScale(size / 48)
        root.name = "souvenir-art-\(item.rawValue)"
        let gold = FestivalStyle.selection, paper = FestivalStyle.cream
        let red = FestivalStyle.coral, blue = UIColor.systemCyan, green = UIColor.systemTeal
        func shape(_ node: SKShapeNode, _ color: UIColor, _ x: CGFloat = 0, _ y: CGFloat = 0, angle: CGFloat = 0) {
            node.position = CGPoint(x: x, y: y); node.zRotation = angle
            node.fillColor = color; node.strokeColor = FestivalStyle.ink; node.lineWidth = 1.25
            root.addChild(node)
        }
        func oval(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ color: UIColor, _ angle: CGFloat = 0) {
            shape(SKShapeNode(ellipseOf: CGSize(width: w, height: h)), color, x, y, angle: angle)
        }
        func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ color: UIColor) {
            shape(SKShapeNode(rectOf: CGSize(width: w, height: h), cornerRadius: min(3, min(w, h) / 2)), color, x, y)
        }
        func folded(_ points: [(CGFloat, CGFloat)], _ color: UIColor, angle: CGFloat = 0) {
            let path = CGMutablePath()
            for (i, p) in points.enumerated() {
                let point = CGPoint(x: p.0, y: p.1)
                if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
            }
            path.closeSubpath()
            shape(SKShapeNode(path: path), color, angle: angle)
        }
        switch item {
        case .blossom, .spark:
            let petals = item == .blossom ? 5 : 8
            for i in 0..<petals {
                let a = 2 * CGFloat.pi * CGFloat(i) / CGFloat(petals)
                if item == .blossom {
                    oval(-11 * sin(a), 11 * cos(a), 14, 19, .systemPink, a)
                } else {
                    folded([(-4, 6), (0, 22), (4, 6)], i.isMultiple(of: 2) ? gold : red, angle: a)
                }
            }
            oval(0, 0, 13, 13, item == .blossom ? gold : paper)
        case .pinwheel:
            rect(0, -10, 4, 24, gold)
            for i in 0..<4 {
                folded([(0, 0), (-8, 13), (9, 20), (7, 6)], [red, paper, green, gold][i], angle: CGFloat(i) * .pi / 2)
            }
            oval(0, 0, 9, 9, gold)
        case .lantern:
            rect(0, -18, 6, 10, gold)
            rect(0, 0, 19, 37, paper)
            oval(0, 0, 31, 30, red)
            oval(0, 0, 16, 30, .systemOrange)
            oval(0, 1, 9, 16, gold)
        case .basket:
            oval(0, 4, 28, 32, gold); oval(0, 4, 19, 24, FestivalStyle.ink)
            oval(-8, 3, 12, 12, red); oval(7, 4, 13, 13, green)
            folded([(-19, 1), (19, 1), (14, -17), (-14, -17)], .systemOrange)
            rect(0, 0, 41, 6, gold)
            folded([(-11, 3), (11, 3), (0, -11)], paper)
        case .boat:
            folded([(-17, -5), (0, 18), (16, -5)], paper)
            folded([(-21, 3), (14, -13), (-12, -13)], red)
            folded([(21, 3), (-12, -13), (12, -13)], gold)
            oval(0, -17, 38, 5, blue)
        case .tea:
            rect(0, -16, 16, 6, gold)
            folded([(-17, 8), (17, 8), (11, -14), (-11, -14)], paper)
            oval(0, 8, 34, 11, green)
            oval(0, -5, 7, 13, .systemGreen, -0.8)
            oval(6, 17, 14, 6, gold, 0.5)
        case .kite:
            folded([(0, -11), (-10, -21), (0, -18), (10, -21)], gold)
            folded([(0, 22), (17, 7), (0, -14), (-17, 7)], paper)
            folded([(0, 22), (17, 7), (0, 7)], red)
            folded([(0, 7), (-17, 7), (0, -14)], blue)
        case .moon:
            oval(0, 17, 10, 10, gold)
            oval(0, -2, 37, 37, gold); oval(0, -2, 31, 31, FestivalStyle.slate)
            oval(0, 3, 15, 15, paper)
            rect(-3, -6, 19, 3, blue); rect(3, -11, 13, 3, blue)
        case .flag:
            rect(-13, 0, 4, 42, paper)
            folded([(-11, 18), (21, 8), (-11, -3)], red)
            oval(-13, 19, 7, 7, gold); oval(-4, 8, 8, 8, paper)
        case .fan:
            for i in -2...2 {
                let a = CGFloat(i) * 0.46
                func tip(_ angle: CGFloat) -> (CGFloat, CGFloat) { (22 * sin(angle), -10 + 31 * cos(angle)) }
                folded([(0, -13), tip(a - 0.23), tip(a + 0.23)], i.isMultiple(of: 2) ? red : paper)
            }
            oval(0, -13, 10, 10, gold)
        }
        return root
    }

    func showAlbum() {
        let replay = albumTab == "replay"
        menuKind = replay ? "replays" : "album"
        albumArea = min(LevelCatalog.areas.count - 1, max(0, albumArea))
        albumSelection = min(LevelCatalog.areas.count - 1, max(0, albumSelection))
        let overlay = makeMenu(background: LevelCatalog.areas[replay ? albumArea : mapArea].background)
        panel(width: 350, height: 674, point: CGPoint(x: 195, y: 451), parent: overlay)
        label(replay ? "Replay goals" : "Festival Album", size: 29, point: CGPoint(x: 195, y: 742), parent: overlay)
        var lastAlbumPage = 0
        if albumTab == "souvenirs" {
            let count = LevelCatalog.areas.indices.filter { progress.hasSouvenir(area: $0) }.count
            menuText("\(count) of \(LevelCatalog.areas.count) souvenirs collected", at: CGPoint(x: 195, y: 643),
                     size: 15, width: 308, color: .white, in: overlay)
        }
        for (index, tab) in ["souvenirs", "cast"].enumerated() where !replay {
            let title = tab == "souvenirs" ? "Souvenirs" : "Portraits"
            let name = "album-tab-" + tab
            menuButton(title, name: name, point: CGPoint(x: 113 + CGFloat(index) * 164, y: 687), parent: overlay, width: 152, height: 44)
            if let button = overlay.childNode(withName: name) as? SKShapeNode {
                finishControl(button, color: albumTab == tab ? FestivalStyle.jade : FestivalStyle.slate,
                                            selected: albumTab == tab)
                button.accessibilityTraits = albumTab == tab ? [.button, .selected] : .button
            }
        }
        if albumTab == "souvenirs" {
            let lastReached = progress.unlockedLevel / LevelCatalog.levelsPerArea
            for area in LevelCatalog.areas.indices {
                let columns = min(4, LevelCatalog.areas.count - area / 4 * 4)
                let x = 195 + (CGFloat(area % 4) - CGFloat(columns - 1) / 2) * 80
                let card = panel(width: 70, height: 68, point: CGPoint(x: x, y: 584 - CGFloat(area / 4) * 87), parent: overlay)
                card.name = "album-souvenir-\(area)"
                let owned = progress.hasSouvenir(area: area)
                let reached = owned || area <= lastReached
                let token = FestivalProject.forArea(area)?.keepsake ?? .blossom
                let icon: SKNode = reached ? souvenirArt(token, size: 37) : questIcon("lock.fill", size: 23, color: .white)
                icon.alpha = owned || !reached ? 1 : 0.6
                icon.position.y = 9; card.addChild(icon)
                menuText("Area \(area + 1)", at: CGPoint(x: 0, y: -18), size: 13, width: 62, color: .white, in: card)
                finishControl(card, color: owned ? FestivalStyle.jade : FestivalStyle.slate, selected: area == albumSelection)
                card.isAccessibilityElement = true
                card.accessibilityLabel = "Area \(area + 1), " + (reached ? LevelCatalog.areas[area].name : "Locked")
                card.accessibilityValue = owned ? "Collected" : "Not collected"
                card.accessibilityTraits = area == albumSelection ? [.button, .selected] : .button
            }
            let owned = progress.hasSouvenir(area: albumSelection)
            let discovered = owned || albumSelection <= lastReached
            let keepsake = FestivalProject.forArea(albumSelection)?.keepsake ?? .blossom
            let first = albumSelection * LevelCatalog.levelsPerArea
            let range = "\(first + 1)–\(first + LevelCatalog.levelsPerArea)"
            let areaName = LevelCatalog.areas[albumSelection].name
            menuText("Clear all \(LevelCatalog.levelsPerArea) levels in an area to earn its souvenir.",
                     at: CGPoint(x: 195, y: 346), size: 14, width: 312, color: FestivalStyle.cream, in: overlay)
            let preview: SKNode = discovered ? souvenirArt(keepsake, size: 50) : questIcon("lock.fill", size: 36, color: .white)
            preview.name = "album-keepsake-preview"; preview.position = CGPoint(x: 195, y: 299); overlay.addChild(preview)
            menuText(discovered ? keepsake.title : "Mystery courtyard", at: CGPoint(x: 195, y: 258),
                     size: 20, width: 310, color: .white, in: overlay)
            let source = discovered ? "\(areaName) · Levels \(range)" : "Reach level \(first + 1) to reveal this souvenir."
            menuText(source, at: CGPoint(x: 195, y: 223), size: 16, width: 312, color: .white, in: overlay).name = "album-source"
            menuText(owned ? keepsake.memory : "Your souvenir will appear here automatically.",
                     at: CGPoint(x: 195, y: 196), size: 13, width: 310, color: .white, in: overlay)
            let cleared = (first..<first + LevelCatalog.levelsPerArea).filter { progress.stars($0) > 0 }.count
            label(owned ? "Collected!" : "\(cleared)/\(LevelCatalog.levelsPerArea) levels cleared", size: 13, point: CGPoint(x: 195, y: 166), parent: overlay)
            let track = SKShapeNode(rectOf: CGSize(width: 160, height: 6), cornerRadius: 3)
            track.position = CGPoint(x: 195, y: 149); track.fillColor = .systemGray; track.strokeColor = .clear; overlay.addChild(track)
            let fraction = owned ? 1 : CGFloat(cleared) / CGFloat(LevelCatalog.levelsPerArea)
            if fraction > 0 {
                let fill = SKShapeNode(rectOf: CGSize(width: 160 * fraction, height: 6), cornerRadius: 3)
                fill.position.x = -80 + 80 * fraction; fill.fillColor = .systemYellow; fill.strokeColor = .clear; track.addChild(fill)
            }
        } else if albumTab == "cast" {
            var cast: [(name: String, texture: SKTexture, unlocked: Bool, role: String)] = Companion.all.map {
                ($0.name, companionTexture($0, frame: 0), progress.unlocked($0), $0.kind == .animal ? "Animal helper" : "Guide")
            }
            cast += FestivalHost.all.map {
                ($0.name, atlasTexture("festival-hosts", index: $0.portraitIndex), progress.hasMet($0), "Neighbor")
            }
            cast += FestivalNeighbor.all.filter { (5..<LevelCatalog.areas.count).contains($0.area) }.map {
                ($0.name, neighborTexture($0), progress.hasMet($0), "Neighbor")
            }
            lastAlbumPage = max(0, (cast.count - 1) / 6)
            albumPage = min(lastAlbumPage, max(0, albumPage))
            for (local, entry) in cast.dropFirst(albumPage * 6).prefix(6).enumerated() {
                let tile = panel(width: 140, height: 132, point: CGPoint(x: local % 2 == 0 ? 111 : 279, y: 574 - CGFloat(local / 2) * 151), parent: overlay)
                let portrait = SKSpriteNode(texture: entry.texture)
                portrait.setScale(76 / max(1, portrait.size.width, portrait.size.height))
                portrait.position.y = 19; portrait.alpha = entry.unlocked ? 1 : 0.22; tile.addChild(portrait)
                menuText(entry.name, at: CGPoint(x: 0, y: -30), size: 15, width: 126, color: .white, in: tile)
                menuText(entry.role, at: CGPoint(x: 0, y: -49), size: 12, width: 126, color: FestivalStyle.cream, in: tile)
                if !entry.unlocked {
                    let lock = questIcon("lock.fill", size: 22, color: .white)
                    lock.position.y = 19; tile.addChild(lock)
                }
            }
            label("Page \(albumPage + 1)/\((cast.count + 5) / 6) • Unlock teammates and meet neighbors", size: 12, point: CGPoint(x: 195, y: 190), parent: overlay)
        } else {
            menuText(LevelCatalog.areas[albumArea].name, at: CGPoint(x: 195, y: 715),
                     size: 17, width: 300, color: FestivalStyle.cream, in: overlay)
            if progress.festivalProject(area: albumArea)?.complete == true {
                let title = progress.challengeWon(albumArea) ? "Ribbon earned ✓ · Play again" : "Ribbon challenge"
                menuButton(title, name: "open-challenge", point: CGPoint(x: 195, y: 677), parent: overlay, width: 302, height: 44)
            } else {
                menuText("Clear this area to unlock its ribbon challenge.", at: CGPoint(x: 195, y: 677),
                         size: 14, width: 308, color: .white, in: overlay)
            }
            let hint: String
            switch replayFilter {
            case .stars: hint = "Earn five stars by finishing with shots left."
            case .medals: hint = "Win with the goal shown on each level."
            case .all: hint = "Replay any level you’ve cleared."
            }
            menuText(hint, at: CGPoint(x: 195, y: 640), size: 14, width: 312, color: .white, in: overlay)
            for (index, filter) in ReplayFilter.allCases.enumerated() {
                let name = "album-filter-" + filter.rawValue
                menuButton(filter.rawValue, name: name, point: CGPoint(x: 85 + CGFloat(index) * 110, y: 603), parent: overlay, width: 102, height: 44)
                if let button = overlay.childNode(withName: name) as? SKShapeNode {
                    finishControl(button, color: filter == replayFilter ? FestivalStyle.jade : FestivalStyle.slate, selected: filter == replayFilter)
                }
            }
            let levels = progress.replayLevels(area: albumArea, filter: replayFilter)
            lastAlbumPage = max(0, levels.count - 1) / replaysPerPage
            albumPage = min(lastAlbumPage, max(0, albumPage))
            for (row, index) in levels.dropFirst(albumPage * replaysPerPage).prefix(replaysPerPage).enumerated() {
                let goal = replayGoal(for: index)
                let detail = replayFilter == .medals ? (goal?.title ?? "Complete") : "\(progress.stars(index))/5 ★"
                menuButton("Level \(index + 1)\n" + detail,
                           name: "level-\(index)", point: CGPoint(x: row % 2 == 0 ? 111 : 279, y: 542 - CGFloat(row / 2) * 73),
                           parent: overlay, width: 156, height: 60)
            }
            if lastAlbumPage > 0 {
                label("Page \(albumPage + 1) of \(lastAlbumPage + 1)", size: 14, point: CGPoint(x: 195, y: 191), parent: overlay)
            }
            if levels.isEmpty { label("All caught up in this area!", size: 19, point: CGPoint(x: 195, y: 434), parent: overlay) }
        }
        if albumTab != "souvenirs" {
            if albumPage > 0 || (albumTab == "replay" && albumArea > 0) {
                menuButton("Previous", name: "album-prev", point: CGPoint(x: 105, y: 136), parent: overlay, width: 152, height: 44)
            }
            if albumPage < lastAlbumPage || (albumTab == "replay" && canReplayNextArea) {
                menuButton("Next", name: "album-next", point: CGPoint(x: 285, y: 136), parent: overlay, width: 152, height: 44)
            }
        }
        menuButton(replay ? "Back to levels" : "Back to collection", name: "album-back", point: CGPoint(x: 195, y: 65), parent: overlay, height: 48)
    }

    func decoratePuzzleBubbles() {
        for (cell, node) in nodes {
            for name in ["puzzle-target", "puzzle-armor", "puzzle-blocker"] { node.childNode(withName: name)?.removeFromParent() }
            if board.blockers.contains(cell) {
                let block = SKShapeNode(rectOf: CGSize(width: 34, height: 34), cornerRadius: 5)
                block.name = "puzzle-blocker"; block.fillColor = .brown; block.strokeColor = .systemOrange
                block.lineWidth = 3; block.zPosition = 3
                // Wood grain and brass nails distinguish an obstacle from a close button.
                for y in [CGFloat(-8), 0, 8] {
                    let grain = SKShapeNode(rectOf: CGSize(width: 26, height: 1.5), cornerRadius: 0.7)
                    grain.position.y = y; grain.fillColor = UIColor(red: 0.39, green: 0.20, blue: 0.08, alpha: 1)
                    grain.strokeColor = .clear; block.addChild(grain)
                }
                for x in [CGFloat(-11), 11] {
                    for y in [CGFloat(-11), 11] {
                        let nail = SKShapeNode(circleOfRadius: 1.8)
                        nail.position = CGPoint(x: x, y: y); nail.fillColor = .systemYellow
                        nail.strokeColor = .clear; block.addChild(nail)
                    }
                }
                node.addChild(block)
            } else if board.armor.contains(cell) {
                let ring = SKShapeNode(circleOfRadius: 18)
                ring.name = "puzzle-armor"; ring.fillColor = UIColor.systemCyan.withAlphaComponent(0.22); ring.strokeColor = .systemCyan
                ring.lineWidth = 5; ring.zPosition = 3; node.addChild(ring)
                let shield = questIcon("snowflake", size: 12, color: .white)
                shield.position = CGPoint(x: 12, y: 12); ring.addChild(shield)
            }
            if puzzleGoal.remaining.contains(cell) {
                addTargetBadge(to: node, kind: puzzleGoal.kind, mission: currentMission)
            }
        }
    }

    private func addTargetBadge(to node: SKNode, kind: PuzzleObjective, mission: FestivalMission? = nil) {
        let badge = SKShapeNode(circleOfRadius: 6.8)
        badge.position = CGPoint(x: -11, y: 8)
        badge.name = "puzzle-target"; badge.fillColor = FestivalStyle.ink
        badge.strokeColor = .white; badge.lineWidth = 1; badge.zPosition = 5
        let object: SKNode
        if let mission, mission.objective == kind {
            object = questIcon(mission.targetSymbol, size: 22, color: .white)
        } else {
            object = rescueObject(kind: kind, onBubble: true)
            if kind == .charms { object.position.y = -1 }
        }
        object.setScale(0.42); object.name = "rescue-object"
        badge.addChild(object); node.addChild(badge)
    }

    func showPlayResults() {
        menuKind = "play-results"
        let lastArea = progress.unlockedLevel / LevelCatalog.levelsPerArea
        resultsArea = min(max(0, resultsArea), lastArea)
        let overlay = makeMenu(background: LevelCatalog.areas[resultsArea].background)
        panel(width: 346, height: 606, point: CGPoint(x: 195, y: 455), parent: overlay)
        label("Play history", size: 28, point: CGPoint(x: 195, y: 719), parent: overlay)
        label("\(profiles.active.name) • Area \(resultsArea + 1)", size: 17, point: CGPoint(x: 195, y: 684), parent: overlay)
        if let name = overlay.children.last as? SKLabelNode { fitLabel(name, width: 314) }
        let columns: [(String, CGFloat)] = [("Level", 55), ("Attempts", 137), ("Wins", 219), ("Shots left", 311)]
        for (heading, x) in columns { label(heading, size: 14, point: CGPoint(x: x, y: 644), parent: overlay) }
        for local in 0..<LevelCatalog.levelsPerArea {
            let index = resultsArea * LevelCatalog.levelsPerArea + local
            let result = progress.levelResults(index)
            let y = CGFloat(608 - local * 18)
            label("\(index + 1)", size: 15, point: CGPoint(x: 55, y: y), parent: overlay)
            label("\(progress.attempts(index))", size: 15, point: CGPoint(x: 137, y: y), parent: overlay)
            label("\(result.wins)", size: 15, point: CGPoint(x: 219, y: y), parent: overlay)
            label(result.wins > 0 ? "\(result.averageSaved)" : "—", size: 15, point: CGPoint(x: 311, y: y), parent: overlay)
        }
        let first = resultsArea * LevelCatalog.levelsPerArea
        let summary = CourtyardPlaySummary(results: (first..<first + LevelCatalog.levelsPerArea).map { progress.levelResults($0) })
        let stats = summary.runs == 0 ? "Finish a level to see your results" : "\(summary.runs) finished • \(summary.winPercent)% won • \(summary.averageSaved) shots left per win"
        let details = String(format: "%.1f boosters per game • %d levels played", summary.boostersPerRun, summary.playedLevels)
        for (index, line) in [stats, details, "Wins and averages reflect the current rules."].enumerated() {
            label(line, size: 13, point: CGPoint(x: 195, y: 233 - CGFloat(index) * 25), parent: overlay)
            if let text = overlay.children.last as? SKLabelNode { fitLabel(text, width: 314) }
        }
        if resultsArea > 0 {
            menuButton("Previous", name: "results-prev", point: CGPoint(x: 105, y: 136), parent: overlay, width: 156, height: 44)
        }
        if resultsArea < lastArea {
            menuButton("Next", name: "results-next", point: CGPoint(x: 285, y: 136), parent: overlay, width: 156, height: 44)
        }
        menuButton("Settings", name: "results-back", point: CGPoint(x: 195, y: 65), parent: overlay, height: 44)
    }

    func decorateMechanism() {
        let linkage = SKShapeNode(rectOf: CGSize(width: 52, height: 8), cornerRadius: 3)
        linkage.position = CGPoint(x: 237, y: 153)
        linkage.fillColor = UIColor(red: 0.83, green: 0.61, blue: 0.33, alpha: 1)
        FestivalStyle.finish(linkage, as: .brass)
        gameRoot.addChild(linkage)
        let wheelSupport = SKShapeNode(rectOf: CGSize(width: 9, height: 22), cornerRadius: 3)
        wheelSupport.position = CGPoint(x: 263, y: 159)
        wheelSupport.fillColor = linkage.fillColor
        FestivalStyle.finish(wheelSupport, as: .brass)
        gameRoot.addChild(wheelSupport)
        let wheel = SKNode()
        wheel.name = "handwheel"
        wheel.position = CGPoint(x: 263, y: 173)
        wheel.setScale(0.74)
        wheel.zPosition = 3
        let rim = SKShapeNode(circleOfRadius: 24)
        rim.fillColor = UIColor(red: 0.36, green: 0.23, blue: 0.18, alpha: 1)
        rim.strokeColor = UIColor(red: 1, green: 0.82, blue: 0.5, alpha: 1)
        FestivalStyle.finish(rim, as: .wood); rim.lineWidth = 3
        wheel.addChild(rim)
        let innerRim = SKShapeNode(circleOfRadius: 20)
        innerRim.fillColor = .clear; innerRim.strokeColor = FestivalStyle.brass.withAlphaComponent(0.42)
        innerRim.lineWidth = 1; wheel.addChild(innerRim)
        // Each bar crosses the hub. Drawing the opposite bar again doubles its edges.
        for index in 0..<3 {
            let spoke = SKShapeNode(rectOf: CGSize(width: 4, height: 37), cornerRadius: 2)
            spoke.zRotation = CGFloat(index) * .pi / 3
            spoke.fillColor = UIColor(red: 0.89, green: 0.69, blue: 0.4, alpha: 1)
            FestivalStyle.finish(spoke, as: .brass)
            spoke.zPosition = 0.1
            wheel.addChild(spoke)
        }
        // One grip breaks the sixfold symmetry so fast turns still read in the right direction.
        let grip = SKShapeNode(circleOfRadius: 3.5)
        grip.position = CGPoint(x: 0, y: 17)
        grip.fillColor = FestivalStyle.cream
        FestivalStyle.finish(grip, as: .brass)
        grip.zPosition = 0.2
        wheel.addChild(grip)
        let hub = SKShapeNode(circleOfRadius: 4)
        hub.zPosition = 0.2
        hub.fillColor = FestivalStyle.brass; FestivalStyle.finish(hub, as: .brass)
        wheel.addChild(hub)
        gameRoot.addChild(wheel)
        let cue = SKNode()
        cue.name = "cancel-cue"
        cue.isHidden = true
        cue.zPosition = 18
        cue.position = origin
        let ring = SKShapeNode(circleOfRadius: 48)
        ring.fillColor = UIColor.systemPink.withAlphaComponent(0.18)
        ring.strokeColor = .systemPink
        ring.lineWidth = 3
        cue.addChild(ring)
        label("Release to cancel", size: 13, point: CGPoint(x: 0, y: 90), parent: cue)
        gameRoot.addChild(cue)
    }

    func atlasTexture(_ name: String, index: Int) -> SKTexture {
        SKTexture(rect: CGRect(x: CGFloat(index % 3) / 3, y: index < 3 ? 0.5 : 0,
                               width: 1.0 / 3, height: 0.5), in: SKTexture(imageNamed: name))
    }

    func shotNode(_ kind: BubbleShot) -> SKNode {
        switch kind {
        case .color(let color): return bubble(color)
        case .rainbow: return bubbleArt(index: 5)
        case .bomb: return bubbleArt(index: 6)
        }
    }

    func bubbleArt(index: Int) -> SKSpriteNode {
        let cell = CGRect(x: CGFloat(index % 4) / 4 + 0.0125,
                          y: (index < 4 ? 0.5 : 0) + 0.025,
                          width: 0.225, height: 0.45)
        let texture = SKTexture(rect: cell, in: SKTexture(imageNamed: "festival-bubbles"))
        let sprite = SKSpriteNode(texture: texture, size: CGSize(width: 42, height: 42))
        let rim = SKShapeNode(circleOfRadius: CGFloat(BubbleGeometry.radius))
        rim.name = "bubble-rim"
        let contrast = progress.enabled(.contrast) || UIAccessibility.isDarkerSystemColorsEnabled
        rim.strokeColor = UIColor.white.withAlphaComponent(contrast ? 1 : 0.5)
        rim.lineWidth = contrast ? 2 : 1; rim.fillColor = .clear
        sprite.addChild(rim)
        return sprite
    }

    func iconButton(_ symbol: String, name: String, point: CGPoint) {
        let box = SKShapeNode(circleOfRadius: 27)
        box.position = point; gameRoot.addChild(box)
        box.fillColor = FestivalStyle.cream; box.strokeColor = FestivalStyle.brass; box.lineWidth = 2
        box.name = name; box.zPosition = 11
        box.isAccessibilityElement = true; box.accessibilityLabel = "Pause"
        box.accessibilityTraits = .button
        box.addChild(questIcon(symbol, size: 22, color: FestivalStyle.ink, bold: true))
    }

    func boosterButton(_ kind: BubbleShot, name: String, point: CGPoint) {
        let box = SKShapeNode(circleOfRadius: 25)
        box.position = point
        box.name = name
        // The bubble artwork is the button; the clear shape preserves its hit area.
        box.fillColor = .clear
        box.strokeColor = .clear
        box.lineWidth = 1.5
        box.addChild(shotNode(kind))
        let badge = SKShapeNode(rectOf: CGSize(width: 26, height: 20), cornerRadius: 8)
        finishControl(badge, color: FestivalStyle.ink)
        badge.position = CGPoint(x: 17, y: -12)
        box.addChild(badge)
        let count = SKLabelNode(fontNamed: FestivalStyle.controlFont)
        count.name = "count"
        count.fontSize = 12
        count.verticalAlignmentMode = .center
        count.position = badge.position
        box.addChild(count)
        gameRoot.addChild(box)
    }

    func decorateRail() {
        let assembly = SKNode(); assembly.name = "ceiling-rail"; gameRoot.addChild(assembly)
        let rail = SKShapeNode(rectOf: CGSize(width: 336, height: 15), cornerRadius: 5)
        rail.position = CGPoint(x: 195, y: rackRestY)
        rail.fillColor = UIColor(red: 0.58, green: 0.34, blue: 0.19, alpha: 1)
        FestivalStyle.finish(rail, as: .wood)
        assembly.addChild(rail)
        let mark = SKShapeNode(rectOf: CGSize(width: 79, height: 20), cornerRadius: 10)
        mark.fillColor = FestivalStyle.ink; mark.strokeColor = FestivalStyle.selection
        mark.position = rail.position; assembly.addChild(mark)
        for x in [CGFloat(-21), 0, 21] {
            let arrow = questIcon("chevron.down", size: 13, color: FestivalStyle.selection, bold: true)
            arrow.position.x = x; mark.addChild(arrow)
        }
        let press = FestivalPress()
        press.position = CGPoint(x: rail.position.x, y: 759)
        press.zPosition = -0.2
        gameRoot.addChild(press)
        press.setDepth(press.position.y - rackRestY - 6)
        for column in 0..<BubbleBoard.columns {
            let hook = SKShapeNode(rectOf: CGSize(width: 3, height: 10), cornerRadius: 1)
            hook.position = CGPoint(x: left + CGFloat(column) * radius * 2, y: 705)
            hook.fillColor = UIColor(red: 1, green: 0.84, blue: 0.58, alpha: 1)
            hook.strokeColor = .clear
            assembly.addChild(hook)
        }
        addDangerLine()
    }

    private func addDangerLine() {
        // Loss is tested at the bubble center. Its lower rim meets the upper edge of the limit.
        let limit = SKNode()
        limit.name = "festival-danger-line"
        limit.position.y = CGFloat(BubbleGeometry.lossLine - BubbleGeometry.radius)
        limit.zPosition = -1
        gameRoot.addChild(limit)
        let width = CGFloat(BubbleGeometry.sceneWidth)
        let red = UIColor(red: 0.51, green: 0.10, blue: 0.15, alpha: 1)
        let band = SKShapeNode(rect: CGRect(x: 0, y: -9, width: width, height: 9))
        band.fillColor = red.withAlphaComponent(0.32); band.strokeColor = .clear
        limit.addChild(band)
        let edge = SKShapeNode(rect: CGRect(x: 0, y: -3, width: width, height: 3))
        edge.fillColor = red; edge.strokeColor = .clear; limit.addChild(edge)
        let dashes = CGMutablePath()
        for x in stride(from: CGFloat(4), to: width - 8, by: 19) {
            dashes.move(to: CGPoint(x: x, y: -1.5)); dashes.addLine(to: CGPoint(x: x + 8, y: -1.5))
        }
        let marks = SKShapeNode(path: dashes)
        marks.strokeColor = .white; marks.lineWidth = 1.5; limit.addChild(marks)
        dangerPennant.path = CGPath(roundedRect: CGRect(x: 0, y: -22, width: 156, height: 22),
                                    cornerWidth: 5, cornerHeight: 5, transform: nil)
        dangerPennant.position = CGPoint(x: 9, y: -2)
        dangerPennant.strokeColor = FestivalStyle.cream
        limit.addChild(dangerPennant)
        let warning = questIcon("exclamationmark.octagon.fill", size: 15, color: FestivalStyle.cream)
        warning.position = CGPoint(x: 13, y: -11); dangerPennant.addChild(warning)
        dangerCaption.name = "danger-line-caption"; dangerCaption.fontSize = 14
        dangerCaption.fontColor = .white; dangerCaption.verticalAlignmentMode = .center
        dangerCaption.position = CGPoint(x: 88, y: -11); dangerPennant.addChild(dangerCaption)
        updateDangerLine()
    }

    private func updateDangerLine() {
        let lowest = lowestBubbleY
        let close = lowest <= CGFloat(BubbleGeometry.lossLine + 2 * BubbleGeometry.radius)
        for (cell, node) in nodes {
            let existing = node.childNode(withName: "danger-glow")
            guard close, point(cell).y == lowest else {
                existing?.removeFromParent()
                continue
            }
            guard existing == nil else { continue }
            // Draw above ice and wood. Leave the lower-right corner free for
            // quest badges and special bubbles.
            let marked = node.childNode(withName: "quest-badge-*") != nil || board.specials[cell] != nil
            let path = CGMutablePath()
            let endAngle: CGFloat = marked ? 1.52 : 1.82
            path.addArc(center: .zero, radius: 20, startAngle: .pi * 1.18, endAngle: .pi * endAngle, clockwise: false)
            let arc = SKShapeNode(path: path)
            arc.name = "danger-glow"; arc.zPosition = 4.5
            arc.lineCap = .round; arc.strokeColor = .systemRed; arc.lineWidth = 5
            let light = SKShapeNode(path: path)
            light.lineCap = .round; light.strokeColor = FestivalStyle.cream; light.lineWidth = 1.5
            arc.addChild(light); node.addChild(arc)
        }
        dangerCaption.text = crossedDangerLine ? "Limit crossed" : close ? "Clear low bubbles!" : "Level ends below"
        dangerPennant.fillColor = close ? UIColor(red: 0.64, green: 0.13, blue: 0.14, alpha: 1) : FestivalStyle.ink
    }

    func positionCeiling(animated: Bool) {
        let duration = animated && !FestivalStyle.quiet ? 0.3 : 0
        for (cell, node) in nodes {
            node.removeAction(forKey: "ceiling-position")
            if duration > 0 { node.run(.move(to: point(cell), duration: duration), withKey: "ceiling-position") }
            else { node.position = point(cell) }
        }
        let rail = gameRoot.childNode(withName: "ceiling-rail")
        rail?.removeAllActions()
        if duration > 0 { rail?.run(.moveTo(y: -CGFloat(ceilingOffset), duration: duration)) }
        else { rail?.position.y = -CGFloat(ceilingOffset) }
        if let press = gameRoot.childNode(withName: "festival-press") as? FestivalPress {
            let target = press.position.y - rackRestY + CGFloat(ceilingOffset) - 6
            let start = press.depth
            press.removeAction(forKey: "extend")
            if duration > 0 {
                press.run(.customAction(withDuration: duration) { node, elapsed in
                    (node as? FestivalPress)?.setDepth(start + (target - start) * min(1, elapsed / CGFloat(duration)))
                }, withKey: "extend")
            } else {
                press.setDepth(target)
            }
        }
        if duration > 0 {
            ceilingMoving = true
            gameRoot.run(.sequence([.wait(forDuration: duration), .run { [weak self] in self?.ceilingMoving = false }]), withKey: "ceiling-move")
        }
    }

    internal func closeMenu() {
        lastPressureFrame = nil
        puzzleInputReadyAt = ProcessInfo.processInfo.systemUptime + FestivalStyle.revealDuration
        glassHost?.reset(); gameRoot.isHidden = false
        childNode(withName: "outgoing-menu")?.removeFromParent()
        levelMenu?.removeFromParent()
        levelMenu = nil
        menuKind = "game"
        gameRoot.childNode(withName: "puzzle-coach")?.isHidden = false
        gameRoot.accessibilityElementsHidden = false
        gameRoot.isPaused = false
        FestivalStyle.reveal(gameRoot)
        updateControlLayout()
        showPracticeHint()
    }

    func showLives() {
        menuKind = "lives"
        let overlay = makeMenu(background: LevelCatalog.level(level).background)
        panel(width: 342, height: 358, point: CGPoint(x: 195, y: 450), parent: overlay)
        label(puzzleTitle + " • Tries", size: 24, point: CGPoint(x: 195, y: 580), parent: overlay)
        for index in 0..<LevelLives.capacity {
            let heart = questIcon("heart.fill", size: 29, color: .systemPink)
            heart.name = "life-heart-\(index)"; heart.position = CGPoint(x: 115 + CGFloat(index) * 40, y: 531); overlay.addChild(heart)
        }
        let count = SKLabelNode(fontNamed: "AvenirNext-Bold")
        count.name = "lives-count"; count.fontSize = 23; count.position = CGPoint(x: 195, y: 480); overlay.addChild(count)
        let timer = SKLabelNode(fontNamed: "AvenirNext-Medium")
        timer.name = "lives-countdown"; timer.fontSize = 19; timer.position = CGPoint(x: 195, y: 441); overlay.addChild(timer)
        let saved = progress.checkpoint
        let hasSave = saved?.level == level && (saved?.challenge ?? false) == challengeMode
        let tryAlreadyUsed = hasSave && saved?.hasStartedTry == true
        let help = paragraph("", y: 377, parent: overlay, width: 290)
        help.name = "lives-help"; help.fontSize = 16
        let verb = hasSave ? "Resume" : "Play"
        menuButton("\(verb) \(challengeMode ? "challenge" : "level") \(level + 1)", name: "lives-play", point: CGPoint(x: 195, y: 303), parent: overlay, width: 284, height: 50)
        overlay.childNode(withName: "lives-play")?.userData?["tryAlreadyUsed"] = tryAlreadyUsed
        menuButton("Levels", name: "lives-map", point: CGPoint(x: 195, y: 220), parent: overlay, height: 48)
        refreshLivesScreen()
    }

    func refreshLivesScreen() {
        guard menuKind == "lives", let overlay = levelMenu else { return }
        let now = Date()
        let state = progress.lives(for: level, challenge: challengeMode, now: now)
        let count = state.available == 1 ? "1 try ready" : "\(state.available) tries ready"
        (overlay.childNode(withName: "lives-count") as? SKLabelNode)?.text = count
        let countdown = overlay.childNode(withName: "lives-countdown") as? SKLabelNode
        countdown?.text = state.available < LevelLives.capacity ? "Next try in " + state.countdown(at: now) : nil
        let play = overlay.childNode(withName: "lives-play")
        let tryAlreadyUsed = play?.userData?["tryAlreadyUsed"] as? Bool == true
        play?.isHidden = state.available == 0 && !tryAlreadyUsed
        let help = overlay.childNode(withName: "lives-help") as? SKLabelNode
        if tryAlreadyUsed { help?.text = "Resume your saved puzzle without spending another try." }
        else if state.available == 0 { help?.text = "You can play another unlocked level while this try refills." }
        else { help?.text = "Your first shot uses one try." }
        for index in 0..<LevelLives.capacity { overlay.childNode(withName: "life-heart-\(index)")?.alpha = index < state.available ? 1 : 0.2 }
    }

    private func residentTexture(in area: Int) -> SKTexture? {
        if let host = FestivalHost.all.first(where: { $0.area == area }) {
            return atlasTexture("festival-hosts", index: host.portraitIndex)
        }
        return FestivalNeighbor.all.first { $0.area == area }.map { neighborTexture($0) }
    }

    // Story beats share the existing briefing. No additional dismissal or overlay
    // while aiming, and no new campaign progress for replays or daily puzzles.
    private func storyBeat() -> (project: FestivalProject, text: String)? {
        guard dailyPuzzle == nil, !challengeMode, briefingOrigin != "replays", progress.stars(level) == 0,
              let project = FestivalProject.forArea(level / LevelCatalog.levelsPerArea),
              let line = project.storyCue(level: level) else { return nil }
        return (project, line)
    }

    private func showLevelBriefing(restoring: Bool, quickPlay: Bool = false) {
        switch menuKind {
        case "title", "replays", "levels", "quest-detail", "challenge": briefingOrigin = menuKind
        case "game" where replayingForGoals && finished && !won: briefingOrigin = "replays"
        case "retry-prompt" where replayingForGoals: briefingOrigin = "replays"
        default: briefingOrigin = "levels"
        }
        briefingRestores = restoring
        let saved = restoring ? attemptCheckpoint : nil
        let definition = dailyPuzzle?.definition ?? LevelCatalog.level(level)
        let goal = saved.map { $0.goal ?? PuzzleGoal() } ?? definition.goal
        briefingGoal = goal.kind
        let budget = definition.shotLimit(challenge: challengeMode, restoring: saved)
        let context = Self.missionContext(level: level, goal: goal,
                                          campaign: dailyPuzzle == nil && !challengeMode,
                                          version: saved.map { $0.balanceVersion ?? 3 } ?? GameLevel.balanceVersion)
        let theme = context.theme
        let event = context.event == nil ? nil : theme
        let storyArt = event.flatMap { _ in FestivalProject.forArea(definition.area) }
            .flatMap { projectIllustration($0, fitting: CGSize(width: 300, height: 150)) }
        let previewBoard = saved?.board ?? definition.board
        briefingSpecials = [SpecialBubble.lantern, .riverPearl, .blossomSpark].filter {
            previewBoard.specials.values.contains($0) && !progress.hasLearned($0)
        }
        briefingObstacles = []
        var mechanicNotes: [String] = []
        // The finale's route tip teaches its special bubble. Keep the lesson on
        // the Play acknowledgment list, but only print separate hints for other kinds.
        let routeSpecials = Set(context.event?.specials.values.map { $0 } ?? [])
        let extraLessons = briefingSpecials.filter { !routeSpecials.contains($0) }
        if !extraLessons.isEmpty {
            mechanicNotes.append(extraLessons.count == 1 ? extraLessons[0].previewHint :
                extraLessons.map(\.compactPreviewHint).joined(separator: "\n"))
        }
        if !previewBoard.armor.isEmpty && !progress.hasLearnedObstacle("armor") {
            briefingObstacles.append("armor")
            if event == nil { mechanicNotes.append("Ice rings need two matches.") }
        }
        if event == nil && definition.isPrecision && !progress.hasLearnedObstacle("precision") {
            briefingObstacles.append("precision")
            mechanicNotes.append("Fewer shots: plan each match.")
        }
        let count = goal.remaining.count
        let noun = theme?.targetNoun(count: count) ?? goal.kind.targetNoun(count: count)
        let quantity = count == goal.total && count > 1 ? "all \(count)" : "\(count)"
        let mission: String
        if goal.kind == .clear { mission = "Clear every bubble" }
        else if theme != nil { mission = "Free \(count) \(noun)" }
        else if goal.kind == .lanterns { mission = "Rescue \(quantity) \(noun)" }
        else if goal.kind == .charms { mission = "Collect \(quantity) \(noun)" }
        else { mission = "Clear \(quantity) \(noun)" }

        // Older saves could mark "wood" after only seeing the parade's bank-shot tip.
        if !previewBoard.blockers.isEmpty && !progress.hasLearnedObstacle("wood-removal") {
            briefingObstacles.append("wood-removal")
            mechanicNotes.append(GameLevel.woodHint(canUseBomb: !challengeMode))
        }
        if let event {
            let lesson = "festival-event-\(level)"
            if !progress.hasLearnedObstacle(lesson) || briefingSpecials.contains(where: routeSpecials.contains) {
                mechanicNotes.append(event.retryTip)
                briefingObstacles.append(lesson)
            }
            if briefingObstacles.contains("armor") { mechanicNotes.append("Ice rings need two matches.") }
        } else if mechanicNotes.isEmpty, goal.kind != .clear, !progress.hasSeenObjective(goal.kind) {
            mechanicNotes.append("Match the center symbol or drop the marked bubble.")
        }
        let replayTarget = briefingOrigin == "replays" ? replayGoal(for: level) : nil
        if let mastery = replayTarget, mastery != .fiveStars {
            mechanicNotes.append(mastery == .noBoosters ? "Medal goal · Win without boosters." : "Medal goal · Make 3 matches after wall bounces.")
        } else if briefingOrigin == "replays" {
            mechanicNotes.append(PuzzleRating.fiveStarHint(budget: budget))
        }
        if briefingOrigin == "quest-detail", !challengeMode, dailyPuzzle == nil, let quest = selectedQuest,
           let goal = progress.adventure.activeStep(quest, level: level) {
            let task = saved?.play.satisfies(goal, for: quest) == true
                ? "Step done! Win this level to count it." : quest.instruction(step: progress.adventure.count(quest))
            mechanicNotes.append("Optional · " + task)
        }

        if let dailyPuzzle {
            let reward = progress.activities.completed(dailyPuzzle) ? "Rainbow already earned" : "Win a Rainbow"
            mechanicNotes.append(reward + " · New puzzle at midnight UTC")
        }

        // Home and Next level share one rule. The first puzzle teaches aiming
        // on the board. Later chapter openings and signature puzzles keep their art.
        let beat = saved == nil && briefingOrigin != "quest-detail" ? storyBeat() : nil
        let familiar = (level == 0 || beat == nil) && SignaturePuzzle.forLevel(level) == nil
        if quickPlay && familiar && mechanicNotes.isEmpty && replacedSave == nil &&
            dailyPuzzle == nil && !challengeMode && theme == nil {
            beginSelectedLevel(confirmed: true, readyTap: true)
            return
        }
        menuKind = "level-briefing"
        let overlay = makeMenu(background: definition.background)
        let veil = SKSpriteNode(color: UIColor.black.withAlphaComponent(0.58), size: size)
        veil.position = CGPoint(x: 195, y: 422); overlay.addChild(veil)
        // Measure the optional tips first so familiar puzzles have a shorter card.
        let summary = mechanicNotes.isEmpty ? nil : paragraph(mechanicNotes.joined(separator: "\n"), y: 0, parent: overlay)
        summary?.name = "briefing-objective-summary"
        summary?.fontSize = 16
        let artHeight: CGFloat = storyArt != nil ? 150 : beat != nil ? 88 : 64
        let maxNotes: CGFloat = 280 - artHeight
        if let summary {
            while summary.fontSize > 14 && summary.frame.height > maxNotes { summary.fontSize -= 0.5 }
        }
        let notesHeight: CGFloat = summary.map { ceil($0.frame.height) + 20 } ?? 0
        warnedSave = replacedSave
        replacementReadyAt = ProcessInfo.processInfo.systemUptime + 0.45
        let height = 310 + artHeight + notesHeight + (warnedSave == nil ? 0 : 56)
        let top = 422 + height / 2
        let card = panel(width: 342, height: height, point: CGPoint(x: 195, y: 422), parent: overlay)
        card.name = "level-briefing-card"
        let title = dailyPuzzle.map { "Daily puzzle · " + $0.difficulty }
            ?? (briefingOrigin == "replays" ? "Replay level \(level + 1)" : puzzleTitle)
        let signature = dailyPuzzle == nil && !challengeMode && (saved == nil || (saved?.balanceVersion ?? 0) >= 9)
            ? SignaturePuzzle.forLevel(level) : nil
        let heading = signature.map { title + " \u{2022} " + $0.title } ?? title
        label(heading, size: 25, point: CGPoint(x: 195, y: top - 39), parent: overlay)
        if let titleLabel = overlay.children.last as? SKLabelNode { fitLabel(titleLabel, width: 306) }
        let artCenter = CGPoint(x: 195, y: top - 59 - artHeight / 2)
        if let storyArt {
            storyArt.name = "briefing-story-illustration"
            storyArt.position = artCenter; overlay.addChild(storyArt)
        } else if let beat {
            let illustration: SKNode
            if let theme {
                illustration = questIcon(theme.targetSymbol, size: 50, color: FestivalStyle.selection)
            } else if let texture = residentTexture(in: beat.project.area) {
                illustration = SKSpriteNode(texture: texture, size: CGSize(width: 70, height: 70))
            } else {
                illustration = rescueObject(kind: goal.kind)
            }
            illustration.name = "briefing-story-portrait"
            illustration.position = CGPoint(x: 79, y: artCenter.y)
            overlay.addChild(illustration)
            let line = paragraph(beat.project.residentName + " · " + beat.text, y: artCenter.y, parent: overlay, width: 218)
            line.position.x = 235
            line.fontSize = 16
            line.fontColor = FestivalStyle.cream
            line.name = "briefing-story-line"
            while line.fontSize > 14 && line.frame.height > artHeight - 4 { line.fontSize -= 0.5 }
        } else {
            let icon = theme.map { questIcon($0.targetSymbol, size: 22, color: .systemYellow) } ?? rescueObject(kind: goal.kind)
            icon.name = "briefing-objective-icon"
            icon.position = artCenter; icon.setScale(2.5); overlay.addChild(icon)
        }
        let headingY = top - 94 - artHeight
        label(mission, size: 24, point: CGPoint(x: 195, y: headingY), parent: overlay)
        if let heading = overlay.children.last as? SKLabelNode { fitLabel(heading, width: 306) }
        overlay.children.last?.name = "briefing-mission-heading"
        if let summary {
            summary.position.y = headingY - 13 - notesHeight / 2
            summary.zPosition = 1
        }
        let shotsLeft = saved?.shots ?? budget
        let rules = dailyPuzzle != nil ? " • Free retries • No boosters" : challengeMode ? " • No boosters" : ""
        let shotText = "\(shotsLeft) " + (shotsLeft == 1 ? "shot" : "shots") + rules
        label(shotText, size: 16, point: CGPoint(x: 195, y: headingY - notesHeight - 39), parent: overlay)
        if let budgetLabel = overlay.children.last as? SKLabelNode {
            budgetLabel.name = "briefing-shot-budget"
            fitLabel(budgetLabel, width: 306)
        }
        let bottom = top - height
        if let savedName = warnedSave {
            let warning = paragraph("Replaces \(savedName) in progress.\nStars and rewards stay saved.",
                                    y: bottom + 177, parent: overlay, width: 304)
            warning.name = "replace-warning"; warning.fontSize = 15
            warning.fontColor = FestivalStyle.cream
        }
        let playTitle = warnedSave != nil ? "Replace & play" : saved?.hasStartedTry == true ? "Resume" : "Play"
        menuButton(playTitle, name: "briefing-play", point: CGPoint(x: 195, y: bottom + 114), parent: overlay, height: 54)
        let backTitle: String
        switch briefingOrigin {
        case "title": backTitle = "Back to home"
        case "replays": backTitle = "Back to replay goals"
        case "quest-detail": backTitle = "Back to quest"
        case "challenge": backTitle = "Back to challenge"
        default: backTitle = "Back to levels"
        }
        menuButton(warnedSave != nil ? "Keep saved puzzle" : dailyPuzzle != nil ? "Back to festival" : backTitle,
                   name: "briefing-back", point: CGPoint(x: 195, y: bottom + 46), parent: overlay, height: 44)
    }

    func beginSelectedLevel(confirmed: Bool = false, readyTap: Bool = false) {
        if !confirmed { showLevelBriefing(restoring: false); return }
        if dailyPuzzle == nil, !ProcessInfo.processInfo.arguments.contains(where: { $0.hasSuffix("-preview") }),
           progress.lives(for: level, challenge: challengeMode).available == 0 { showLives(); return }
        replayingForGoals = menuKind == "level-briefing" && briefingOrigin == "replays"
        hasStartedPuzzle = false
        closeMenu()
        hasStartedPuzzle = true
        startLevel()
        presentPuzzleIntroduction(readyTap: readyTap)
    }

    private func resumeSavedPuzzle(confirmed: Bool = false) {
        guard let saved = attemptCheckpoint else { showLevels(); return }
        let needsReadyTap = menuKind == "title" && !saved.hasStartedTry
        level = saved.level
        challengeMode = saved.challenge ?? false
        if !saved.hasStartedTry && !confirmed { showLevelBriefing(restoring: true); return }
        if dailyPuzzle == nil && !saved.hasStartedTry && progress.lives(for: level, challenge: challengeMode).available == 0 { showLives(); return }
        replayingForGoals = menuKind == "level-briefing" && briefingOrigin == "replays"
        hasStartedPuzzle = false
        closeMenu()
        hasStartedPuzzle = true
        startLevel(restoring: true)
        presentPuzzleIntroduction(readyTap: needsReadyTap)
    }

    private func presentPuzzleIntroduction(readyTap: Bool) {
        if let special = progress.nextSpecialLesson(in: board) {
            showSpecialHelp(special)
            return
        }
        guard readyTap || (!attemptCounted && !progress.tutorialSeen) else { return }
        awaitingReadyTap = readyTap
        let hint = panel(width: 312, height: 44, point: CGPoint(x: 195, y: 288), parent: gameRoot)
        hint.name = "puzzle-coach"; hint.zPosition = 16
        let message = readyTap ? "Tap to start" : "Drag to aim · Release to shoot"
        let context: String?
        if readyTap {
            context = "\(puzzleTitle) · \(currentMission?.hudTitle ?? puzzleGoal.kind.hudTitle)"
        } else if !progress.tutorialSeen { context = "Match 3 bubbles of the same color" }
        else { context = nil }
        if let context {
            menuText(context, at: CGPoint(x: 0, y: 9), size: 14, width: 292, color: FestivalStyle.selection, in: hint)
        }
        menuText(message, at: CGPoint(x: 0, y: context == nil ? 0 : -9),
                 size: 15, width: 292, color: .white, in: hint)
        hint.isAccessibilityElement = true
        hint.accessibilityLabel = (context.map { $0 + ". " } ?? "") + message
        if readyTap { hint.accessibilityTraits = .button }
    }

    @discardableResult
    internal func consumeReadyTap() -> Bool {
        guard awaitingReadyTap, !suspended, levelMenu == nil, !finished else { return false }
        awaitingReadyTap = false
        gameRoot.childNode(withName: "puzzle-coach")?.removeFromParent()
        puzzleInputReadyAt = ProcessInfo.processInfo.systemUptime + FestivalStyle.revealDuration
        if !progress.tutorialSeen { presentPuzzleIntroduction(readyTap: false) }
        return true
    }

    @discardableResult
    func paragraph(_ text: String, y: CGFloat, parent: SKNode, width: CGFloat = 300) -> SKLabelNode {
        let node = SKLabelNode(fontNamed: "AvenirNext-Medium")
        node.text = text
        node.fontSize = 18
        node.numberOfLines = 0
        node.preferredMaxLayoutWidth = width
        node.verticalAlignmentMode = .center
        node.position = CGPoint(x: 195, y: y)
        parent.addChild(node)
        return node
    }

    private var conversationBase: CGFloat { 282 }

    private func conversationButtons(_ title: String, action: String, back: String? = nil,
                                     previousLine: Bool = false, on overlay: SKNode) {
        if let back {
            menuButton(previousLine ? "Back" : "Close", name: back, point: CGPoint(x: 78, y: 107),
                       parent: overlay, width: 132, height: 56)
        }
        menuButton(title, name: action, point: CGPoint(x: back == nil ? 195 : 267, y: 107),
                   parent: overlay, width: 222, height: 56)
    }

    private func addSpeechBubble(name: String, role: String, words: String, below portraitBottom: CGFloat, to overlay: SKNode) {
        let bubble = SKShapeNode(rectOf: CGSize(width: 366, height: 150), cornerRadius: 20)
        bubble.name = "resident-speech"
        bubble.fillColor = FestivalStyle.cream; bubble.strokeColor = .clear
        bubble.position = CGPoint(x: 195, y: portraitBottom - 59)
        bubble.zPosition = 3
        overlay.addChild(bubble)

        let speaker = SKLabelNode(fontNamed: "AvenirNext-Bold")
        speaker.text = name; speaker.fontSize = 23; speaker.fontColor = FestivalStyle.ink
        speaker.verticalAlignmentMode = .center; speaker.position = CGPoint(x: 0, y: 52)
        bubble.addChild(speaker)
        let job = SKLabelNode(fontNamed: "AvenirNext-DemiBold")
        job.text = role; job.fontSize = 14; job.fontColor = FestivalStyle.teal
        job.verticalAlignmentMode = .center; job.position = CGPoint(x: 0, y: 28)
        fitLabel(job, width: 320)
        bubble.addChild(job)

        let line = paragraph(words, y: -26, parent: bubble, width: 320)
        line.name = "resident-speech-text"; line.position.x = 0
        line.horizontalAlignmentMode = .center; line.lineBreakMode = .byWordWrapping
        line.fontColor = FestivalStyle.ink
        while line.frame.height > 78 && line.fontSize > 16 { line.fontSize -= 0.5 }
        // Center the text as a group without moving the card or its controls.
        let lift = (min(78, line.frame.height) - 78) / 2
        speaker.position.y += lift
        job.position.y += lift
        line.position.y += job.frame.minY - 8 - line.frame.maxY
    }

    internal func showHost(_ host: FestivalHost) {
        guard progress.hostIsAvailable(host) else {
            status.text = "Reach level \(host.area * LevelCatalog.levelsPerArea + 1) to meet \(host.name)"
            return
        }
        if menuKind != "host" { returnMenu = menuKind }
        if menuKind != "host" || introHost?.id != host.id { dialoguePage = 0 }
        introHost = host
        menuKind = "host"
        let overlay = makeMenu(background: LevelCatalog.areas[host.area].background)
        let status = progress.festivalProject(area: host.area)
        if let status {
            addVisitArt(status: status, portrait: atlasTexture("festival-hosts", index: host.portraitIndex),
                        id: host.id, bottom: conversationBase, to: overlay)
        }
        let returning = progress.hasMet(host)
        let update = status?.returningGreeting
        let message = returning ? (update ?? host.greeting) : host.introduction[dialoguePage]
        addSpeechBubble(name: host.name, role: host.role, words: message, below: conversationBase, to: overlay)
        let lastPage = returning || dialoguePage == host.introduction.count - 1
        conversationButtons(lastPage ? "Done" : "Next", action: "dialogue-next", back: returning || host.introduction.count == 1 ? nil : "dialogue-back",
                            previousLine: dialoguePage > 0, on: overlay)
    }

    func finishIntroduction() {
        if let host = introHost { progress.markMet(host) }
        introHost = nil
        restoreMenu()
    }

    func restoreMenu() {
        switch returnMenu {
        case "title": showTitle()
        case "festival": showFestival()
        case "players": showPlayers()
        case "levels": showLevels()
        case "festival-hub": showFestivalHub(area: mapArea)
        case "neighbors": showNeighbors()
        case "settings": showSettings()
        case "game-menu": showGameMenu()
        default: closeMenu()
        }
    }

    func showSettings() {
        menuKind = "settings"
        let overlay = makeMenu(background: LevelCatalog.areas[level / LevelCatalog.levelsPerArea].background)
        let card = panel(width: 350, height: 634, point: CGPoint(x: 195, y: 457), parent: overlay)
        label("Settings", size: 29, point: CGPoint(x: -83, y: 271), parent: card)
        menuButton(progress.soundMuted ? "Unmute" : "Mute all", name: "quick-sound",
                   point: CGPoint(x: 94, y: 271), parent: card, width: 124, height: 44)
        addVolumeRow(.music, y: 227, to: card)
        addVolumeRow(.effects, y: 145, to: card)
        for (index, setting) in [GameSetting.vibration, .guide, .contrast, .leftHand, .glass].enumerated() {
            menuButton("\(setting.title): \(progress.enabled(setting) ? "On" : "Off")", name: "setting-\(setting.rawValue)",
                       point: CGPoint(x: 0, y: 41 - CGFloat(index) * 50), parent: card, width: 312, height: 48)
        }
        refreshGlassSettingExplanation()
        menuButton("How to play", name: "tutorial", point: CGPoint(x: -81, y: -220), parent: card, width: 154, height: 48)
        menuButton("Play history", name: "play-results", point: CGPoint(x: 81, y: -220), parent: card, width: 154, height: 48)
        let paused = returnMenu == "game-menu"
        menuButton("About & privacy", name: "about", point: CGPoint(x: paused ? -81 : 0, y: -278),
                   parent: card, width: paused ? 154 : 312, height: 48)
        if paused {
            menuButton("Restart puzzle", name: "game-restart", point: CGPoint(x: 81, y: -278), parent: card, width: 154, height: 48)
        }
        menuButton(paused ? "Back to pause" : "Home", name: paused ? "back" : "home",
                   point: CGPoint(x: 195, y: 81), parent: overlay, width: 224, height: 52)
    }

    internal func refreshGlassSettingExplanation() {
        guard menuKind == "settings",
              let row = levelMenu?.childNode(withName: "//setting-\(GameSetting.glass.rawValue)"),
              let title = row.children.first as? SKLabelNode else { return }
        row.childNode(withName: "glass-override-note")?.removeFromParent()
        title.position.y = 0
        guard progress.enabled(.glass) else { return }
        let reason: String
        if progress.enabled(.contrast) { reason = "Paused by High contrast" }
        else if UIAccessibility.isReduceTransparencyEnabled { reason = "Paused by Reduce Transparency" }
        else if UIAccessibility.isDarkerSystemColorsEnabled { reason = "Paused by Increase Contrast" }
        else { return }
        title.position.y = 8
        let note = SKLabelNode(fontNamed: "AvenirNext-DemiBold")
        note.name = "glass-override-note"; note.text = reason
        note.fontSize = 12; note.fontColor = FestivalStyle.cream
        note.horizontalAlignmentMode = .left; note.verticalAlignmentMode = .center
        note.position = CGPoint(x: title.position.x, y: -10)
        fitLabel(note, width: 224)
        row.addChild(note)
    }

    private func addVolumeRow(_ setting: GameSetting, y: CGFloat, to card: SKNode) {
        let music = setting == .music
        let selected = progress.enabled(setting) ? progress.volumeStep(music: music) : 0
        label(setting.title, size: 17, point: CGPoint(x: -152, y: y), parent: card)
        (card.children.last as? SKLabelNode)?.horizontalAlignmentMode = .left
        let strip = SKShapeNode(rectOf: CGSize(width: 324, height: 44), cornerRadius: 12)
        finishControl(strip, color: FestivalStyle.ink)
        strip.position.y = y - 32; card.addChild(strip)
        for step in 0...5 {
            let option = SKShapeNode(rectOf: CGSize(width: 54, height: 44), cornerRadius: 9)
            option.name = "volume-\(music ? "music" : "effects")-\(step)"
            option.userData = ["isControl": true] as NSMutableDictionary
            option.isAccessibilityElement = true
            option.accessibilityLabel = setting.title + (step == 0 ? " off" : " \(step * 20) percent")
            option.accessibilityTraits = step == selected ? [.button, .selected] : .button
            option.position.x = CGFloat(step) * 54 - 135
            if step == selected {
                finishControl(option, color: FestivalStyle.jade, selected: true)
            } else {
                option.fillColor = .clear; option.strokeColor = .clear
            }
            strip.addChild(option)
            label(step == 0 ? "Off" : "\(step * 20)%", size: 15, point: .zero, parent: option)
            if let text = option.children.first as? SKLabelNode {
                text.fontName = step == selected ? FestivalStyle.controlFont : "AvenirNext-Bold"
                text.verticalAlignmentMode = .center
            }
        }
    }

    func showTutorial() {
        menuKind = "tutorial"
        let overlay = makeMenu(background: "festival-courtyard")
        let titles = ["Aim and pop", "Try a wall bounce", "A little extra help", "Festival surprises"]
        let bodies = ["Match 3 or more bubbles of the same color. Drag to aim and release to shoot. Drag back down to cancel. Tap the goal at the top to check what you need to win.",
                      "Bounce shots off the side walls. Pop a group to drop bubbles hanging from it. The press moves the board down. Keep hanging bubbles above the red line or the level ends.",
                      "Tap the bubble by your helper to swap. Hold Rainbow or Bomb to learn what it does. Tap a booster to select it, then shoot. Tap it again to cancel."]
        panel(width: 342, height: 440, point: CGPoint(x: 195, y: 465), parent: overlay)
        label(titles[tutorialPage], size: 26, point: CGPoint(x: 195, y: 632), parent: overlay)
        if tutorialPage == 3 {
            let rescue = bubble(2)
            addTargetBadge(to: rescue, kind: .lanterns)
            let examples: [(SKNode, String)] = [
                (rescue, "Rescue a lantern: match the center symbol or drop its bubble."),
                (bubble(1, special: .lantern), "Striped lantern: match its bubble to clear the row."),
                (bubble(2, special: .riverPearl), "River pearl: match its bubble to get one shot back."),
                (bubble(0, special: .blossomSpark), "Blossom spark: match its bubble to pop nearby bubbles.")
            ]
            for (index, example) in examples.enumerated() {
                let y = CGFloat(566 - 72 * index)
                example.0.position = CGPoint(x: 72, y: y)
                overlay.addChild(example.0)
                let text = paragraph(example.1, y: y, parent: overlay, width: 234)
                text.fontSize = 16; text.horizontalAlignmentMode = .left; text.position.x = 106
                text.lineBreakMode = .byWordWrapping
            }
        } else {
            for index in 0..<3 {
                let node = tutorialPage == 2 ? shotNode(index == 0 ? .rainbow : index == 1 ? .bomb : .color(1)) : bubble(0)
                node.position = CGPoint(x: 137 + CGFloat(index) * 58, y: 550)
                overlay.addChild(node)
            }
            paragraph(bodies[tutorialPage], y: 410, parent: overlay)
        }
        label("\(tutorialPage + 1)/4", size: 16, point: CGPoint(x: 195, y: 286), parent: overlay)
        menuButton(tutorialPage == 3 ? "Done" : "Next", name: "tutorial-next", point: CGPoint(x: 195, y: 181), parent: overlay)
        if tutorialPage < 3 {
            menuButton("Done", name: "tutorial-skip", point: CGPoint(x: 195, y: 109), parent: overlay, width: 132)
        }
    }

    func finishTutorial() {
        progress.tutorialSeen = true
        showSettings()
    }

    func showMapBuddies() {
        menuKind = "map-buddies"
        let overlay = makeMenu(background: LevelCatalog.areas[mapArea].background)
        let picker = panel(width: 360, height: 662, point: CGPoint(x: 195, y: 439), parent: overlay)
        picker.fillColor = FestivalStyle.ink
        menuText("My team", at: CGPoint(x: 195, y: 735), size: 27, width: 316, color: .white, in: overlay)
        menuText("Choose one guide and one animal helper.", at: CGPoint(x: 195, y: 704),
                 size: 15, width: 318, color: .white, in: overlay)

        let pending = progress.pendingTeammates
        // Each tab shows the current choice even while browsing the other role.
        for kind in [Companion.Kind.human, .animal] {
            let guide = kind == .human
            let member = progress.selected(kind)
            let active = kind == teamKind
            let title = guide ? "Guides" : "Animal helpers"
            let tab = menuSurface(guide ? "team-guides" : "team-helpers", title,
                                  at: CGPoint(x: guide ? 110 : 280, y: 644), width: 160, height: 76, in: overlay)
            finishControl(tab, color: active ? FestivalStyle.jade : FestivalStyle.slate, selected: active)
            tab.accessibilityTraits = active ? [.button, .selected] : .button
            let hasNew = pending.contains { $0.kind == kind }
            tab.accessibilityValue = member.name + (hasNew ? ", new choices available" : "")
            if hasNew && !active { newTeamDot(at: CGPoint(x: -30, y: 22), in: tab) }
            tab.accessibilityHint = guide ? "Choose a guide" : "Choose an animal helper"
            let photo = SKSpriteNode(texture: companionTexture(member, frame: 0))
            photo.setScale(44 / max(1, photo.size.width, photo.size.height))
            photo.position.x = -51
            tab.addChild(photo)
            menuText(title, at: CGPoint(x: 21, y: 12), size: 16, width: 102, color: .white, in: tab)
            menuText(member.name, at: CGPoint(x: 21, y: -12), size: 14, width: 102, color: FestivalStyle.cream, in: tab)
        }
        let hint = teamKind == .human ? "Your guide aims the cannon." : "Your animal helper loads the bubbles."
        menuText(hint, at: CGPoint(x: 195, y: 580), size: 16, width: 320, color: .white, in: overlay)
        let members = Companion.all.filter { $0.kind == teamKind }.sorted { $0.unlockAfter < $1.unlockAfter }
        let current = progress.selected(teamKind)
        for (index, friend) in members.enumerated() {
            let row = index / 3
            let columns = min(3, members.count - row * 3)
            let x = 195 + (CGFloat(index % 3) - CGFloat(columns - 1) / 2) * 112
            let y = CGFloat(503 - row * 114)
            let tile = menuSurface("friend-" + friend.id, friend.name, at: CGPoint(x: x, y: y),
                                   width: 102, height: 104, in: overlay)
            let available = progress.unlocked(friend)
            let selected = current.id == friend.id
            let fresh = !selected && pending.contains { $0.id == friend.id }
            tile.accessibilityValue = available ? (fresh ? "New" : nil) : "Locked"
            tile.accessibilityHint = available ? (teamKind == .animal ? "Choose this helper" : "Choose this guide") : "View unlock requirements"
            tile.accessibilityTraits = selected ? [.button, .selected] : .button
            finishControl(tile, color: available ? FestivalStyle.jade : FestivalStyle.slate, selected: selected)
            let portrait = SKSpriteNode(texture: companionTexture(friend, frame: 0))
            portrait.setScale(64 / max(1, portrait.size.width, portrait.size.height))
            portrait.position.y = 11; portrait.alpha = available ? 1 : 0.46
            tile.addChild(portrait)
            if selected || !available {
                let badge = SKShapeNode(circleOfRadius: 11)
                badge.fillColor = selected ? FestivalStyle.selection : FestivalStyle.ink
                badge.strokeColor = .clear; badge.position = CGPoint(x: 35, y: 34)
                badge.addChild(questIcon(selected ? "checkmark" : "lock.fill", size: 14,
                                         color: selected ? FestivalStyle.ink : .white, bold: true))
                tile.addChild(badge)
            } else if fresh {
                let badge = SKShapeNode(rectOf: CGSize(width: 34, height: 18), cornerRadius: 8)
                badge.name = "new-teammate"
                badge.fillColor = FestivalStyle.selection; badge.strokeColor = FestivalStyle.ink
                badge.position = CGPoint(x: 29, y: 38)
                menuText("New", at: .zero, size: 12, width: 30, in: badge)
                tile.addChild(badge)
            }
            menuText(friend.name, at: CGPoint(x: 0, y: -34), size: 14, width: 94, color: .white, in: tile)
        }
        menuButton("Pins", name: "accessories", point: CGPoint(x: 109, y: 164), parent: overlay, width: 154, height: 52)
        menuButton("Done", name: "map-buddies-close", point: CGPoint(x: 281, y: 164), parent: overlay, width: 154, height: 52)
    }

    func showEnding() {
        menuKind = "ending"
        let overlay = makeMenu(background: "festival-dusk")
        overlay.children.first?.zPosition = -1
        let preview = ProcessInfo.processInfo.arguments.contains("--ending-preview")
        let gifts = FestivalProject.all.filter { preview || progress.hasSouvenir(area: $0.area) }
        let header = panel(width: 346, height: 108, point: CGPoint(x: 195, y: 715), parent: overlay)
        menuText("The Grand Festival", at: CGPoint(x: 0, y: 22), size: 30, width: 314, color: .white, in: header)
        let stats = "\(gifts.count)/\(FestivalProject.all.count) neighborhoods  ·  \(progress.totalStars)/\(LevelCatalog.maximumStars) stars"
        menuText(stats, at: CGPoint(x: 0, y: -20), size: 16, width: 312, color: FestivalStyle.cream, in: header)

        // Only earned mementos and their residents appear in the reunion.
        for (index, project) in gifts.enumerated() {
            let token = souvenirArt(project.keepsake, size: 28)
            let offset = CGFloat(index) - CGFloat(gifts.count - 1) / 2
            token.position = CGPoint(x: 195 + offset * 32, y: 612 + offset * offset * 0.7)
            token.isAccessibilityElement = true
            token.accessibilityLabel = project.keepsake.title + " from " + project.residentName
            overlay.addChild(token)
            if !FestivalStyle.quiet {
                token.alpha = 0
                token.run(.sequence([.wait(forDuration: Double(index) * 0.07), .fadeIn(withDuration: 0.2)]))
            }
        }
        let guests = gifts.filter { [0, 1, 2, 7, 10].contains($0.area) }
        for (index, guest) in guests.enumerated() {
            guard let texture = residentTexture(in: guest.area) else { continue }
            let frame = SKShapeNode(circleOfRadius: 31)
            frame.name = "festival-guest-\(guest.area)"
            frame.position = CGPoint(x: 195 + (CGFloat(index) - CGFloat(guests.count - 1) / 2) * 69, y: 551)
            frame.fillColor = FestivalStyle.cream; frame.strokeColor = FestivalStyle.brass; frame.lineWidth = 2
            frame.isAccessibilityElement = true; frame.accessibilityLabel = guest.residentName
            let crop = SKCropNode()
            let mask = SKShapeNode(circleOfRadius: 30)
            mask.fillColor = .white; mask.strokeColor = .clear
            crop.maskNode = mask
            let portrait = SKSpriteNode(texture: texture, size: CGSize(width: 60, height: 60))
            portrait.position.y = -2
            crop.addChild(portrait); frame.addChild(crop); overlay.addChild(frame)
        }
        let guide = progress.selected(.human)
        let helper = progress.selected(.animal)
        for friend in [guide, helper] {
            let animal = friend.kind == .animal
            let texture = companionTexture(friend, frame: 0)
            let sprite = SKSpriteNode(texture: texture)
            let source = texture.size()
            let scale = min(140 / max(1, source.width), (animal ? 131 : 178) / max(1, source.height))
            sprite.size = CGSize(width: source.width * scale, height: source.height * scale)
            sprite.anchorPoint = CGPoint(x: 0.5, y: 0)
            sprite.name = "ending-team-" + friend.id
            sprite.position = CGPoint(x: animal ? 268 : 122, y: 305)
            let shadow = SKShapeNode(ellipseOf: CGSize(width: sprite.size.width * 0.9, height: 12))
            shadow.position = sprite.position
            shadow.fillColor = FestivalStyle.shadow; shadow.strokeColor = .clear
            overlay.addChild(shadow)
            addTeamPin(to: sprite, animal: animal)
            overlay.addChild(sprite)
        }
        if gifts.contains(where: { $0.keepsake == .pinwheel }) {
            let wheel = courtyardPinwheel(color: pinwheelColor)
            wheel.name = "ending-pinwheel"
            wheel.position = CGPoint(x: 30, y: 394)
            wheel.setScale(1.3); overlay.addChild(wheel)
        }
        if gifts.contains(where: { $0.keepsake == .kite }) {
            let kite = souvenirArt(.kite, size: 44)
            kite.position = CGPoint(x: 362, y: 408)
            overlay.addChild(kite)
            if !FestivalStyle.quiet {
                let drift = SKAction.moveBy(x: -6, y: 12, duration: 1.8)
                drift.timingMode = .easeInEaseOut
                kite.run(.repeatForever(.sequence([drift, drift.reversed()])))
            }
        }
        let thanks = panel(width: 344, height: 96, point: CGPoint(x: 195, y: 243), parent: overlay)
        menuText(guide.name + " & " + helper.name, at: CGPoint(x: 0, y: 20), size: 20,
                 width: 314, color: FestivalStyle.selection, in: thanks).name = "ending-team"
        let line = gifts.count == FestivalProject.all.count
            ? "You brought all eleven neighborhoods together!" : "Thank you for bringing the festival to life!"
        menuText(line, at: CGPoint(x: 0, y: -17), size: 15, width: 316, color: .white, in: thanks)
        menuButton("Explore again", name: "start-adventure", point: CGPoint(x: 195, y: 145), parent: overlay)
        menuButton("Home", name: "home", point: CGPoint(x: 195, y: 77), parent: overlay, width: 150)

        guard gifts.contains(where: { $0.keepsake == .spark }), !FestivalStyle.quiet else { return }
        let fireworks = SKAction.sequence([.run { [weak self, weak overlay] in
            guard let self, let overlay else { return }
            let center = CGPoint(x: Bool.random() ? 33 : 355, y: 486)
            for i in 0..<12 {
                let spark = SKShapeNode(circleOfRadius: 2)
                spark.fillColor = self.palette[i % 5]; spark.strokeColor = .clear
                spark.position = center; spark.zPosition = -0.5
                overlay.addChild(spark)
                let angle = CGFloat(i) * .pi / 6
                spark.run(.sequence([.group([.moveBy(x: cos(angle) * 28, y: sin(angle) * 28, duration: 0.8),
                                             .fadeOut(withDuration: 0.8)]), .removeFromParent()]))
            }
        }, .wait(forDuration: 1.4)])
        overlay.run(.repeatForever(fireworks))
    }

    internal func handleMenu(_ incomingNames: [String]) {
        if menuKind == "settings", incomingNames.contains("about") {
            requestAbout?()
            return
        }
        if ["title", "levels", "festival-hub", "collection"].contains(menuKind) {
            if incomingNames.contains("all-levels") { if menuKind != "levels" { showLevelPage(area: mapArea) }; return }
            if incomingNames.contains("nav-play") { if menuKind != "title" { showTitle() }; return }
            if incomingNames.contains("nav-collection") { if menuKind != "collection" { showCollection() }; return }
            if incomingNames.contains("nav-festival") { if menuKind != "festival-hub" { showFestivalHub(area: mapArea) }; return }
        }
        if menuKind == "festival-hub" {
            if incomingNames.contains("festival-progress") { showFestivalProject(area: mapArea); return }
            if incomingNames.contains("festival-quests") {
                let quests = FestivalQuest.all.filter { $0.area == mapArea && progress.adventure.available($0, unlockedLevel: progress.unlockedLevel) }
                let gifts = quests.filter { progress.adventure.hasPendingReward($0) }
                if gifts.count == 1, let gift = gifts.first { showQuest(gift) }
                else if quests.count == 1 { showQuest(quests[0]) }
                else { showQuests(area: mapArea) }
                return
            }
        }
        if handleProjectMenu(incomingNames) { return }
        if handleActivityMenu(incomingNames) { return }
        if menuKind == "level-briefing" {
            if incomingNames.contains("briefing-play") {
                if dailyPuzzle != nil && refreshDailyMenuIfNeeded() { return }
                guard warnedSave == replacedSave else { showTitle(); return }
                if !briefingRestores && dailyPuzzle == nil && progress.lives(for: level, challenge: challengeMode).available == 0 {
                    showLives(); return
                }
                progress.markObjectiveSeen(briefingGoal); progress.hasSeenTriesHelp = true
                for special in briefingSpecials { progress.markLearned(special) }
                for obstacle in briefingObstacles { progress.learnObstacle(obstacle) }
                profiles.persistActive()
                if briefingRestores { resumeSavedPuzzle(confirmed: true) }
                else { beginSelectedLevel(confirmed: true) }
            } else if incomingNames.contains("briefing-back") {
                if dailyPuzzle != nil { showFestivalHub(area: mapArea) }
                else if briefingOrigin == "quest-detail", let selectedQuest { showQuest(selectedQuest) }
                else if briefingOrigin == "challenge" { showChallenge() }
                else if briefingOrigin == "title" { showTitle() }
                else if briefingOrigin == "replays" { showAlbum() }
                else { showLevelPage(area: level / LevelCatalog.levelsPerArea) }
            }
            return
        }
        let names = menuKind == "map-buddies" ? FestivalMenuTargets.buddies(incomingNames) : incomingNames
        if menuKind == "game-menu", names.contains("pause-objective") { showObjectives(); return }
        if wheelSpinning { return }
        if let token = names.first(where: { $0.hasPrefix("preview-companion-") }),
           let companion = Companion.all.first(where: { "preview-companion-" + $0.id == token }) {
            previewReturnMenu = menuKind; showCompanionPreview(companion); return
        }
        if menuKind == "companion-preview" {
            if names.contains("preview-back") {
                if previewReturnMenu == "courtyard-welcome", let area = courtyardWelcomeArea { showCourtyardWelcome(area: area, action: courtyardWelcomeAction) }
                else if previewReturnMenu == "map-buddies" { showMapBuddies() }
                else { showLevels() }
            }
            return
        }
        if menuKind == "buddy-welcome", !names.contains("buddy-choose"), !names.contains("buddy-later") { dismissCelebrationEffects(); return }
        if menuKind == "courtyard-welcome" {
            if names.contains("courtyard-welcome-back") { courtyardWelcomeArea = nil; showTitle(); return }
            guard names.contains("courtyard-welcome-explore"), let area = courtyardWelcomeArea else { return }
            progress.markCourtyardWelcomed(area)
            if let host = FestivalHost.all.first(where: { $0.area == area }) { progress.markMet(host) }
            else if let neighbor = FestivalNeighbor.all.first(where: { $0.area == area }) { progress.markMet(neighbor) }
            profiles.persistActive()
            courtyardWelcomeArea = nil
            mapArea = area
            if courtyardWelcomeAction == "play" { beginSelectedLevel() }
            else if courtyardWelcomeAction == "resume" { resumeSavedPuzzle() }
            else { showLevels() }
            return
        }
        if names.contains("lives-play") {
            guard menuKind == "lives", levelMenu?.childNode(withName: "lives-play")?.isHidden == false else { return }
            let saved = progress.checkpoint
            if saved?.level == level && (saved?.challenge ?? false) == challengeMode { resumeSavedPuzzle() }
            else { beginSelectedLevel() }
            return
        }
        if names.contains("lives-map") { mapArea = level / LevelCatalog.levelsPerArea; showLevels(); return }
        if names.contains("result-play") {
            guard levelMenu == nil, gameRoot.childNode(withName: "//result-play") != nil else { return }
            advanceCampaignPuzzle(); return
        }
        if names.contains("result-next") {
            guard levelMenu == nil, gameRoot.childNode(withName: "result") != nil else { return }
            continueAfterResult(); return
        }
        if names.contains("dialogue-back"), let host = introHost {
            if dialoguePage > 0 { dialoguePage -= 1; showHost(host) }
            else { introHost = nil; restoreMenu() }
            return
        }
        if names.contains("neighbor-back") { showNeighbors(); return }
        if names.contains("quest-dialogue-back") {
            if continueToQuestCelebration() { return }
            if questReturnMenu == "quests" { showQuests(area: questArea) }
            else { showFestivalHub(area: questArea) }
            return
        }
        if names.contains("album-open") { albumTab = "souvenirs"; albumPage = 0; albumArea = mapArea; albumSelection = mapArea; showAlbum(); return }
        if menuKind == "levels", names.contains("replay-open") {
            albumTab = "replay"; albumArea = mapArea; albumPage = 0
            replayFilter = progress.replayLevels(area: mapArea, filter: .stars).isEmpty ? .all : .stars
            showAlbum(); return
        }
        if names.contains("album-back") {
            if menuKind == "replays" { showLevelPage(area: albumArea) }
            else { showCollection() }
            return
        }
        if names.contains("album-prev") { turnAlbumPage(by: -1); return }
        if names.contains("album-next") { turnAlbumPage(by: 1); return }
        if menuKind == "album", let tab = names.first(where: { ["album-tab-souvenirs", "album-tab-cast"].contains($0) }) {
            albumTab = String(tab.dropFirst(10)); albumPage = 0; showAlbum(); return
        }
        if menuKind == "replays", let value = names.first(where: { $0.hasPrefix("album-filter-") }),
           let filter = ReplayFilter(rawValue: String(value.dropFirst(13))) {
            replayFilter = filter; albumPage = 0; showAlbum(); return
        }
        if let value = names.first(where: { $0.hasPrefix("album-souvenir-") }), let area = Int(value.dropFirst(15)) { albumSelection = area; showAlbum(); return }
        if names.contains("quick-sound"), ["game-menu", "settings"].contains(menuKind) {
            progress.toggleSound()
            if menuKind == "settings" { showSettings() } else { showGameMenu() }
            return
        }
        if names.contains("game-resume") { closeMenu(); return }
        if names.contains("game-map") {
            if dailyPuzzle != nil { showFestivalHub(area: mapArea) }
            else { showLevelPage(area: level / LevelCatalog.levelsPerArea) }
            return
        }
        if names.contains("game-restart") { showRetryPrompt(); return }
        if menuKind == "map-buddies" {
            if names.contains("home") { showTitle(); return }
            if names.contains("map-buddies-close") {
                progress.acknowledgeTeamPage(teamKind)
                showCollection(); return
            }
            if names.contains("team-guides") || names.contains("team-helpers") {
                let kind: Companion.Kind = names.contains("team-guides") ? .human : .animal
                if teamKind != kind {
                    progress.acknowledgeTeamPage(teamKind)
                    teamKind = kind; showMapBuddies()
                }
                return
            }
            if !names.contains("accessories") && !names.contains(where: { $0.hasPrefix("friend-") }) { return }
        }
        if names.contains("play-results") { resultsArea = (returnMenu == "game-menu" ? level : progress.currentLevel) / LevelCatalog.levelsPerArea; showPlayResults(); return }
        if names.contains("results-back") { showSettings(); return }
        if names.contains("results-prev") { resultsArea = max(0, resultsArea - 1); showPlayResults(); return }
        if names.contains("results-next") { resultsArea += 1; showPlayResults(); return }
        if menuKind == "title", names.contains("profile-picker") {
            playersPage = (profiles.players.firstIndex { $0.id == profiles.active.id } ?? 0) / 4
            showPlayers(); return
        }
        if names.contains("players-prev") { playersPage = max(0, playersPage - 1); showPlayers(); return }
        if names.contains("players-next") { playersPage += 1; showPlayers(); return }
        if menuKind == "players", names.contains("manage-profile") { showProfileManagement(); return }
        if menuKind == "profile-management" {
            if names.contains("profiles-back") { showPlayers() }
            else if names.contains("player-rename") { namePlayer(rename: true) }
            else if names.contains("delete-profile") { showProfileManagement(confirmDelete: true) }
            return
        }
        if menuKind == "delete-confirm" {
            if names.contains("erase-back") { showProfileManagement(); return }
            guard names.contains("confirm-erase-\(profiles.active.id)") else { return }
            do {
                try profiles.deleteActiveProfile()
                loadActivePlayer()
            } catch {
                showPlayers(message: "Couldn’t delete the profile. Try again.")
            }
            return
        }
        if names.contains("player-create") { namePlayer(rename: false); return }
        if let name = names.first(where: { $0.hasPrefix("player-") }) { enterPlayer(String(name.dropFirst(7))); return }
        if names.contains("festival-menu") { showFestival(); return }
        if names.contains("wheel-return") { showWheel(); return }
        if names.contains("new-buddy"), let buddy = progress.pendingBuddy { showBuddyWelcome(buddy); return }
        if menuKind == "buddy-welcome", names.contains("buddy-choose") || names.contains("buddy-later") {
            guard let buddy = welcomedCompanion else { return }
            if names.contains("buddy-choose") { progress.select(buddy) }
            progress.welcome(buddy)
            welcomedCompanion = nil
            if finished { continueAfterResult(showBuddy: false) }
            else { showLevels() }
            return
        }
        if names.contains("saved-progress") { showSavedProgress(); return }
        if names.contains("save-now") {
            saveCheckpoint(writeSnapshot: false)
            let saved = profiles.persistActive()
            if saved { progress.markSaved() }
            showSavedProgress(message: saved ? "Backup saved on this iPhone." : "Backup could not be confirmed. Check your iPhone’s free storage.")
            return
        }
        if names.contains("objective-back") { showGameMenu(); return }
        if names.contains("objective-close") { closeMenu(); return }
        if names.contains("neighbors") { if menuKind == "festival-hub" { questArea = mapArea }; showNeighbors(); return }
        if let name = names.first(where: { $0.hasPrefix("neighbor-") }), let neighbor = FestivalNeighbor.all.first(where: { "neighbor-\($0.id)" == name }) { showNeighbor(neighbor); return }
        if names.contains("special-ready"), let specialToLearn { progress.markLearned(specialToLearn); closeMenu(); return }
        if menuKind == "replays", names.contains("open-challenge") {
            questArea = albumArea; showChallenge(); return
        }
        if menuKind == "challenge", names.contains("challenge-back") { showAlbum(); return }
        if menuKind == "challenge", names.contains("challenge-play") {
            level = questArea * LevelCatalog.levelsPerArea
            challengeMode = true
            showLevelBriefing(restoring: savedAreaChallenge != nil)
            return
        }
        if menuKind == "settings", let action = names.first(where: { $0.hasPrefix("volume-") }) {
            let parts = action.split(separator: "-")
            guard parts.count == 3, parts[1] == "music" || parts[1] == "effects",
                  let step = Int(parts[2]), (0...5).contains(step) else { return }
            let music = parts[1] == "music"
            let setting: GameSetting = music ? .music : .effects
            if progress.enabled(setting) != (step > 0) { progress.toggle(setting) }
            if step > 0 { progress.changeVolume(music: music, by: step - progress.volumeStep(music: music)) }
            updateMusic()
            showSettings()
            return
        }
        if names.contains("accessories") { showAccessories(); return }
        if names.contains("accessory-back") { showMapBuddies(); return }
        if names.contains("pin-none") { progress.adventure.equip(nil); applyCompanionPins(); showAccessories(); return }
        if let name = names.first(where: { $0.hasPrefix("pin-") }), let pin = FestivalPrize(rawValue: String(name.dropFirst(4))) {
            progress.adventure.equip(pin); applyCompanionPins(); showAccessories(); return
        }
        if names.contains("resume-play") { resumeSavedPuzzle(); return }
        if names.contains("retry-confirm") {
            if dailyPuzzle == nil && progress.lives(for: level, challenge: challengeMode).available == 0 { showLives(); return }
            beginSelectedLevel(); return
        }
        if names.contains("retry-cancel") { closeMenu(); return }
        if names.contains("quest-back") {
            if menuKind == "quests", continueToQuestCelebration() { return }
            showFestivalHub(area: mapArea); return
        }
        if names.contains("open-wheel") { questArea = mapArea; showWheel(); return }
        if names.contains("wheel-spin") { spinWheel(); return }
        if menuKind == "title", names.contains("start-continue") {
            if progress.checkpoint != nil { resumeSavedPuzzle(confirmed: true) }
            else {
                level = progress.currentLevel; challengeMode = false; replayingForGoals = false
                showLevelBriefing(restoring: false, quickPlay: true)
            }
            return
        }
        if menuKind == "levels", names.contains("resume-challenge"), progress.checkpoint?.challenge == true {
            resumeSavedPuzzle(); return
        }
        if menuKind == "levels", names.contains("find-next-level") {
            showLevelPage(area: progress.unlockedLevel / LevelCatalog.levelsPerArea); return
        }
        if menuKind == "levels", names.contains("find-saved-level"), let saved = progress.checkpoint, saved.challenge != true {
            showLevelPage(area: saved.level / LevelCatalog.levelsPerArea); return
        }
        if names.contains("courtyard-greeting") {
            if let host = FestivalHost.all.first(where: { $0.area == mapArea }) { showHost(host) }
            else if let neighbor = FestivalNeighbor.all.first(where: { $0.area == mapArea }) { showNeighbor(neighbor) }
            return
        }
        if menuKind == "quest-detail", names.contains("quest-accept") || names.contains("quest-play"), let selectedQuest {
            if names.contains("quest-accept") {
                progress.adventure.accept(selectedQuest, unlockedLevel: progress.unlockedLevel)
                if let host = FestivalHost.all.first(where: { $0.area == selectedQuest.area }) { progress.markMet(host) }
            }
            let saved = progress.checkpoint
            if let next = progress.adventure.nextLevel(selectedQuest, unlockedLevel: progress.unlockedLevel, saved: saved) {
                level = next; challengeMode = false
                showLevelBriefing(restoring: saved?.level == next && saved?.challenge != true)
            }
            return
        }
        if let name = names.first(where: { $0.hasPrefix("quest-style-") }), let selectedQuest,
           let value = Int(name.dropFirst(12)) {
            progress.adventure.chooseStyle(value, for: selectedQuest); showQuest(selectedQuest); return
        }
        if let name = names.first(where: { $0.hasPrefix("quest-") }),
           let quest = FestivalQuest.all.first(where: { "quest-" + $0.id == name }) {
            showQuest(quest); return
        }
        if names.contains("start-adventure") { mapArea = progress.currentLevel / LevelCatalog.levelsPerArea; showLevels() }
        else if names.contains("home") { showTitle() }
        else if names.contains("area-prev") { mapArea = max(0, mapArea - 1); showLevels() }
        else if names.contains("area-next") { mapArea = min(LevelCatalog.areas.count - 1, min(progress.unlockedLevel / LevelCatalog.levelsPerArea + 1, mapArea + 1)); showLevels() }
        else if names.contains("meet-host"), FestivalHost.all.indices.contains(mapArea) {
            let host = FestivalHost.all[mapArea]
            if progress.hostIsAvailable(host) { progress.markMet(host); showQuests(area: mapArea) }
            else if let overlay = levelMenu {
                overlay.childNode(withName: "unlock-message")?.removeFromParent()
                let message = panel(width: 280, height: 32, point: CGPoint(x: 195, y: 139), parent: overlay)
                message.name = "unlock-message"
                label("Reach level \(host.area * LevelCatalog.levelsPerArea + 1) to meet \(host.name)", size: 12, point: CGPoint(x: 0, y: -4), parent: message)
            }
        }
        else if names.contains("settings") { returnMenu = menuKind; showSettings() }
        else if names.contains("friends") {
            let pending = progress.pendingTeammates
            if let first = pending.first, !pending.contains(where: { $0.kind == teamKind }) {
                teamKind = first.kind
            }
            showMapBuddies()
        }
        else if names.contains("back") { restoreMenu() }
        else if names.contains("tutorial") { tutorialPage = 0; showTutorial() }
        else if names.contains("tutorial-skip") { finishTutorial() }
        else if names.contains("tutorial-next") { if tutorialPage < 3 { tutorialPage += 1; showTutorial() } else { finishTutorial() } }
        else if names.contains("dialogue-skip") { finishIntroduction() }
        else if names.contains("dialogue-next"), let host = introHost {
            if !progress.hasMet(host) && dialoguePage < host.introduction.count - 1 { dialoguePage += 1; showHost(host) } else { finishIntroduction() }
        }
        else if let name = names.first(where: { $0.hasPrefix("setting-") }), let setting = GameSetting(rawValue: String(name.dropFirst(8))) {
            progress.toggle(setting)
            updateControlLayout()
            updateMusic()
            showSettings()
        }
        else if menuKind == "map-buddies", let name = names.first(where: { $0.hasPrefix("friend-") }),
                let friend = Companion.all.first(where: { $0.kind == teamKind && "friend-\($0.id)" == name }) {
            guard progress.unlocked(friend) else { previewReturnMenu = "map-buddies"; showCompanionPreview(friend); return }
            progress.select(friend)
            progress.welcome(friend)
            if friend.kind == .human { updateOperatorAppearance() }
            showMapBuddies()
        }
        else if let name = names.first(where: { $0.hasPrefix("level-") && $0 != "level-grid" }), let selected = Int(name.dropFirst(6)), LevelCatalog.levels.indices.contains(selected), selected <= progress.unlockedLevel {
            level = selected
            challengeMode = false
            if menuKind == "replays" {
                guard progress.stars(level) > 0 else { return }
                let saved = progress.checkpoint
                showLevelBriefing(restoring: saved?.level == level && saved?.challenge != true)
            } else if let saved = progress.checkpoint, saved.level == level, saved.challenge != true {
                resumeSavedPuzzle()
            } else { beginSelectedLevel() }
        }
    }
}


private extension FestivalScene {
    func leaveDailyPuzzle() {
        guard dailyPuzzle != nil else { return }
        saveCheckpoint()
        dailyPuzzle = nil; challengeMode = false; hasStartedPuzzle = false
    }

    // Only refresh browsing screens. Never swap out an active board at midnight.
    @discardableResult
    internal func refreshDailyMenuIfNeeded(now: Date = Date()) -> Bool {
        guard menuKind == "festival-hub" || (menuKind == "level-briefing" && dailyPuzzle != nil),
              !Self.dailyCalendar.isDate(dailyMenuDate, inSameDayAs: now) else { return false }
        if menuKind == "festival-hub" { showFestivalHub(area: mapArea, now: now) }
        else { showDailyPuzzle(now: now) }
        return true
    }

    func showDailyPuzzle(now: Date = Date()) {
        saveCheckpoint()
        leaveDailyPuzzle()
        dailyMenuDate = now
        let puzzle = progress.activities.daily(now: now, unlocked: progress.unlockedLevel)
        dailyPuzzle = puzzle
        level = puzzle.level
        challengeMode = true
        showLevelBriefing(restoring: progress.activities.checkpoint(for: puzzle) != nil)
    }

    func showGarden() {
        if menuKind != "festival-garden" {
            gardenFromCollection = menuKind == "collection"
            if menuKind == "quest-detail", let quest = selectedQuest, progress.adventure.completed(quest) {
                gardenSelection = quest.decoration
            }
            gardenReturnArea = menuKind == "quest-detail" ? selectedQuest?.area : nil
        }
        menuKind = "festival-garden"
        let overlay = makeMenu(background: "festival-courtyard")
        panel(width: 350, height: 100, point: CGPoint(x: 195, y: 668), parent: overlay)
        let meadow = panel(width: 350, height: 252, point: CGPoint(x: 195, y: 488), parent: overlay)
        meadow.name = "garden-plots"; meadow.fillColor = UIColor(red: 0.19, green: 0.39, blue: 0.27, alpha: 0.98)
        panel(width: 350, height: 200, point: CGPoint(x: 195, y: 245), parent: overlay)
        label("My festival garden", size: 28, point: CGPoint(x: 195, y: 671), parent: overlay)
        let available = progress.activities.availableDecorations(adventure: progress.adventure)
        let occupied = (0..<6).contains { progress.activities.decoration(at: $0) != nil }
        if let selected = gardenSelection, !available.contains(selected) { gardenSelection = .blossoms }
        if !occupied && gardenSelection == nil { gardenSelection = .blossoms }
        label(gardenSelection == nil ? "Tap a decoration to remove it." : "Choose a decoration, then tap a spot.", size: 14, point: CGPoint(x: 195, y: 633), parent: overlay)
        for slot in 0..<6 {
            let x = CGFloat(83 + slot % 3 * 112), y = CGFloat(551 - slot / 3 * 128)
            let spot = SKShapeNode(circleOfRadius: 38)
            spot.name = "garden-slot-\(slot)"; spot.position = CGPoint(x: x, y: y)
            spot.fillColor = UIColor(red: 0.17, green: 0.35, blue: 0.26, alpha: 1)
            spot.strokeColor = FestivalStyle.cream; spot.lineWidth = 2
            overlay.addChild(spot)
            let decoration = progress.activities.decoration(at: slot)
            spot.userData = ["isControl": true] as NSMutableDictionary
            spot.isAccessibilityElement = true
            spot.accessibilityTraits = .button
            spot.accessibilityLabel = "Garden spot \(slot + 1), " + (decoration?.title ?? "empty")
            if let decoration { spot.addChild(gardenIcon(decoration, size: 40)) }
            else { spot.addChild(questIcon("plus", size: 22, color: FestivalStyle.cream)) }
            label(decoration?.title ?? "Empty spot", size: 10, point: CGPoint(x: x, y: y - 54), parent: overlay)
        }
        label("Selected: " + (gardenSelection?.title ?? "Remove decoration"), size: 16, point: CGPoint(x: 195, y: 314), parent: overlay)
        let canChoose = available.count > 1 || gardenSelection == nil
        let canRemove = occupied && gardenSelection != nil
        if canChoose {
            menuButton("Next decoration", name: "garden-next", point: CGPoint(x: canRemove ? 134 : 195, y: 277),
                       parent: overlay, width: 184, height: 46)
        }
        if canRemove {
            menuButton("Remove", name: "garden-clear", point: CGPoint(x: canChoose ? 288 : 195, y: 277),
                       parent: overlay, width: 104, height: 46)
        }
        menuText("These six spots decorate the festival garland.", at: CGPoint(x: 195, y: 219),
                 size: 14, width: 322, color: .white, in: overlay)
        label("Saved automatically for " + profiles.active.name, size: 14, point: CGPoint(x: 195, y: 183), parent: overlay)
        if let player = overlay.children.last as? SKLabelNode { fitLabel(player, width: 310) }
        let gardenExit = gardenFromCollection ? "Back to collection" : gardenReturnsToQuests ? "Back to quests" : "Back to festival"
        menuButton(celebrationAfterQuest ? "See the celebration" : gardenExit, name: "activity-back", point: CGPoint(x: 195, y: 94), parent: overlay, height: 48)
    }

    private var gardenReturnsToQuests: Bool {
        gardenReturnArea != nil && questReturnMenu == "quests"
    }

    func continueToQuestCelebration() -> Bool {
        guard celebrationAfterQuest, let area = newlyCompletedProjectArea else { return false }
        completedQuests = []
        newlyCompletedProjectArea = nil
        showFestivalProject(area: area, celebrating: true)
        return true
    }

    func handleActivityMenu(_ names: [String]) -> Bool {
        if menuKind == "festival-hub", names.contains("daily-open") { showDailyPuzzle(); return true }
        if menuKind == "quest-detail", names.contains("quest-garden"), let selectedQuest, progress.adventure.completed(selectedQuest) { showGarden(); return true }
        if menuKind == "collection", names.contains("garden-open") { showGarden(); return true }
        if menuKind == "festival-garden" {
            if names.contains("activity-back") {
                if continueToQuestCelebration() { return true }
                if gardenFromCollection { showCollection() }
                else if gardenReturnsToQuests { showQuests(area: questArea) }
                else { showFestivalHub(area: gardenReturnArea ?? mapArea) }
            } else if names.contains("garden-next") {
                let choices = progress.activities.availableDecorations(adventure: progress.adventure)
                let index = gardenSelection.flatMap { choices.firstIndex(of: $0) } ?? -1
                gardenSelection = choices[(index + 1) % choices.count]; showGarden()
            } else if names.contains("garden-clear") { gardenSelection = nil; showGarden() }
            else if let name = names.first(where: { $0.hasPrefix("garden-slot-") }), let slot = Int(name.dropFirst(12)) {
                progress.activities.place(gardenSelection, at: slot, adventure: progress.adventure)
                profiles.persistActive(); showGarden()
            }
            return true
        }
        return false
    }
}


// Roadside construction reflects earned stages; story cards show the celebration ahead.
private extension FestivalScene {
    func projectIllustration(_ project: FestivalProject, fitting bounds: CGSize) -> SKSpriteNode? {
        guard let image = UIImage(named: project.illustrationName + ".jpg"), image.size.width > 0, image.size.height > 0 else { return nil }
        let scale = min(bounds.width / image.size.width, bounds.height / image.size.height)
        let art = SKSpriteNode(texture: SKTexture(image: image),
                               size: CGSize(width: image.size.width * scale, height: image.size.height * scale))
        art.name = "project-story-illustration"
        return art
    }

    private func addCanopyEmblem(area: Int, to painting: SKSpriteNode) {
        // The painted canopy's middle blossom sits slightly left of the atlas midpoint.
        let badge = SKShapeNode(circleOfRadius: 36)
        badge.name = "canopy-emblem"
        badge.fillColor = FestivalStyle.cream; badge.strokeColor = FestivalStyle.brass
        badge.lineWidth = 2
        badge.setScale(painting.size.height / 500)
        badge.position = CGPoint(x: painting.size.width * (area == 2 ? -0.025 : -0.04),
                                 y: painting.size.height * 0.825)
        painting.addChild(badge)
        if area == 1 {
            let path = CGMutablePath()
            path.move(to: .zero); path.addLine(to: CGPoint(x: 0, y: 25))
            path.addLine(to: CGPoint(x: 19, y: 14)); path.closeSubpath()
            for index in 0..<4 {
                let blade = SKShapeNode(path: path)
                blade.fillColor = index.isMultiple(of: 2) ? FestivalStyle.teal : FestivalStyle.actionCoral
                blade.strokeColor = .clear; blade.zRotation = CGFloat(index) * .pi / 2
                badge.addChild(blade)
            }
            let hub = SKShapeNode(circleOfRadius: 4)
            hub.fillColor = FestivalStyle.brass; hub.strokeColor = .clear
            badge.addChild(hub)
        } else {
            let symbol = SKLabelNode(fontNamed: "AppleColorEmoji")
            symbol.text = area == 0 ? "🍑" : "🏮"
            symbol.fontSize = 42; symbol.verticalAlignmentMode = .center
            badge.addChild(symbol)
        }
    }

    internal func projectDisplay(_ project: FestivalProject, stage: Int, includeGuests: Bool = true) -> SKNode {
        let root = SKNode(); root.name = "project-construction-stage-\(stage)"
        if let painting = FestivalProjectArtwork.node(style: project.displayStyle, stage: stage, fitting: CGSize(width: 176, height: 132)) {
            let feature = SKNode(); feature.name = "project-feature-\(String(describing: project.displayStyle))"
            if stage > 0 && (0...2).contains(project.area) {
                addCanopyEmblem(area: project.area, to: painting)
            }
            feature.addChild(painting); root.addChild(feature)
            if stage >= 4 && includeGuests { addProjectGuests(to: root) }
            return root
        }
        let colors: [UIColor] = [.systemPink, .systemTeal, .systemOrange, .systemBlue, .systemPurple]
        let color = colors[project.area % colors.count]
        let paving = SKShapeNode(rectOf: CGSize(width: 176, height: 12), cornerRadius: 4)
        paving.position.y = 6; paving.fillColor = UIColor(red: 0.73, green: 0.66, blue: 0.50, alpha: 1)
        paving.strokeColor = FestivalStyle.cream; root.addChild(paving)
        for x in [CGFloat(-68), 68] where project.displayStyle == .stall || project.displayStyle == .fireworks {
            let post = SKShapeNode(rectOf: CGSize(width: 9, height: stage > 0 ? 83 : 15), cornerRadius: 2)
            post.position = CGPoint(x: x, y: stage > 0 ? 50 : 18)
            post.fillColor = .brown; post.strokeColor = FestivalStyle.cream
            FestivalStyle.finish(post, as: .wood); root.addChild(post)
        }
        if stage == 0 {
            let sign = questIcon("hammer.fill", size: 29, color: FestivalStyle.cream)
            sign.position.y = 39; root.addChild(sign)
            return root
        }
        if project.displayStyle != .stall && project.displayStyle != .fireworks {
            addProjectFeature(project.displayStyle, stage: stage, color: color, to: root)
            if stage >= 4 && includeGuests { addProjectGuests(to: root) }
            return root
        }
        let path = CGMutablePath()
        path.move(to: CGPoint(x: -85, y: 89)); path.addLine(to: CGPoint(x: -65, y: 119))
        path.addLine(to: CGPoint(x: 65, y: 119)); path.addLine(to: CGPoint(x: 85, y: 89)); path.closeSubpath()
        let canopy = SKShapeNode(path: path); canopy.fillColor = color
        canopy.strokeColor = FestivalStyle.cream; canopy.lineWidth = 3; root.addChild(canopy)
        let emblem = questIcon(project.symbol, size: 23, color: .white)
        emblem.position.y = 104; root.addChild(emblem)
        if stage >= 2 {
            for index in 0..<5 {
                let pennant = SKShapeNode(rectOf: CGSize(width: 15, height: 17), cornerRadius: 3)
                pennant.position = CGPoint(x: CGFloat(index - 2) * 25, y: 79)
                pennant.fillColor = index % 2 == 0 ? .systemYellow : .white
                pennant.strokeColor = .clear; root.addChild(pennant)
            }
        }
        if stage >= 3 {
            for x in [CGFloat(-63), 63] {
                let glow = SKShapeNode(circleOfRadius: 15)
                glow.position = CGPoint(x: x, y: 60); glow.fillColor = .systemYellow.withAlphaComponent(0.22)
                glow.strokeColor = .clear; root.addChild(glow)
                let lantern = questIcon("lightbulb.fill", size: 18, color: .systemYellow)
                lantern.position = glow.position; root.addChild(lantern)
            }
        }
        if project.displayStyle == .fireworks && stage >= 3 {
            for x in [CGFloat(-44), 0, 44] {
                let sparkle = questIcon("sparkles", size: 16, color: x == 0 ? .systemPink : .systemYellow)
                sparkle.position = CGPoint(x: x, y: 122); root.addChild(sparkle)
            }
        }
        if stage >= 4 && includeGuests { addProjectGuests(to: root) }
        return root
    }

    func addProjectGuests(to root: SKNode) {
        for (index, friend) in Companion.all.filter({ $0.kind == .animal }).prefix(3).enumerated() {
            let sprite = SKSpriteNode(texture: companionTexture(friend, frame: 0), size: CGSize(width: 43, height: 43))
            sprite.position = CGPoint(x: CGFloat(index - 1) * 44, y: 34); root.addChild(sprite)
        }
    }

    func addProjectFeature(_ style: FestivalProject.DisplayStyle, stage: Int, color: UIColor, to root: SKNode) {
        let feature = SKNode(); feature.name = "project-feature-\(String(describing: style))"; root.addChild(feature)
        let root = feature
        if style == .lanternWalk {
            let path = CGMutablePath(); path.move(to: CGPoint(x: -75, y: 15))
            path.addLine(to: CGPoint(x: -75, y: 83))
            path.addQuadCurve(to: CGPoint(x: 75, y: 83), control: CGPoint(x: 0, y: 141))
            path.addLine(to: CGPoint(x: 75, y: 15))
            let arch = SKShapeNode(path: path); arch.strokeColor = .systemRed; arch.lineWidth = 10; root.addChild(arch)
            if stage >= 2 {
                for index in 0..<3 {
                    let lantern = rescueObject(kind: .lanterns)
                    lantern.position = CGPoint(x: CGFloat(index - 1) * 45, y: index == 1 ? 96 : 78)
                    lantern.alpha = stage >= 3 ? 1 : 0.5; root.addChild(lantern)
                }
            }
        } else if style == .picnic {
            let cloth = SKShapeNode(rectOf: CGSize(width: 135, height: 44), cornerRadius: 6)
            cloth.position.y = 31; cloth.fillColor = color; cloth.strokeColor = .white; cloth.lineWidth = 3; root.addChild(cloth)
            if stage >= 2 {
                let basket = questIcon("basket.fill", size: 40, color: .systemOrange)
                basket.position.y = 55; root.addChild(basket)
            }
            if stage >= 3 {
                for x in [CGFloat(-45), 45] {
                    let flower = questIcon("camera.macro", size: 25, color: .systemPink)
                    flower.position = CGPoint(x: x, y: 57); root.addChild(flower)
                }
            }
        } else {
            let count = min(3, stage)
            for index in 0..<count {
                let pole = SKShapeNode(rectOf: CGSize(width: 4, height: 83), cornerRadius: 2)
                let x = CGFloat(index - 1) * 50
                pole.position = CGPoint(x: x, y: 53); pole.fillColor = .brown; pole.strokeColor = .clear; root.addChild(pole)
                if style == .kites {
                    let path = CGMutablePath(); path.move(to: CGPoint(x: 0, y: 24)); path.addLine(to: CGPoint(x: 18, y: 0))
                    path.addLine(to: CGPoint(x: 0, y: -24)); path.addLine(to: CGPoint(x: -18, y: 0)); path.closeSubpath()
                    let kite = SKShapeNode(path: path); kite.fillColor = index == 1 ? .systemYellow : color; kite.strokeColor = .white
                    kite.position = CGPoint(x: x, y: 100); root.addChild(kite)
                } else {
                    let wheel = SKNode(); wheel.position = CGPoint(x: x, y: 101); root.addChild(wheel)
                    for blade in 0..<4 {
                        let petal = SKShapeNode(rectOf: CGSize(width: 13, height: 24), cornerRadius: 4)
                        let pivot = SKNode(); pivot.zRotation = CGFloat(blade) * .pi / 2; wheel.addChild(pivot)
                        petal.position.y = 12; petal.fillColor = blade % 2 == 0 ? color : .systemYellow; petal.strokeColor = .white; pivot.addChild(petal)
                    }
                    if !FestivalStyle.quiet { wheel.run(.repeatForever(.rotate(byAngle: .pi * 2, duration: 9))) }
                }
            }
        }
    }

    func showFestivalProject(area: Int, celebrating: Bool = false) {
        guard let status = progress.festivalProject(area: area) else { return }
        if status.complete && newlyCompletedProjectArea == area { newlyCompletedProjectArea = nil }
        projectArea = area; menuKind = "festival-project"
        let overlay = makeMenu(background: LevelCatalog.areas[area].background)
        let header = panel(width: 350, height: 90, point: CGPoint(x: 195, y: 720), parent: overlay)
        header.name = "project-detail-header"
        label(celebrating ? "Festival ready!" : status.project.title, size: 25, point: CGPoint(x: 195, y: 731), parent: overlay)
        if let title = overlay.children.last as? SKLabelNode { fitLabel(title, width: 318) }
        label("Journey to the Grand Festival  ·  \(area + 1) of \(FestivalProject.all.count)", size: 14,
              point: CGPoint(x: 195, y: 698), parent: overlay)
        let host = FestivalHost.all.first { $0.area == area }
        let neighbor = FestivalNeighbor.all.first { $0.area == area }
        if let texture = host.map({ atlasTexture("festival-hosts", index: $0.portraitIndex) }) ?? neighbor.map({ neighborTexture($0) }) {
            let portrait = SKSpriteNode(texture: texture, size: CGSize(width: 94, height: 94))
            portrait.name = "project-resident"; portrait.position = CGPoint(x: 79, y: 610); overlay.addChild(portrait)
            label(host?.name ?? neighbor?.name ?? "Your neighbor", size: 13, point: CGPoint(x: 79, y: 553), parent: overlay)
        }
        panel(width: 218, height: 100, point: CGPoint(x: 251, y: 611), parent: overlay)
        let story = status.complete ? status.project.chapter.farewell :
            (status.stage == 0 ? status.project.chapter.arrival : status.project.story(stage: status.stage))
        let words = paragraph(story,
                              y: 616, parent: overlay, width: 184)
        words.position.x = 251; words.fontSize = 14; words.name = "project-invitation"
        panel(width: 350, height: 196, point: CGPoint(x: 195, y: 449), parent: overlay)
        if status.complete, let art = projectIllustration(status.project, fitting: CGSize(width: 318, height: 159)) {
            art.position = CGPoint(x: 195, y: 435); overlay.addChild(art)
        } else {
            let display = projectDisplay(status.project, stage: status.stage)
            let bounds = display.calculateAccumulatedFrame()
            let scale = min(1.5, 300 / max(1, bounds.width), 149 / max(1, bounds.height))
            display.setScale(scale)
            display.position = CGPoint(x: 195 - bounds.midX * scale, y: 433 - bounds.midY * scale)
            overlay.addChild(display)
        }
        label("\(status.cleared) of \(LevelCatalog.levelsPerArea) levels cleared", size: 15, point: CGPoint(x: 195, y: 524), parent: overlay)
        let gift = panel(width: 350, height: 114, point: CGPoint(x: 195, y: 278), parent: overlay)
        gift.name = "project-keepsake"
        let token = status.project.keepsake
        let art = souvenirArt(token, size: 72)
        art.position.x = -124; gift.addChild(art)
        let title = status.complete ? token.title : "Earn the " + token.title
        menuText(title, at: CGPoint(x: 41, y: 29), size: 18, width: 242, color: FestivalStyle.selection, in: gift)
        let hint = status.complete ? "Saved in your Festival Album" : "Clear all 20 levels here"
        menuText(hint, at: CGPoint(x: 41, y: 1), size: 14, width: 242, color: .white, in: gift)
        menuText(status.nextReward, at: CGPoint(x: 41, y: -26), size: 14, width: 242, color: FestivalStyle.cream, in: gift)
        let canClaim = status.complete && !status.rewardCollected
        let grandFestival = status.complete && status.project.finaleLevel == LevelCatalog.levelCount - 1
            && progress.completedCount == LevelCatalog.levelCount
        let canContinueCelebration = status.complete && status.rewardCollected && (celebrating || grandFestival)
        let continueTitle = grandFestival ? "Grand Festival" : "Continue journey"
        let actionTitle = canClaim ? "Collect Rainbow + Bomb" : canContinueCelebration ? continueTitle : "Back to festival"
        let action = canClaim ? "project-claim" : canContinueCelebration ? "project-continue" : "project-back"
        menuButton(actionTitle, name: action, point: CGPoint(x: 195, y: 177), parent: overlay, width: 320, height: 50)
        if action != "project-back" {
            menuButton("Back to festival", name: "project-back", point: CGPoint(x: 195, y: 100), parent: overlay, height: 44)
        }
        if celebrating && !FestivalStyle.quiet {
            for index in 0..<16 {
                let piece = SKShapeNode(circleOfRadius: 3)
                piece.fillColor = index % 2 == 0 ? .systemPink : .systemYellow; piece.strokeColor = .clear
                piece.position = CGPoint(x: 40 + CGFloat(index) * 20, y: 664); piece.zPosition = 20; overlay.addChild(piece)
                piece.run(.sequence([.group([.moveBy(x: index % 2 == 0 ? 25 : -25, y: -300, duration: 1.8), .fadeOut(withDuration: 1.8)]), .removeFromParent()]))
            }
        }
    }

    func replayGoal(for index: Int) -> ChallengeMedal? {
        guard replayFilter == .medals else { return nil }
        let earned = progress.medals(for: index)
        return ChallengeMedal.allCases.first { !earned.contains($0) }
    }

    func handleProjectMenu(_ names: [String]) -> Bool {
        guard menuKind == "festival-project", let project = FestivalProject.forArea(projectArea) else { return false }
        if names.contains("project-back") {
            showFestivalHub(area: projectArea)
        }
        else if names.contains("project-continue") {
            if project.finaleLevel == LevelCatalog.levelCount - 1 && progress.completedCount == LevelCatalog.levelCount {
                showEnding()
            } else if finished && won && level == project.finaleLevel { continueAfterResult(showBuddy: false) }
            else {
                level = progress.currentLevel; challengeMode = false
                if progress.checkpoint != nil { resumeSavedPuzzle() } else { beginSelectedLevel() }
            }
        }
        else if names.contains("project-claim") {
            let earned = progress.claimProjectReward(area: projectArea)
            profiles.persistActive(); showFestivalProject(area: projectArea, celebrating: earned)
        }
        return true
    }
}

/// Two side supports extend with the beam, leaving the center clear for the goal.
private final class FestivalPress: SKNode {
    private var supports: [SKSpriteNode] = []
    private(set) var depth: CGFloat = 0

    override init() {
        super.init()
        name = "festival-press"
        for x in [CGFloat(-160), 160] {
            let stem = SKSpriteNode(color: FestivalStyle.teal, size: CGSize(width: 5, height: 1))
            stem.anchorPoint = CGPoint(x: 0.5, y: 1); stem.position.x = x
            supports.append(stem); addChild(stem)
            let cap = SKShapeNode(rectOf: CGSize(width: 18, height: 18), cornerRadius: 5)
            cap.position.x = x; cap.fillColor = FestivalStyle.selection
            cap.strokeColor = FestivalStyle.ink; cap.lineWidth = 1.5; addChild(cap)
            let pin = SKShapeNode(circleOfRadius: 3)
            pin.fillColor = FestivalStyle.ink; pin.strokeColor = .clear; cap.addChild(pin)
        }
    }

    required init?(coder: NSCoder) { return nil }

    func setDepth(_ distance: CGFloat) {
        depth = distance
        for stem in supports { stem.size.height = distance + 3.5 }
    }
}
