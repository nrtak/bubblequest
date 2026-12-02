import SpriteKit
import UIKit

enum GameplayHUDLayout {
    static let goalCenter = CGPoint(x: 195, y: 750)
    static let settingsCenter = CGPoint(x: 34, y: goalCenter.y)
    static let goalSize = CGSize(width: 390, height: 48)
    static let rescueDestination = CGPoint(x: goalCenter.x - 99, y: goalCenter.y)
    // Above the highest bubble, beside Settings, and below the status area.
    static let feedbackCenter = CGPoint(x: 213, y: 750)
}

final class FestivalScene: SKScene {
    private let palette: [UIColor] = [UIColor(red: 1, green: 0.36, blue: 0.53, alpha: 1), .systemYellow, .systemBlue, .systemGreen, .systemPurple]
    private let radius: CGFloat = 21
    private let left: CGFloat = 48
    private let ceiling: CGFloat = 688
    private let origin = CGPoint(x: 195, y: 176)
    private var board = BubbleBoard()
    private var puzzleGoal = PuzzleGoal()
    private var shotBankCount = 0
    private var bankMatches = 0
    private var boosterShots = 0
    private var warnedLowBoard = false
    private var resultsArea = 0
    private var albumTab = "souvenirs"
    private var albumPage = 0
    private var albumArea = 0
    private var albumSelection = 0
    private var replayFilter = ReplayFilter.stars
    private var mapConversationArea: Int?
    private var earnedMedals: Set<ChallengeMedal> = []
    private var earnedCourtyardSouvenir = false
    private var courtyardWelcomeArea: Int?
    private var previewReturnMenu = "map"
    private var welcomedCompanion: Companion?
    private var announcedWelcomeArea: Int?
    private var courtyardWelcomeAction = "map"
    private var residentMilestone: String?
    private var newlyCompletedProjectArea: Int?
    private var celebrationAfterQuest: Bool {
        guard let quest = completedQuest else { return false }
        return newlyCompletedProjectArea == quest.area && selectedQuest?.id == quest.id
    }
    private var projectArea = 0
    private var projectMastery: ChallengeMedal = .noBoosters
    private var nodes: [Cell: SKNode] = [:]
    private var companionTextures: [String: SKTexture] = [:]
    private var symbolTextures: [String: SKTexture] = [:]
    private let profiles: GameProfiles
    private lazy var progress = profiles.makeProgress()
    var requestPlayerName: ((String, @escaping (String?) -> Void) -> Void)?
    private var playersPage = 0
    private let audio = FestivalAudio()
    private let gameRoot = SKNode()
    private var briefingGoal: PuzzleObjective = .clear
    private var briefingSpecials: [SpecialBubble] = []
    private var briefingObstacles: [String] = []
    private var briefingRestores = false
    weak var glassHost: FestivalGlassHost?
    private var journeyTextures: [Int: SKTexture] = [:]
    private var journeyImages: [Int: UIImage] = [:]
    private static let summerCourtyard = 1
    private var homeArea: Int?
    private var homeName: String { homeArea == 0 ? "market" : "courtyard" }
    private var backToLevels: String { homeArea == nil ? "Back to the map" : "Back to " + homeName }
    private var hostStageAdvanced = false
    private var campaignInCourtyard: Bool {
        progress.currentLevel / LevelCatalog.levelsPerArea == Self.summerCourtyard
    }
    private var mapArea = 0
    private var mapTouch: UITouch?
    private var mapTouchStart = CGPoint.zero
    private var mapTouchOffset: CGFloat = 0
    private var mapDragged = false
    private var mapMomentum = MapScrollMomentum()
    private var mapStoppedByTouch = false
    private var pressureBalanceVersion = GameLevel.balanceVersion
    private var menuKind = "title" { didSet { updateMusic() } }
    private var lastMapInteraction: TimeInterval = -10
    private var lastMenuFeedback: TimeInterval = -10
    private var puzzleInputReadyAt: TimeInterval = 0
    private let menuSelection = UISelectionFeedbackGenerator()
    private var musicMenu = "title"
    private var returnMenu = "game"
    private var friendsPage = 0
    private var attemptCounted = false
    private var lastCharacterReactionTime: TimeInterval = -10
    private var lastLivesRefresh: TimeInterval = -10
    private var aimTouch: UITouch?
    private var pendingFlight: (landing: Cell?, kind: BubbleShot)?
    private var armed: BubbleShot?
    private var rainbowLeft = 1
    private var bombLeft = 1
    private var colorBag: [Int] = []
    private var introHost: FestivalHost?
    private var dialoguePage = 0
    private var neighborFromMap = false
    private var questReturnMenu = "map"
    private var tutorialPage = 0
    private var tutorialFromSettings = false
    private var suspended = false
    private let playfield = SKNode()
    private let guide = SKNode()
    private let shotsLabel = SKLabelNode(fontNamed: "AvenirNext-Bold")
    private let status = SKLabelNode(fontNamed: "AvenirNext-Medium")
    private var loaded: SKNode?
    private var nextNode: SKNode?
    private var projectile: SKNode?
    private var aim = CGVector(dx: 0, dy: 1)
    private var aimGesture = AimGesture()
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
    private var currentFestivalEvent: FestivalEvent? {
        guard pressureBalanceVersion >= 7, !challengeMode, dailyPuzzle == nil else { return nil }
        guard let event = FestivalEvent.forLevel(level), puzzleGoal.kind == event.objective,
              puzzleGoal.total == event.goal.total else { return nil }
        return event
    }
    private var ceilingOffset = 0.0
    private var ceilingMoving = false
    private var timedPressure = TimedCeilingPressure()
    private var lastPressureFrame: TimeInterval?
    private var level = 0
    private var score = 0
    private var finished = false
    private var won = false
    private var aiming = false
    private var levelMenu: SKNode?
    private var backdrop: SKSpriteNode?
    private var questPlay = QuestPlay()
    private var completedQuest: FestivalQuest?
    private var selectedQuest: FestivalQuest?
    private var questArea = 0
    private var wheelSpinning = false
    private var pendingGift: BubbleShot?
    private var hasStartedPuzzle = false
    private var freeRainbow = true
    private var freeBomb = true
    private var dailyPuzzle: DailyFestivalPuzzle?
    private var playingDailyKey: String?
    private var earnedDailyReward = false
    private var gardenSelection: GardenDecoration? = .blossoms
    private var gardenReturnHost: FestivalHost?
    private var attemptCheckpoint: GameCheckpoint? {
        if let dailyPuzzle { return progress.activities.checkpoint(for: dailyPuzzle) }
        return progress.checkpoint
    }
    private var challengeMode = false
    private var playingChallenge = false
    private var specialToLearn: SpecialBubble?
    private var powerObserver: NSObjectProtocol?
    private var questMarkers: [Cell: String] = [:]

    private static func defaultProfiles() -> GameProfiles {
        GameProfiles(registry: ProcessInfo.processInfo.arguments.contains(where: { $0.hasSuffix("-preview") }) ? UserDefaults(suiteName: "BubbleQuestPreview")! : .standard)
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

    deinit { if let powerObserver { NotificationCenter.default.removeObserver(powerObserver) } }

    override func didMove(to view: SKView) {
        guard children.isEmpty else { return }
        view.preferredFramesPerSecond = 60
        powerObserver = NotificationCenter.default.addObserver(forName: .NSProcessInfoPowerStateDidChange, object: nil, queue: .main) { [weak self] _ in self?.updateControlLayout() }
        // Native menu artwork sits behind the transparent SpriteKit view.
        // Keep startup from covering it with an opaque scene background.
        backgroundColor = glassHost == nil ? UIColor(red: 0.12, green: 0.14, blue: 0.28, alpha: 1) : .clear
        addChild(gameRoot)
        decorate()
        progress.adventure.synchronize(completedLevels: progress.completedCount)
        gameRoot.addChild(playfield)
        gameRoot.addChild(guide)
        shotsLabel.fontSize = 20
        shotsLabel.numberOfLines = 1
        shotsLabel.preferredMaxLayoutWidth = 74
        shotsLabel.name = "shots-remaining"
        shotsLabel.verticalAlignmentMode = .center
        shotsLabel.position = CGPoint(x: 0, y: 8)
        shotsLabel.zPosition = 8
        gameRoot.childNode(withName: "shots-counter")?.addChild(shotsLabel)
        iconButton("gearshape.fill", name: "game-menu", point: GameplayHUDLayout.settingsCenter)
        boosterButton(.rainbow, name: "rainbow", point: CGPoint(x: 263, y: 84))
        boosterButton(.bomb, name: "bomb", point: CGPoint(x: 330, y: 84))
        level = progress.unlockedLevel
        hasStartedPuzzle = progress.checkpoint != nil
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
        startLevel(restoring: !ProcessInfo.processInfo.arguments.contains(where: { $0.hasSuffix("-preview") }))
        if ProcessInfo.processInfo.arguments.contains("--polish-title-preview") { showTitle() }
        else if ProcessInfo.processInfo.arguments.contains("--polish-menu-preview") { hasStartedPuzzle = true; showGameMenu() }
        else if ProcessInfo.processInfo.arguments.contains("--polish-sound-preview") { returnMenu = "title"; showSoundLevels() }
        else if ProcessInfo.processInfo.arguments.contains("--polish-controls-preview") { returnMenu = "title"; showControlSettings() }
        else if ProcessInfo.processInfo.arguments.contains("--polish-reward-preview") {
            progress.adventure.synchronize(completedLevels: 1000)
            var random = LayoutRandom(state: 42)
            if let prize = progress.adventure.draw(using: &random) { showWheelReward(prize) }
        }
        else if ProcessInfo.processInfo.arguments.contains("--polish-victory-preview") { hasStartedPuzzle = true; finish(success: true) }
        else if ProcessInfo.processInfo.arguments.contains("--summer-neighbor-preview") { questArea = mapArea; showNeighbors() }
        else if ProcessInfo.processInfo.arguments.contains("--summer-buddies-preview") { friendsPage = 2; showMapBuddies() }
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
        else if ProcessInfo.processInfo.arguments.contains("--friends-preview") { friendsPage = 1; showMapBuddies() }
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
        else { showTitle() }
    }

    func setActive(_ active: Bool) {
        mapMomentum.stop()
        if !active { saveCheckpoint(); profiles.persistActive(); updateOperatorAppearance() }
        lastPressureFrame = nil
        suspended = !active
        mapTouch = nil
        gameRoot.removeAction(forKey: "control-help")
        isPaused = !active
        aiming = false
        aimGesture.cancel()
        aimTouch = nil
        gameRoot.childNode(withName: "cancel-cue")?.isHidden = true
        guide.removeAllChildren()
        audio.suspend(!active)
        if active { updateControlLayout() }
        updateMusic()
    }

    private func updateMusic() {
        if !progress.enabled(.effects) || progress.effectsVolume == 0 { audio.stopEffects() }
        // Settings and pause sheets keep the current musical context.
        if !["settings", "sound-levels", "control-settings", "play-results", "game-menu", "retry-prompt", "objectives", "special-help"].contains(menuKind) { musicMenu = menuKind }
        audio.update(name: FestivalAudio.track(menu: musicMenu, area: musicMenu == "map" ? mapArea : level / LevelCatalog.levelsPerArea, challenge: challengeMode), enabled: progress.enabled(.music), volume: progress.musicVolume)
    }

    private func label(_ text: String, size: CGFloat, point: CGPoint, parent: SKNode? = nil) {
        let node = SKLabelNode(fontNamed: "AvenirNext-Bold")
        node.text = text
        node.fontSize = size
        node.position = point
        (parent ?? gameRoot).addChild(node)
    }

    private func decorate() {
        let background = SKSpriteNode(imageNamed: "festival-day")
        background.name = "gameplay-background"
        background.size = size
        background.position = CGPoint(x: size.width / 2, y: size.height / 2)
        background.zPosition = -10
        gameRoot.addChild(background)
        backdrop = background
        let ambient = SKNode(); ambient.name = "ambient"; ambient.zPosition = -4
        gameRoot.addChild(ambient)
        for index in 0..<8 {
            let glow = SKShapeNode(circleOfRadius: 1.5)
            glow.fillColor = .white; glow.strokeColor = .clear; glow.alpha = 0.45
            glow.position = CGPoint(x: index % 2 == 0 ? 20 : 375, y: 380 + CGFloat(index) * 45)
            ambient.addChild(glow)
            glow.run(.repeatForever(.sequence([.group([.moveBy(x: 0, y: 7, duration: 2), .fadeAlpha(to: 0.12, duration: 2)]), .group([.moveBy(x: 0, y: -7, duration: 2), .fadeAlpha(to: 0.45, duration: 2)])])))
        }
        for x in [CGFloat(17), CGFloat(373)] {
            let lantern = SKShapeNode(ellipseOf: CGSize(width: 22, height: 33))
            lantern.fillColor = UIColor(red: 1, green: 0.67, blue: 0.35, alpha: 0.8)
            lantern.strokeColor = UIColor.white.withAlphaComponent(0.5)
            lantern.name = "ambient-lantern-\(Int(x))"
            lantern.position = CGPoint(x: x, y: 481)
            lantern.zPosition = -2
            gameRoot.addChild(lantern)
            lantern.run(.repeatForever(.sequence([.group([.moveBy(x: 0, y: 4, duration: 1.8), .rotate(byAngle: 0.08, duration: 1.8)]), .group([.moveBy(x: 0, y: -4, duration: 1.8), .rotate(byAngle: -0.08, duration: 1.8)])])))
        }
        let counter = panel(width: 104, height: 40, point: CGPoint(x: 195, y: 126), parent: gameRoot)
        counter.name = "shots-counter"; counter.zPosition = 7
        counter.path = CGPath(roundedRect: CGRect(x: -52, y: -20, width: 104, height: 40), cornerWidth: 7, cornerHeight: 7, transform: nil)
        counter.lineWidth = 2
        let counterCaption = SKLabelNode(fontNamed: "AvenirNext-Bold")
        counterCaption.name = "shots-caption"; counterCaption.text = "SHOTS LEFT"; counterCaption.fontSize = 14
        counterCaption.fontColor = .white; counterCaption.verticalAlignmentMode = .center
        counterCaption.position = CGPoint(x: 0, y: -10); counter.addChild(counterCaption)
        decorateRail()
        for (index, x) in [CGFloat(76), CGFloat(314)].enumerated() {
            let friend = progress.selected(index == 0 ? .animal : .human)
            let companion = SKSpriteNode(texture: companionTexture(friend, frame: 0), size: CGSize(width: 144, height: 144))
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
        let dock = SKNode()
        dock.name = "control-dock"; dock.position = CGPoint(x: 195, y: 67)
        gameRoot.addChild(dock)
        let boosterTray = panel(width: 130, height: 58, point: CGPoint(x: 296.5, y: 84), parent: gameRoot)
        boosterTray.name = "booster-tray"; boosterTray.zPosition = -0.5
        boosterTray.fillColor = .clear; boosterTray.strokeColor = .clear
        for x in [CGFloat(74), 331] {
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

    private func bubble(_ color: Int) -> SKNode {
        bubbleArt(index: color)
    }

    private func point(_ cell: Cell) -> CGPoint {
        CGPoint(x: left + CGFloat(cell.column) * radius * 2 + CGFloat(cell.row % 2) * radius,
                y: ceiling - CGFloat(ceilingOffset) - CGFloat(cell.row) * radius * sqrt(3))
    }

    override func didFinishUpdate() { refreshGlassPresentation() }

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
        if menuKind == "map", mapTouch == nil, mapMomentum.isMoving,
           let route = levelMenu?.childNode(withName: "//map-route") {
            let offset = mapMomentum.advance(offset: route.position.y, by: delta)
            scrollMap(to: offset, preservingMomentum: true)
        }
        let canCount = !suspended && hasStartedPuzzle && attemptCounted && !finished && levelMenu == nil &&
            gameRoot.childNode(withName: "puzzle-coach") == nil && gameRoot.childNode(withName: "control-tip") == nil &&
            gameRoot.childNode(withName: "level-arrival") == nil &&
            !ProcessInfo.processInfo.arguments.contains(where: { $0.hasSuffix("-preview") })
        if canCount && timedPressure.advance(by: delta, level: activeLevel, canDescend: !aiming && projectile == nil && !loadingBubble && !ceilingMoving, balanceVersion: pressureBalanceVersion) {
            ceilingOffset = min(240, ceilingOffset + activeLevel.timedCeilingStep)
            positionCeiling(animated: true)
            if board.bubbles.keys.contains(where: { point($0).y < CGFloat(BubbleGeometry.lossLine) }) { finish(success: false) }
            else { saveCheckpoint() }
        }

        guard !suspended, currentTime - lastLivesRefresh >= 1 else { return }
        lastLivesRefresh = currentTime
        if menuKind == "lives" { refreshLivesScreen() }
        if menuKind == "map", let label = levelMenu?.childNode(withName: "//map-tries") as? SKLabelNode {
            label.text = "♥ \(progress.lives(for: progress.unlockedLevel).available)"
        }
        if menuKind == "map", let route = levelMenu?.childNode(withName: "//map-route") {
            // Also honor Reduce Motion/Low Power changes while the map is standing still.
            updateRoadMomentMotion(in: route)
        }
        if finished, let label = gameRoot.childNode(withName: "//result-tries") as? SKLabelNode {
            let state = progress.lives(for: level, challenge: challengeMode)
            label.text = "\(state.available)/5 tries" + (state.available < 5 ? " • +1 in " + state.countdown(at: Date()) : "")
            if !won, let button = gameRoot.childNode(withName: "//result-next"),
               let title = button.children.compactMap({ $0 as? SKLabelNode }).first {
                title.text = state.available > 0 ? "Try again" : "Wait for a try"
            }
        }
    }

    private func startLevel(restoring: Bool = false) {
        // Absorb a rapid second tap on Play while the new playfield appears.
        puzzleInputReadyAt = ProcessInfo.processInfo.systemUptime + 0.18
        let saved = restoring ? attemptCheckpoint : nil
        if let saved { level = saved.level; challengeMode = saved.challenge ?? false }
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
        earnedMedals = []; earnedCourtyardSouvenir = false
        earnedDailyReward = false
        shots = activeLevel.shots
        rainbowLeft = 1 + progress.adventure.rainbowGifts
        bombLeft = 1 + progress.adventure.bombGifts
        freeRainbow = !challengeMode; freeBomb = !challengeMode
        if challengeMode { shots = max(12, shots * 3 / 4); rainbowLeft = 0; bombLeft = 0 }
        attemptShotBudget = saved.map { $0.shotBudget ?? max($0.shots, activeLevel.shots) } ?? shots
        armed = nil
        loadingBubble = false
        aimGesture.cancel()
        aimTouch = nil
        gameRoot.childNode(withName: "cancel-cue")?.isHidden = true
        colorBag.removeAll()
        gameRoot.isPaused = false
        for name in ["rainbow", "bomb"] { gameRoot.childNode(withName: name)?.isHidden = false }
        for index in 0..<2 {
            let friend = progress.selected(index == 0 ? .animal : .human)
            let sprite = gameRoot.childNode(withName: "companion-\(index)") as? SKSpriteNode
            sprite?.removeAllActions()
            sprite?.texture = companionTexture(friend, frame: 0)
            sprite?.position.y = 134
            sprite?.zRotation = 0
            sprite?.zPosition = 0
            sprite?.xScale = index == 1 ? -1 : 1
            if index == 0 && !UIAccessibility.isReduceMotionEnabled && !ProcessInfo.processInfo.isLowPowerModeEnabled { sprite?.run(.repeatForever(.sequence([.scaleY(to: 1.015, duration: 1.5), .scaleY(to: 1, duration: 1.5)])), withKey: "breathing") }
        }
        score = 0
        questPlay = QuestPlay()
        attemptCounted = false
        gameRoot.childNode(withName: "handwheel")?.zRotation = 0
        gameRoot.childNode(withName: "cannon")?.removeAction(forKey: "cannon-recoil")
        gameRoot.childNode(withName: "cannon")?.position = origin
        gameRoot.childNode(withName: "cannon")?.zRotation = 0
        for name in ["level-arrival", "target-feedback", "victory-confetti"] { gameRoot.childNode(withName: name)?.removeFromParent() }
        completedQuest = nil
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
            let node = board.specials[cell].map { specialBubble($0) } ?? bubble(color)
            node.position = point(cell)
            playfield.addChild(node)
            nodes[cell] = node
        }
        if saved == nil { currentColor = availableColor(); nextColor = availableColor() }
        reload()
        refreshHUD()
        addQuestMarker()
        decoratePuzzleBubbles()
        applyCompanionPins()
        updateControlLayout()
        saveCheckpoint()
        showPracticeHint()

    }

    private func makeMenu(background: String) -> SKNode {
        glassHost?.reset(); gameRoot.isHidden = false
        mapMomentum.stop()
        saveCheckpoint()
        profiles.persistActive()
        childNode(withName: "outgoing-menu")?.removeFromParent()
        if let outgoing = levelMenu, glassHost == nil, !FestivalStyle.quiet,
           let texture = view?.texture(from: outgoing, crop: CGRect(origin: .zero, size: size)) {
            // A flat image carries the fade; outgoing controls leave the tree immediately.
            let snapshot = SKSpriteNode(texture: texture, size: size)
            snapshot.name = "outgoing-menu"; snapshot.zPosition = 39
            snapshot.position = CGPoint(x: size.width / 2, y: size.height / 2)
            addChild(snapshot)
            snapshot.run(.sequence([.wait(forDuration: 0.18), .removeFromParent()]))
        }
        levelMenu?.removeFromParent()
        journeyTextures.removeAll(); journeyImages.removeAll()
        gameRoot.childNode(withName: "puzzle-coach")?.removeFromParent()
        gameRoot.childNode(withName: "level-arrival")?.removeFromParent()
        clearShotFeedback()
        gameRoot.childNode(withName: "victory-confetti")?.removeFromParent()
        mapTouch = nil
        aiming = false
        aimGesture.cancel()
        aimTouch = nil
        gameRoot.childNode(withName: "cancel-cue")?.isHidden = true
        guide.removeAllChildren()
        gameRoot.isPaused = true
        gameRoot.removeAction(forKey: "control-help")
        view?.preferredFramesPerSecond = 30
        let overlay = SKNode()
        overlay.zPosition = 40
        addChild(overlay)
        levelMenu = overlay
        if glassHost == nil { FestivalStyle.reveal(overlay) }
        updateMusic()
        let art = SKSpriteNode(imageNamed: background)
        if let image = UIImage(named: background) { art.userData = ["glassImage": image] as NSMutableDictionary }
        art.size = size
        art.position = CGPoint(x: size.width / 2, y: size.height / 2)
        overlay.addChild(art)
        return overlay
    }

    private func menuButton(_ title: String, name: String, point: CGPoint, parent: SKNode, width: CGFloat = 270, height: CGFloat = 60) {
        let button = SKShapeNode(rectOf: CGSize(width: width, height: height), cornerRadius: min(28, height / 2))
        button.position = point
        button.name = name
        let secondary = (name == "result-next" && parent.childNode(withName: "result-play") != nil) || name == "home" || name.hasPrefix("host-quest-") || name == "project-visit-host" || name.hasPrefix("setting-") || name.contains("back") || name.hasSuffix("-close") ||
            ["title-visit", "title-levels", "courtyard-quest", "courtyard-levels", "courtyard-return", "market-return", "buddy-later", "game-map", "game-restart", "settings", "players", "game-music", "sound-levels", "control-settings", "play-results", "tutorial", "map-extras", "map-current-level", "friends", "album-open", "open-wheel", "map-objective", "garden-open", "daily-open", "music-down", "music-up", "effects-down", "effects-up"].contains(name)
        button.fillColor = secondary ? FestivalStyle.teal : FestivalStyle.actionCoral
        FestivalStyle.finish(button, as: .lacquer)
        button.userData = ["glassRole": secondary ? "secondary" : "primary"] as NSMutableDictionary
        button.userData?["isControl"] = true
        parent.addChild(button)
        label(title, size: min(23, (width - 28) / max(1, CGFloat(title.count) * 0.58)), point: .zero, parent: button)
        if let text = button.children.first as? SKLabelNode {
            text.verticalAlignmentMode = .center
            if title.contains("\n") {
                text.numberOfLines = 2; text.fontSize = 15
                text.preferredMaxLayoutWidth = width - 20
            } else {
                fitLabel(text, width: width - 28)
            }
        }
        let symbols = ["Explore Map": "map.fill", "Back to the map": "map.fill", "Back to the wheel": "gift.fill", "Spin": "sparkles", "Festival map": "map.fill", "Neighbors": "person.2.fill", "Prize Wheel": "gift.fill", "Pins": "star.circle.fill"]
        if let symbol = symbols[title] {
            let icon = questIcon(symbol, size: 20, color: .white)
            icon.position.x = -width / 2 + 23; button.addChild(icon)
            if let text = button.children.first as? SKLabelNode {
                text.position.x = 12
                fitLabel(text, width: width - 64)
            }
        }
        let navigationRows = ["sound-levels": "speaker.wave.2.fill", "control-settings": "hand.point.up.left.fill",
                              "tutorial": "questionmark.circle", "play-results": "chart.bar.fill"]
        if name.hasPrefix("setting-") || navigationRows[name] != nil {
            // Quiet rows share the containing card; only the state badge is boxed.
            button.fillColor = .clear; button.strokeColor = .clear; button.fillTexture = nil
            button.userData?.removeObject(forKey: "glassRole")
            guard let words = button.children.first as? SKLabelNode else { return }
            words.fontSize = 17; words.horizontalAlignmentMode = .left
            if name.hasPrefix("setting-"), let separator = title.range(of: ": ", options: .backwards) {
                words.text = String(title[..<separator.lowerBound])
                words.position.x = -width / 2 + 10; fitLabel(words, width: width - 88)
                let state = String(title[separator.upperBound...])
                let badge = SKShapeNode(rectOf: CGSize(width: 50, height: 26), cornerRadius: 13)
                badge.position.x = width / 2 - 28
                badge.fillColor = state == "On" ? FestivalStyle.teal : UIColor.white.withAlphaComponent(0.10)
                badge.strokeColor = FestivalStyle.cream.withAlphaComponent(0.35); badge.lineWidth = 1; button.addChild(badge)
                label(state, size: 13, point: .zero, parent: badge)
                (badge.children.last as? SKLabelNode)?.verticalAlignmentMode = .center
            } else if let symbol = navigationRows[name] {
                let icon = questIcon(symbol, size: 21, color: FestivalStyle.cream)
                icon.position.x = -width / 2 + 15; button.addChild(icon)
                words.position.x = -width / 2 + 42; fitLabel(words, width: width - 76)
                let arrow = questIcon("chevron.right", size: 12, color: FestivalStyle.cream)
                arrow.position.x = width / 2 - 10; button.addChild(arrow)
            }
            let line = SKShapeNode(rectOf: CGSize(width: width - 20, height: 0.5))
            line.position.y = -height / 2; line.fillColor = .white.withAlphaComponent(0.10)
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
        let icon = questIcon(symbol, size: 22, color: .white)
        icon.position.x = x; button.addChild(icon)
        (button.children.first as? SKLabelNode)?.position.x = 12
    }

    private var campaignActionTitle: String {
        if let saved = progress.checkpoint {
            let mode = saved.challenge == true ? "challenge" : "level"
            return "Resume \(mode) \(saved.level + 1)"
        }
        let index = progress.unlockedLevel
        let verb = progress.stars(index) > 0 ? "Replay" : "Play"
        return "\(verb) level \(index + 1)"
    }

    private func showTitle() {
        leaveDailyPuzzle()
        homeArea = nil
        menuKind = "title"
        let overlay = makeMenu(background: "festival-day")
        let portrait = SKSpriteNode(imageNamed: "festival-title-group-logo")
        portrait.name = "title-illustration"; portrait.size = CGSize(width: 342, height: 228)
        portrait.position = CGPoint(x: 195, y: 665); overlay.addChild(portrait)
        let continuePanel = panel(width: 342, height: 202, point: CGPoint(x: 195, y: 410), parent: overlay)
        continuePanel.name = "continue-panel"; continuePanel.fillColor = FestivalStyle.actionCoral
        continuePanel.userData?["glassRole"] = "primary"
        FestivalStyle.finish(continuePanel, as: .lacquer)
        // One visual play card; its transparent hit area adds no nested panel.
        let play = SKShapeNode(rectOf: CGSize(width: 342, height: 202), cornerRadius: 20)
        play.position = continuePanel.position; play.name = "start-continue"
        play.fillColor = .clear; play.strokeColor = .clear; overlay.addChild(play)
        play.userData = ["isControl": true] as NSMutableDictionary
        let welcome = SKLabelNode(fontNamed: "AvenirNext-Bold")
        welcome.name = "welcome-player"; welcome.text = "Welcome, \(profiles.active.name)"
        welcome.fontSize = 18; welcome.numberOfLines = 2; welcome.preferredMaxLayoutWidth = 300
        welcome.lineBreakMode = .byCharWrapping; welcome.verticalAlignmentMode = .center
        welcome.position = CGPoint(x: 0, y: 67); play.addChild(welcome)
        let icon = questIcon("play.fill", size: 30, color: .white)
        icon.position = CGPoint(x: -126, y: 12); play.addChild(icon)
        let area = progress.currentLevel / LevelCatalog.levelsPerArea
        label(campaignActionTitle, size: 25, point: CGPoint(x: 18, y: 9), parent: play)
        if let heading = play.children.last as? SKLabelNode { fitLabel(heading, width: 258) }
        if let project = progress.festivalProject(area: area), !project.complete, progress.checkpoint?.challenge != true {
            label(project.milestonePreview, size: 16, point: CGPoint(x: 0, y: -28), parent: play)
            if let hint = play.children.last as? SKLabelNode { fitLabel(hint, width: 310) }
        }
        label("Saved on this device \u{2022} \(progress.totalStars) stars", size: 14,
              point: CGPoint(x: 0, y: -73), parent: play)
        let visit = area < 3 ? "Visit " + FestivalHost.all[area].name : "Festival"
        menuButton(visit, name: "title-visit", point: CGPoint(x: 108, y: 231), parent: overlay, width: 164, height: 56)
        menuButton("Levels", name: "title-levels", point: CGPoint(x: 282, y: 231), parent: overlay, width: 164, height: 56)
        menuButton("Player name", name: "players", point: CGPoint(x: 151, y: 145), parent: overlay, width: 218, height: 48)
        decorateMenuIcon("person.fill", name: "players", parent: overlay, x: -82)
        let settings = panel(width: 48, height: 48, point: CGPoint(x: 315, y: 145), parent: overlay)
        settings.name = "settings"; settings.fillColor = UIColor(white: 0.96, alpha: 1)
        settings.userData?["glassRole"] = "light"
        settings.userData?["isControl"] = true
        let gear = questIcon("gearshape.fill", size: 26, color: FestivalStyle.ink); settings.addChild(gear)
    }

    private func showPlayers(message: String? = nil) {
        menuKind = "players"
        let overlay = makeMenu(background: "festival-courtyard")
        panel(width: 342, height: 625, point: CGPoint(x: 195, y: 435), parent: overlay)
        label("Player names", size: 27, point: CGPoint(x: 195, y: 708), parent: overlay)
        label("Each name has its own save", size: 16, point: CGPoint(x: 195, y: 674), parent: overlay)
        playersPage = min(max(0, playersPage), (profiles.players.count - 1) / 4)
        for (row, player) in profiles.players.dropFirst(playersPage * 4).prefix(4).enumerated() {
            let y = CGFloat(613 - row * 79)
            menuButton(player.name + (player.id == profiles.active.id ? " ✓" : ""), name: "player-\(player.id)", point: CGPoint(x: 195, y: y), parent: overlay, width: 300, height: 53)
            label("\(GameProgress(defaults: profiles.defaults(for: player)).currentLevel + 1) • Saved on this device", size: 12, point: CGPoint(x: 195, y: y - 37), parent: overlay)
        }
        if profiles.players.count > 4 {
            menuButton("‹", name: "players-prev", point: CGPoint(x: 69, y: 291), parent: overlay, width: 60, height: 44)
            label("\(playersPage + 1)/\((profiles.players.count + 3) / 4)", size: 16, point: CGPoint(x: 195, y: 285), parent: overlay)
            menuButton("›", name: "players-next", point: CGPoint(x: 321, y: 291), parent: overlay, width: 60, height: 44)
        }
        menuButton("Add a player name", name: "player-create", point: CGPoint(x: 195, y: 231), parent: overlay, height: 48)
        menuButton("Rename \(profiles.active.name)", name: "player-rename", point: CGPoint(x: 195, y: 172), parent: overlay, height: 44)
        if let message { label(message, size: 12, point: CGPoint(x: 195, y: 118), parent: overlay) }
        menuButton("Main menu", name: "home", point: CGPoint(x: 195, y: 65), parent: overlay, height: 44)
    }

    private func enterPlayer(_ id: String) {
        announcedWelcomeArea = nil
        welcomedCompanion = nil
        saveCheckpoint()
        guard profiles.select(id) else { return }
        progress = profiles.makeProgress()
        clearFinishedAttempt()
        selectedQuest = nil; introHost = nil; dialoguePage = 0
        gardenReturnHost = nil; questReturnMenu = "map"; returnMenu = "title"
        homeArea = nil
        dailyPuzzle = nil; playingDailyKey = nil; earnedDailyReward = false
        projectMastery = .noBoosters
        gardenSelection = .blossoms
        challengeMode = false
        level = progress.currentLevel
        mapArea = level / LevelCatalog.levelsPerArea
        gameRoot.removeAllActions()
        openCampaign()
    }

    private func openCampaign() {
        mapArea = progress.currentLevel / LevelCatalog.levelsPerArea
        if campaignInCourtyard { showCourtyardHome(); return }
        homeArea = mapArea == 0 ? 0 : nil
        if progress.checkpoint != nil { resumeSavedPuzzle() }
        else { showLevels(allowWelcome: true) }
    }

    private func namePlayer(rename: Bool) {
        requestPlayerName?(rename ? profiles.active.name : "") { [weak self] value in
            guard let self, let value else { return }
            if rename {
                self.showPlayers(message: self.profiles.renameActive(value) ? "Save renamed" : "Choose a unique valid name")
            } else if let player = self.profiles.create(name: value) {
                // create changes the active slot; do not save the outgoing board into it.
                self.progress = self.profiles.makeProgress()
                self.hasStartedPuzzle = false
                self.enterPlayer(player.id)
            } else { self.showPlayers(message: "Choose a unique valid name") }
        }
    }

    private func showFestival() { mapArea = progress.currentLevel / LevelCatalog.levelsPerArea; showLevels(allowWelcome: true) }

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
        menuButton("Festival map", name: "festival-menu", point: CGPoint(x: 195, y: 136), parent: overlay, height: 50)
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
        label("NEW AREA UNLOCKED", size: 12, point: CGPoint(x: 195, y: 771), parent: overlay)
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
        let continueTitle = action == "play" ? "Play level \(level + 1)" : action == "resume" ? "Resume level \(level + 1)" : "Explore Map"
        menuButton(continueTitle, name: "courtyard-welcome-explore", point: CGPoint(x: 195, y: 166), parent: overlay, width: 340, height: 54)
        menuButton("Main menu", name: "courtyard-welcome-back", point: CGPoint(x: 195, y: 87), parent: overlay, width: 176, height: 44)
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
            let style = FestivalCelebration.forArea(area)
            let icon = questIcon(style.symbol, size: 28, color: .systemYellow)
            icon.position = CGPoint(x: -143, y: -5); strip.addChild(icon)
            label("Clear all 20 levels: " + style.souvenir, size: 12, point: CGPoint(x: 14, y: -5), parent: strip)
            if let words = strip.children.last as? SKLabelNode { fitLabel(words, width: 280) }
        } else {
            for (index, reward) in rewards.prefix(2).enumerated() {
                let x = rewards.count == 1 ? CGFloat(0) : CGFloat(index == 0 ? -83 : 83)
                let portrait = SKSpriteNode(texture: companionTexture(reward, frame: 0), size: CGSize(width: 37, height: 37))
                portrait.position = CGPoint(x: x - 55, y: -3); strip.addChild(portrait)
                label(reward.name + (reward.kind == .animal ? " • Buddy" : " • Friend"), size: 13, point: CGPoint(x: x + 17, y: 8), parent: strip)
                if let words = strip.children.last as? SKLabelNode { fitLabel(words, width: 108) }
                label(progress.unlockLevelProgress(reward).replacingOccurrences(of: " area levels", with: " levels"), size: 13, point: CGPoint(x: x + 17, y: -9), parent: strip)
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
        if let scenery = overlay.children.first as? SKSpriteNode, let texture = scenery.texture {
            // Fill the whole visit with one undistorted painting, including behind the controls.
            let source = texture.size()
            let scale = max(width / source.width, size.height / source.height)
            let w = width / (source.width * scale)
            let h = size.height / (source.height * scale)
            if isConversation {
                // Frame the street identically in SpriteKit and the native glass backdrop.
                let zoom = max(width / source.width, size.height / (source.height * 0.66))
                scenery.size = CGSize(width: source.width * zoom, height: source.height * zoom)
                scenery.position = CGPoint(x: width / 2, y: scenery.size.height / 2)
            } else {
                scenery.texture = SKTexture(rect: CGRect(x: (1 - w) / 2, y: 0, width: w, height: h), in: texture)
            }
            scenery.name = "visit-scenery"
        }

        let art = SKCropNode()
        let height = (isConversation ? size.height : 688) - bottom
        let mask = SKSpriteNode(color: .white, size: CGSize(width: width, height: height))
        mask.position = CGPoint(x: width / 2, y: bottom + height / 2)
        art.maskNode = mask
        overlay.addChild(art)

        let building = projectDisplay(status.project, stage: status.stage, includeGuests: false)
        let scale: CGFloat = isConversation ? 3.95 : min(2.30, (height - 30) / 144)
        building.setScale(scale)
        let baseline = isConversation ? bottom - 18 : bottom + min(112, height - 132 * scale - 12)
        building.position = CGPoint(x: isConversation ? width / 2 : width * 0.68, y: baseline)
        art.addChild(building)

        let side = min(isConversation ? 368 : 324, height)
        let resident = SKSpriteNode(texture: portrait, size: CGSize(width: side, height: side))
        resident.name = "visit-portrait-" + id
        resident.anchorPoint = CGPoint(x: 0.5, y: 0)
        resident.position = CGPoint(x: isConversation ? width / 2 : width * 0.275, y: bottom - 5)
        resident.zPosition = 2
        art.addChild(resident)
        return (art, building, resident)
    }

    private func showCourtyardHome(area: Int = 1, revealStage: Bool = false, marketHome: Bool = false) {
        guard (0...2).contains(area), let host = FestivalHost.all.first(where: { $0.area == area }),
              progress.hostIsAvailable(host), let status = progress.festivalProject(area: area) else { return }
        leaveDailyPuzzle()
        let isHome = area == Self.summerCourtyard || (area == 0 && marketHome)
        homeArea = isHome ? area : nil
        mapArea = area
        menuKind = isHome ? "courtyard-home" : "host-visit"
        let overlay = makeMenu(background: LevelCatalog.areas[area].background)
        overlay.name = menuKind
        let (art, pavilion, resident) = addVisitArt(status: status, portrait: atlasTexture("festival-hosts", index: host.portraitIndex),
                                                    id: host.id, bottom: 220, to: overlay)

        let header = panel(width: 342, height: 84, point: CGPoint(x: 195, y: 733), parent: overlay)
        let saved = progress.checkpoint
        let continueLevel = saved?.level ?? progress.unlockedLevel
        let place = area == 0 ? "Hana’s market stall" : area == 2 ? "Aki’s lantern walk" : LevelCatalog.areas[area].name
        label(place, size: 28, point: CGPoint(x: 0, y: 4), parent: header)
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
        } else if revealStage && status.stage > 0 {
            let milestone = milestones[status.stage - 1]
            caption = milestone.prefix(1).uppercased() + String(milestone.dropFirst()) + "!"
        } else if let invitation = status.hostInvitation,
                  progress.advancesFestivalProject(status.project, level: continueLevel, challenge: saved?.challenge == true) {
            caption = host.name + ": " + invitation
        } else if next == 1 {
            caption = "Clear one new level here and " + milestones[status.stage]
        } else {
            caption = "\(next) more levels until " + milestones[status.stage]
        }
        label(caption, size: 14, point: CGPoint(x: 0, y: -24), parent: header)
        if let text = header.children.last as? SKLabelNode {
            text.name = "host-milestone-caption"
            fitLabel(text, width: 312)
        }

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
            let palette: [UIColor] = [FestivalStyle.coral, FestivalStyle.brass, FestivalStyle.teal]
            let style = quests.first.flatMap { progress.adventure.completed($0) ? progress.adventure.style($0) : nil } ?? 0
            let wheel = courtyardPinwheel(color: palette[style], unveiling: revealStage && status.stage == 2)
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

        menuButton(campaignActionTitle,
                   name: "continue-stop", point: CGPoint(x: 122, y: 165), parent: overlay, width: 196, height: 58)
        if !isHome {
            menuButton("Level map", name: "host-visit-back", point: CGPoint(x: 299, y: 165), parent: overlay, width: 134, height: 48)
            let hint = quests.isEmpty ? "Hana’s first side quest opens after level 3" : quests.count == 1 ? "Optional side quest" : "Optional side quests"
            label(hint, size: 14, point: CGPoint(x: 195, y: 108), parent: overlay)
            for (index, quest) in quests.enumerated() {
                let x: CGFloat = quests.count == 1 ? 195 : (index == 0 ? 106 : 284)
                let title = progress.adventure.hasPendingReward(quest) ? "Collect " + (quest.id == "toy" ? "toy reward" : "quest reward") : quest.title
                menuButton(title, name: "host-quest-" + quest.id, point: CGPoint(x: x, y: 76), parent: overlay, width: quests.count == 1 ? 224 : 164, height: 44)
            }
            return
        }
        let pending = quests.contains { progress.adventure.hasPendingReward($0) }
        let questTitle: String
        if area == 0 { questTitle = pending ? "Claim reward" : "Side quests" }
        else { questTitle = pending ? "Claim pinwheel\ndecoration" : "Ren’s quest" }
        menuButton(questTitle, name: "courtyard-quest", point: CGPoint(x: 299, y: 165),
                   parent: overlay, width: 134, height: 48)
        for (index, item) in [("Levels", "courtyard-levels"), ("Album", "album-open"), ("Main menu", "home")].enumerated() {
            menuButton(item.0, name: item.1, point: CGPoint(x: 79 + CGFloat(index) * 116, y: 86),
                       parent: overlay, width: 106, height: 44)
        }
    }

    private func showLevels(allowWelcome: Bool = false) {
        if mapArea == homeArea || (mapArea == Self.summerCourtyard && allowWelcome && campaignInCourtyard) {
            showCourtyardHome(area: mapArea, marketHome: mapArea == 0); return
        }
        homeArea = nil
        leaveDailyPuzzle()
        menuKind = "map"
        let overlay = makeMenu(background: LevelCatalog.areas[min(mapArea, LevelCatalog.areas.count - 1)].background)
        journeyTextures.removeAll(); journeyImages.removeAll()
        // The scrolling world is the only map background, not a layer over a second scene.
        (overlay.children.first as? SKSpriteNode)?.removeFromParent()
        let crop = SKCropNode(); crop.name = "map-viewport"
        let mask = SKShapeNode(rect: CGRect(x: 0, y: 0, width: 390, height: 844))
        mask.fillColor = .white; mask.strokeColor = .clear; crop.maskNode = mask; overlay.addChild(crop)
        let route = SKNode(); route.name = "map-route"; crop.addChild(route)
        let scenery = SKNode(); scenery.name = "journey-scenery"; route.addChild(scenery)
        for index in 0..<LevelCatalog.levelCount {
            let current = index == progress.unlockedLevel
            let stop = SKShapeNode(circleOfRadius: current ? 29 : 25)
            stop.position = FestivalMapLayout.position(index)
            stop.name = index <= progress.unlockedLevel ? "level-\(index)" : "locked"
            stop.userData = ["isControl": index <= progress.unlockedLevel] as NSMutableDictionary
            stop.fillColor = current ? FestivalStyle.coral : progress.stars(index) > 0 ? FestivalStyle.brass : UIColor(red: 0.39, green: 0.47, blue: 0.51, alpha: 1)
            stop.strokeColor = current ? .systemYellow : .white; stop.lineWidth = current ? 4 : 2
            stop.zPosition = 5; route.addChild(stop)
            if FestivalEvent.forLevel(index) != nil {
                if !current { stop.strokeColor = FestivalStyle.brass; stop.lineWidth = 3 }
                let finale = questIcon("sparkles", size: 12, color: .systemYellow)
                finale.name = "map-finale-mark"; finale.position = CGPoint(x: -19, y: 18); stop.addChild(finale)
            }
            label("\(index + 1)", size: current ? 29 : 23, point: .zero, parent: stop)
            if let number = stop.children.last as? SKLabelNode {
                number.name = "map-level-number"; number.verticalAlignmentMode = .center
                number.fontColor = !current && progress.stars(index) > 0 ? FestivalStyle.ink : .white
                fitLabel(number, width: current ? 48 : 40)
            }
            if !current && (index > progress.unlockedLevel || progress.stars(index) > 0) {
                let state = questIcon(index > progress.unlockedLevel ? "lock.fill" : "checkmark.circle.fill",
                                      size: 13, color: index > progress.unlockedLevel ? UIColor.white.withAlphaComponent(0.8) : .systemGreen)
                state.name = index > progress.unlockedLevel ? "map-lock-mark" : "map-complete-mark"
                state.position = CGPoint(x: 17, y: -17); stop.addChild(state)
            }
            if index <= progress.unlockedLevel, LevelCatalog.level(index).objective != .clear {
                let badge = SKShapeNode(circleOfRadius: 9)
                badge.name = "map-objective-\(index)"; badge.fillColor = .white; badge.strokeColor = .systemOrange
                badge.position = CGPoint(x: 17, y: 19); badge.zPosition = 1
                badge.addChild(questIcon(LevelCatalog.level(index).objective.symbol, size: 11, color: .systemOrange)); stop.addChild(badge)
            }
            if current {
                let backing = panel(width: 52, height: 20, point: CGPoint(x: 0, y: -41), parent: stop)
                backing.name = "map-tries-background"; backing.fillColor = FestivalStyle.ink; backing.strokeColor = .clear
                let tries = SKLabelNode(fontNamed: "AvenirNext-Bold")
                tries.name = "map-tries"; tries.text = "♥ \(progress.lives(for: index).available)"
                tries.fontSize = 11; tries.position = CGPoint(x: 0, y: -45); stop.addChild(tries)
            }
        }
        let heading = panel(width: 350, height: 56, point: CGPoint(x: 195, y: 754), parent: overlay)
        heading.name = "map-journey-header"; heading.fillColor = FestivalStyle.ink
        heading.userData?["isControl"] = true
        let saved = progress.checkpoint
        menuButton(campaignActionTitle,
                   name: saved == nil ? "continue-stop" : "map-resume", point: CGPoint(x: 195, y: 154), parent: overlay, width: 342, height: 54)
        let market = progress.currentLevel < LevelCatalog.levelsPerArea
        menuButton(market ? "Market" : campaignInCourtyard ? "Courtyard" : "Main menu", name: market ? "market-return" : campaignInCourtyard ? "courtyard-return" : "home", point: CGPoint(x: 99, y: 84), parent: overlay, width: 154, height: 44)
        menuButton("Extras", name: "map-extras", point: CGPoint(x: 291, y: 84), parent: overlay, width: 154, height: 44)
        let focus = min(LevelCatalog.levelCount - 1, max(0, mapArea * LevelCatalog.levelsPerArea))
        let levelToFocus = mapArea == progress.unlockedLevel / LevelCatalog.levelsPerArea ? progress.unlockedLevel : focus
        scrollMap(to: FestivalMapLayout.focusedOffset(local: levelToFocus))
    }

    func scrollMap(to offset: CGFloat, preservingMomentum: Bool = false) {
        if !preservingMomentum { mapMomentum.stop() }
        guard let route = levelMenu?.childNode(withName: "//map-route"), let overlay = levelMenu else { return }
        route.position.y = FestivalMapLayout.scrollOffset(offset)
        addProjectSites(to: route)
        for site in route.children where site.name?.hasPrefix("project-site-") == true || site.name == "journey-landmark" {
            site.isHidden = false
            let frame = site.calculateAccumulatedFrame().offsetBy(dx: route.position.x, dy: route.position.y)
            site.isHidden = !FestivalMapLayout.viewport.contains(frame)
        }
        for stop in route.children where stop.name == "locked" || stop.name?.hasPrefix("level-") == true {
            let centerY = stop.position.y + route.position.y
            stop.isHidden = centerY - 56 < FestivalMapLayout.viewport.minY || centerY + 32 > FestivalMapLayout.viewport.maxY
        }
        let viewedLevel = FestivalMapLayout.level(at: 428 - route.position.y)
        let viewedArea = viewedLevel / LevelCatalog.levelsPerArea
        if mapArea != viewedArea { mapArea = viewedArea; updateMusic() }
        if overlay.childNode(withName: "map-side-quests")?.userData?["area"] as? Int != viewedArea {
            addJourneySideQuests(to: overlay)
            refreshProjectSummary(in: overlay)
        }
        if let current = route.childNode(withName: "level-\(progress.unlockedLevel)"), current.isHidden {
            if overlay.childNode(withName: "map-current-level") == nil {
                menuButton("Current level", name: "map-current-level", point: CGPoint(x: 291, y: 684), parent: overlay, width: 146, height: 44)
                overlay.childNode(withName: "map-current-level")?.zPosition = 8
            }
        } else { overlay.childNode(withName: "map-current-level")?.removeFromParent() }
        let reserved = mapControlFrames(in: overlay)
        for stop in route.children where !stop.isHidden && (stop.name == "locked" || stop.name?.hasPrefix("level-") == true || stop.name?.hasPrefix("project-site-") == true || stop.name == "journey-landmark") {
            let frame = stop.calculateAccumulatedFrame().offsetBy(dx: route.position.x, dy: route.position.y)
            stop.isHidden = reserved.contains { $0.intersects(frame) }
        }
        let markerFrames = route.children.filter { !$0.isHidden && ($0.name == "locked" || $0.name?.hasPrefix("level-") == true) }
            .map { $0.calculateAccumulatedFrame().insetBy(dx: -3, dy: -3) }
        for landmark in route.children where !landmark.isHidden && landmark.name == "journey-landmark" {
            // In particular, leave the current level's life count unobstructed.
            let frame = landmark.calculateAccumulatedFrame()
            landmark.isHidden = markerFrames.contains { $0.intersects(frame) }
        }
        updateJourneyScenery(route: route)
        updateRoadMomentMotion(in: route)
    }

    private func mapControlFrames(in overlay: SKNode) -> [CGRect] {
        ["map-current-level", "map-side-quests"].compactMap { name in
            guard let control = overlay.childNode(withName: name), !control.isHidden else { return nil }
            return control.calculateAccumulatedFrame().insetBy(dx: -6, dy: -6)
        }
    }

    private func updateJourneyScenery(route: SKNode) {
        guard let scenery = route.childNode(withName: "journey-scenery") else { return }
        let visible = FestivalMapLayout.visibleSegments(offset: route.position.y)
        for node in scenery.children {
            if let raw = node.userData?["segment"] as? Int, !visible.contains(raw) { node.removeFromParent() }
        }
        journeyTextures = journeyTextures.filter { visible.contains($0.key) }
        journeyImages = journeyImages.filter { visible.contains($0.key) }
        let friends = Companion.all
        for segment in visible where scenery.childNode(withName: "journey-segment-\(segment)") == nil {
            let node = SKNode(); node.name = "journey-segment-\(segment)"
            node.userData = ["segment": segment] as NSMutableDictionary
            let y = CGFloat(segment) * FestivalMapLayout.segmentHeight
            node.position.y = y; scenery.addChild(node)
            let texture = journeyTexture(segment: segment)
            let artHeight = FestivalMapLayout.tileHeight + (segment == 0 ? 192 : 0)
            let art = SKSpriteNode(texture: texture, size: CGSize(width: 390, height: artHeight))
            if let image = journeyImages[segment] { art.userData = ["glassImage": image] as NSMutableDictionary }
            art.position = CGPoint(x: 195, y: FestivalMapLayout.segmentHeight + FestivalMapLayout.blendHeight / 2 - artHeight / 2); art.zPosition = -20 + CGFloat(segment) * 0.001
            node.addChild(art)
            for slot in 0..<3 where !friends.isEmpty {
                guard let foot = FestivalMapLayout.visitorFoot(segment: segment, slot: slot),
                      !FestivalProject.all.contains(where: { project in
                          (0..<4).contains { step in
                              let site = project.sitePosition(stage: step)
                              return abs(foot.x - site.x) < 92 && foot.y > site.y - 55 && foot.y < site.y + 115
                          }
                      }) else { continue }
                let roll = FestivalMapLayout.variant(segment, salt: slot + 1)
                let visitor = SKNode(); visitor.name = "journey-visitor"
                visitor.position = CGPoint(x: foot.x, y: foot.y - y)
                visitor.zPosition = 1
                let shadow = SKShapeNode(ellipseOf: CGSize(width: 32, height: 7))
                shadow.fillColor = FestivalStyle.shadow; shadow.strokeColor = .clear; visitor.addChild(shadow)
                let friend = friends[roll % friends.count]
                let sprite = SKSpriteNode(texture: companionTexture(friend, frame: 0), size: CGSize(width: 48, height: 48))
                sprite.position.y = 24; sprite.xScale = slot == 1 ? -1 : 1; visitor.addChild(sprite)
                if !FestivalStyle.quiet {
                    sprite.run(.repeatForever(.sequence([.scaleY(to: 1.015, duration: 2.5), .scaleY(to: 1, duration: 2.5)])))
                }
                node.addChild(visitor)
            }
        }
        let reserved = levelMenu.map { mapControlFrames(in: $0) } ?? []
        let markers = route.children.filter { !$0.isHidden && ($0.name == "locked" || $0.name?.hasPrefix("level-") == true) }
        for segment in scenery.children {
            for visitor in segment.children where visitor.name == "journey-visitor" {
                let footY = route.position.y + segment.position.y + visitor.position.y
                let frame = CGRect(x: visitor.position.x - 28, y: footY - 5, width: 56, height: 60)
                let foot = CGPoint(x: visitor.position.x, y: segment.position.y + visitor.position.y)
                let body = FestivalMapLayout.visitorBody(at: foot), shadow = FestivalMapLayout.visitorShadow(at: foot)
                let overlapsMarker = markers.contains { marker in
                    let radius: CGFloat = marker.name == "level-\(progress.unlockedLevel)" ? 31 : 27
                    if FestivalMapLayout.visitorClearance(at: foot, from: marker.position) < radius + 2 { return true }
                    return marker.children.contains { detail in
                        guard let name = detail.name, name != "map-level-number" else { return false }
                        let box = detail.calculateAccumulatedFrame().offsetBy(dx: marker.position.x, dy: marker.position.y).insetBy(dx: -2, dy: -2)
                        return box.intersects(body) || box.intersects(shadow)
                    }
                }
                visitor.isHidden = overlapsMarker || footY - 5 < FestivalMapLayout.viewport.minY || footY + 54 > FestivalMapLayout.viewport.maxY || reserved.contains { $0.intersects(frame) }
                visitor.isPaused = visitor.isHidden || FestivalStyle.quiet
            }
        }
    }

    private func journeyTexture(segment: Int) -> SKTexture {
        if let cached = journeyTextures[segment] { return cached }
        if let name = FestivalArtwork.journeyName(for: segment),
           let path = Bundle.main.path(forResource: name, ofType: nil),
           let image = UIImage(contentsOfFile: path) {
            // These are windows from one continuous painting. No live crossfade can split its road.
            // Bypass UIImage's global name cache so offscreen windows can be released.
            journeyImages[segment] = image
            let texture = SKTexture(image: image)
            journeyTextures[segment] = texture
            return texture
        }
        let area = FestivalMapLayout.artworkArea(segment: segment)
        let scenery = FestivalMapLayout.mapScenery(area: area)
        let sourceName = scenery?.mapArtwork ?? (area == 2 || area == 4 ? "festival-map" : "festival-map-day")
        let calmArtwork = FestivalArtwork.mapName(for: area).flatMap { UIImage(named: $0) }
        let source = calmArtwork ?? UIImage(named: sourceName)!
        let region = calmArtwork == nil ? (scenery?.mapRegion ?? CGRect(x: 0, y: 0, width: 1, height: 1)) : CGRect(x: 0, y: 0, width: 1, height: 1)
        let cg = source.cgImage!
        let top: CGFloat = calmArtwork == nil ? FestivalMapLayout.sourceTop(area: area) : 0
        let pixels = CGRect(x: region.minX * CGFloat(cg.width),
                            y: (1 - region.maxY + top * region.height) * CGFloat(cg.height),
                            width: region.width * CGFloat(cg.width), height: region.height * (1 - top) * CGFloat(cg.height))
        let artwork = UIImage(cgImage: cg.cropping(to: pixels) ?? cg)
        let format = UIGraphicsImageRendererFormat(); format.scale = 2
        let renderHeight = FestivalMapLayout.tileHeight + (segment == 0 ? 192 : 0)
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 390, height: renderHeight), format: format)
        let image = renderer.image { drawing in
            let context = drawing.cgContext
            // One authored street fills the map. Only the scenery joins are blended.
            artwork.draw(in: CGRect(x: 0, y: 0, width: 390, height: FestivalMapLayout.tileHeight))
            let height = FestivalMapLayout.tileHeight
            if segment == 0 {
                // Extend the starting street below the first level, avoiding a second backdrop behind the controls.
                if let image = artwork.cgImage,
                   let paving = image.cropping(to: CGRect(x: 0, y: CGFloat(image.height) * 0.8, width: CGFloat(image.width), height: CGFloat(image.height) * 0.2)) {
                    UIImage(cgImage: paving).draw(in: CGRect(x: 0, y: height, width: 390, height: 192))
                }
                return
            }
            let blend = FestivalMapLayout.blendHeight
            context.saveGState(); context.clip(to: CGRect(x: 0, y: height - blend, width: 390, height: blend))
            context.setBlendMode(.destinationIn)
            // Keep buildings opaque except for a narrow, irregular join instead of
            // ghosting the whole street through a broad transparent band.
            let width = 390, rows = Int(blend)
            var pixels = [UInt8](repeating: 0, count: width * rows * 4)
            for row in 0..<rows {
                for column in 0..<width {
                    let alpha = UInt8((FestivalMapLayout.sceneryBlend(fromBottom: blend - CGFloat(row) - 0.5, x: CGFloat(column) + 0.5) * 255).rounded())
                    let offset = (row * width + column) * 4
                    pixels[offset] = alpha; pixels[offset + 1] = alpha; pixels[offset + 2] = alpha; pixels[offset + 3] = alpha
                }
            }
            if let provider = CGDataProvider(data: Data(pixels) as CFData),
               let mask = CGImage(width: width, height: rows, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4,
                                  space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                                  provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent) {
                UIImage(cgImage: mask).draw(in: CGRect(x: 0, y: height - blend, width: 390, height: blend), blendMode: .destinationIn, alpha: 1)
            }
            context.restoreGState()
        }
        journeyImages[segment] = image
        let texture = SKTexture(image: image); journeyTextures[segment] = texture; return texture
    }

    private func addJourneySideQuests(to overlay: SKNode) {
        overlay.childNode(withName: "map-side-quests")?.removeFromParent()
        let dock = SKNode(); dock.name = "map-side-quests"; dock.zPosition = 9
        dock.userData = ["area": mapArea] as NSMutableDictionary; overlay.addChild(dock)
        let quests = FestivalQuest.all.filter { $0.area == mapArea && progress.adventure.available($0, unlockedLevel: progress.unlockedLevel) }
        for (index, quest) in quests.prefix(2).enumerated() {
            let bubble = SKShapeNode(circleOfRadius: 27); bubble.name = "quest-" + quest.id
            bubble.userData = ["glassRole": "secondary"] as NSMutableDictionary
            bubble.position = CGPoint(x: 45, y: 638 - CGFloat(index) * 92)
            bubble.fillColor = FestivalStyle.ink; bubble.strokeColor = .systemYellow; bubble.lineWidth = 2; dock.addChild(bubble)
            bubble.addChild(questIcon(quest.symbol, size: 25, color: .systemYellow))
            let caption = panel(width: 86, height: 26, point: CGPoint(x: 0, y: -42), parent: bubble)
            caption.name = "map-side-quest-caption"; caption.fillColor = FestivalStyle.ink
            label("Side quest", size: 14, point: CGPoint(x: 0, y: -47), parent: bubble)
            if progress.adventure.completed(quest) {
                let badge = questIcon("checkmark.circle.fill", size: 17, color: .systemGreen)
                badge.name = "quest-display-" + quest.id; badge.position = CGPoint(x: 20, y: 22); bubble.addChild(badge)
            }
        }
        if quests.isEmpty, mapArea <= progress.unlockedLevel / LevelCatalog.levelsPerArea {
            let bubble = SKShapeNode(circleOfRadius: 27); bubble.name = "courtyard-greeting"
            bubble.position = CGPoint(x: 45, y: 638); bubble.fillColor = FestivalStyle.ink; bubble.strokeColor = .white; dock.addChild(bubble)
            bubble.addChild(questIcon("bubble.left.fill", size: 25))
            let caption = panel(width: 86, height: 26, point: CGPoint(x: 0, y: -42), parent: bubble)
            caption.name = "map-side-quest-caption"; caption.fillColor = FestivalStyle.ink
            label("Say hello", size: 14, point: CGPoint(x: 0, y: -47), parent: bubble)
        }
    }

    private func showMapExtras() {
        menuKind = "map-extras"
        let overlay = makeMenu(background: LevelCatalog.areas[mapArea].background)
        panel(width: 342, height: 556, point: CGPoint(x: 195, y: 440), parent: overlay)
        label("Festival extras", size: 29, point: CGPoint(x: 195, y: 674), parent: overlay)
        var entries = [("Daily puzzle", "daily-open"), ("My festival garden", "garden-open"), ("Friends", "friends"), ("Album & keepsakes", "album-open"), ("Prizes", "open-wheel"), ("Side quests", "map-objective")]
        if progress.unlockedLevel >= Self.summerCourtyard * LevelCatalog.levelsPerArea {
            entries.insert(("Visit Summer Courtyard", "visit-summer-courtyard"), at: 0)
        }
        for (index, entry) in entries.enumerated() {
            menuButton(entry.0, name: entry.1, point: CGPoint(x: 195, y: 607 - CGFloat(index) * (entries.count == 7 ? 64 : 74)), parent: overlay, height: 48)
        }
        menuButton("Back to the map", name: "map-extras-close", point: CGPoint(x: 195, y: 94), parent: overlay, height: 48)
    }

    private func addCourtyardResident(to overlay: SKNode) {
        let card = panel(width: 358, height: 112, point: CGPoint(x: 195, y: 268), parent: overlay)
        card.name = "courtyard-resident"
        let name: String
        let portrait: SKTexture
        if let host = FestivalHost.all.first(where: { $0.area == mapArea }) {
            name = host.name; portrait = atlasTexture("festival-hosts", index: host.portraitIndex)
        } else if let neighbor = FestivalNeighbor.all.first(where: { $0.area == mapArea }) {
            name = neighbor.name; portrait = neighborTexture(neighbor)
        } else { return }
        let avatar = SKSpriteNode(texture: portrait, size: CGSize(width: 84, height: 84))
        avatar.name = "courtyard-greeting"; avatar.position = CGPoint(x: -125, y: 12); card.addChild(avatar)
        label(name, size: 14, point: CGPoint(x: -125, y: -48), parent: card)
        let quests = FestivalQuest.all.filter { $0.area == mapArea && progress.adventure.available($0, unlockedLevel: progress.unlockedLevel) }
        let introduction = progress.adventure.takeMapIntroduction(unlockedLevel: progress.unlockedLevel, area: mapArea)
        if quests.isEmpty {
            label(mapArea == 0 && progress.unlockedLevel < 3 ? "Side quests after level 3" : "Your courtyard neighbor", size: 13, point: CGPoint(x: 44, y: 16), parent: card)
            menuButton("Say hello", name: "courtyard-greeting", point: CGPoint(x: 44, y: -17), parent: card, width: 206, height: 44)
        }
        for (index, quest) in quests.prefix(2).enumerated() {
            let button = panel(width: 214, height: 44, point: CGPoint(x: 49, y: 25 - CGFloat(index) * 50), parent: card)
            button.name = "quest-" + quest.id
            if introduction?.id == quest.id { button.strokeColor = .systemYellow; button.lineWidth = 3 }
            let complete = progress.adventure.completed(quest)
            label(quest.title, size: 13, point: CGPoint(x: complete ? 10 : 0, y: 3), parent: button)
            if let title = button.children.last as? SKLabelNode {
                title.name = "map-quest-title"; fitLabel(title, width: complete ? 170 : 194)
            }
            label(complete ? "Complete • view reward" : progress.adventure.accepted(quest) ? "Side quest • \(progress.adventure.count(quest))/\(quest.steps.count)" : "Optional side quest", size: 10, point: CGPoint(x: 0, y: -14), parent: button)
            if progress.adventure.completed(quest) {
                let reward = questIcon(quest.symbol, size: 16, color: [.systemPink, .systemYellow, .systemTeal][progress.adventure.style(quest)])
                reward.name = "quest-display-" + quest.id; reward.position = CGPoint(x: -94, y: 3); button.addChild(reward)
            }
        }
    }

    private func addMapDiscoveries(to overlay: SKNode) {
        let chime = SKShapeNode(circleOfRadius: 25)
        chime.fillColor = .clear; chime.strokeColor = .clear
        chime.name = "map-chime"; chime.position = CGPoint(x: 360, y: 665)
        chime.addChild(questIcon("bell.fill", size: 23, color: .systemYellow))
        overlay.addChild(chime)
        let buddy = SKSpriteNode(texture: companionTexture(progress.selected(.animal), frame: 0), size: CGSize(width: 48, height: 48))
        buddy.name = "map-buddy-hello"; buddy.position = CGPoint(x: 340, y: 240)
        overlay.addChild(buddy)
        // A familiar unlocked neighbor occasionally visits; no timer or reward to chase.
        if progress.completedCount >= 10 && (progress.completedCount + mapArea) % 7 == 0,
           let visitor = FestivalNeighbor.all.first(where: { progress.neighborIsAvailable($0) }) {
            let portrait = SKSpriteNode(texture: neighborTexture(visitor), size: CGSize(width: 52, height: 52))
            portrait.name = "map-visitor"; portrait.position = CGPoint(x: 340, y: 310)
            overlay.addChild(portrait)
        }
    }

    private func handleMapDiscovery(names: [String], location: CGPoint) -> Bool {
        let target = names.first { ["map-chime", "map-buddy-hello", "map-visitor"].contains($0) }
        // Only empty scenery responds to water taps, leaving every map control first priority.
        let water = target == nil && names.isEmpty && location.x > 305 && location.y > 350 && location.y < 550 && (SummerScenery.forArea(mapArea).map { [SummerScenery.river, .beach, .lake].contains($0) } ?? false)
        guard target != nil || water else { return false }
        let now = ProcessInfo.processInfo.systemUptime
        guard now - lastMapInteraction > 1.1, let overlay = levelMenu else { return true }
        lastMapInteraction = now
        overlay.childNode(withName: "map-discovery-feedback")?.removeFromParent()
        let feedback = SKNode(); feedback.name = "map-discovery-feedback"; overlay.addChild(feedback)
        let quiet = UIAccessibility.isReduceMotionEnabled || ProcessInfo.processInfo.isLowPowerModeEnabled
        let cue = water ? "map-water" : target == "map-chime" ? "map-chime" : "buddy-hello"
        audio.effect(cue, enabled: progress.enabled(.effects), volume: progress.effectsVolume)
        if water {
            for index in 0..<3 {
                let ring = SKShapeNode(ellipseOf: CGSize(width: CGFloat(15 + index * 12), height: CGFloat(6 + index * 5)))
                ring.position = location; ring.strokeColor = .white.withAlphaComponent(0.75); ring.lineWidth = 1.5
                feedback.addChild(ring)
                if !quiet { ring.run(.scale(to: 1.5, duration: 0.7)) }
            }
        } else {
            let text = target == "map-visitor" ? "Lovely to see you here!" : target == "map-chime" ? "A little summer breeze" : "Happy to be here!"
            label(text, size: 14, point: CGPoint(x: 260, y: target == "map-chime" ? 635 : 337), parent: feedback)
            if let node = overlay.childNode(withName: target ?? ""), !quiet {
                node.run(.sequence([.rotate(toAngle: -0.08, duration: 0.1), .rotate(toAngle: 0.08, duration: 0.16), .rotate(toAngle: 0, duration: 0.1)]))
            }
        }
        feedback.run(.sequence([.wait(forDuration: 1.0), .fadeOut(withDuration: 0.3), .removeFromParent()]))
        return true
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
        let quiet = UIAccessibility.isReduceMotionEnabled || ProcessInfo.processInfo.isLowPowerModeEnabled
        node.position = animateLoading && !quiet ? CGPoint(x: 113, y: 151) : origin
        node.zPosition = animateLoading && !quiet ? 5 : 1
        gameRoot.addChild(node)
        loaded = node
        if animateLoading {
            loadingBubble = true
            audio.effect("load", enabled: progress.enabled(.effects), volume: progress.effectsVolume)
            animateCompanion(.animal, frames: BuddyPersonality.loadingFrames(id: progress.selected(.animal).id))
            let toss = CGMutablePath()
            toss.move(to: CGPoint(x: 113, y: 151))
            toss.addQuadCurve(to: origin, control: CGPoint(x: 152, y: 244))
            let transfer: SKAction = quiet ? .wait(forDuration: 0.08) : .sequence([
                .wait(forDuration: 0.16), .follow(toss, asOffset: false, orientToPath: false, duration: 0.4)
            ])
            node.run(.sequence([transfer, .run { [weak self, weak node] in
                node?.zPosition = 1
                self?.nextNode?.isHidden = false
                self?.loadingBubble = false
            }]), withKey: "buddy-toss")
        }
        let next = bubble(nextColor)
        next.name = "swap-bubble"
        next.setScale(0.85)
        let queueRing = SKShapeNode(circleOfRadius: 25)
        queueRing.fillColor = UIColor.white.withAlphaComponent(0.85); queueRing.strokeColor = .systemYellow
        queueRing.lineWidth = 2; queueRing.zPosition = -1; next.addChild(queueRing)
        next.position = CGPoint(x: 113, y: 151)
        next.isHidden = animateLoading && !quiet
        gameRoot.addChild(next)
        nextNode = next
    }

    private func refreshHUD() {
        shotsLabel.text = "\(shots)"
        refreshQuestBadge()
        for (name, count) in [("rainbow", rainbowLeft), ("bomb", bombLeft)] {
            let box = gameRoot.childNode(withName: name) as? SKShapeNode
            (box?.childNode(withName: "count") as? SKLabelNode)?.text = "\(count)"
            box?.alpha = count > 0 ? 1 : 0.35
            let selected = (name == "rainbow" && armed == .rainbow) || (name == "bomb" && armed == .bomb)
            box?.strokeColor = selected ? .systemYellow : .clear
            box?.lineWidth = selected ? 4 : 1.5
        }
    }

    private func updateAim(_ target: CGPoint) {
        let location = BubblePoint(x: Double(target.x), y: Double(target.y))
        if aimGesture.isActive { aimGesture.update(at: location) }
        else { aimGesture.begin(at: location) }
        guide.removeAllChildren()
        gameRoot.childNode(withName: "cancel-cue")?.isHidden = !aimGesture.shouldCancel
        if aimGesture.shouldCancel { return }
        let angle = aimGesture.angle
        aim = CGVector(dx: sin(angle), dy: cos(angle))
        gameRoot.childNode(withName: "cannon")?.zRotation = -CGFloat(angle)
        gameRoot.childNode(withName: "handwheel")?.zRotation = -CGFloat(angle) * 2.5
        animateCompanion(.human, frames: [1, 2])
        guide.removeAllChildren()
        clearShotFeedback()
        guard progress.enabled(.guide) else { return }
        let flight = BubbleGeometry.flight(angle: angle, board: board, ceilingOffset: ceilingOffset)
        for point in BubbleGeometry.bouncePoints(flight) {
            let bounce = SKShapeNode(circleOfRadius: 7)
            bounce.position = CGPoint(x: point.x, y: point.y)
            bounce.fillColor = .systemYellow; bounce.strokeColor = .white; bounce.lineWidth = 2
            guide.addChild(bounce)
        }
        if let landing = flight.landing {
            var preview = board
            let result = preview.place(armed ?? .color(currentColor), at: landing)
            let removed = result.matched.union(result.dropped)
            let rescuedCount = puzzleGoal.remaining.intersection(removed).count
            let noun = currentFestivalEvent?.targetNoun(count: rescuedCount) ?? puzzleGoal.kind.targetNoun(count: rescuedCount)
            let text = rescuedCount > 0 ? "Free \(rescuedCount) \(noun)" : removed.isEmpty ? "Attach here" : "Clear \(removed.count) bubbles"
            let outcome = SKShapeNode(rectOf: CGSize(width: 190, height: 27), cornerRadius: 13)
            outcome.name = "aim-outcome"; outcome.position = GameplayHUDLayout.feedbackCenter
            outcome.fillColor = UIColor(white: 0.12, alpha: 0.82); outcome.strokeColor = .white
            let words = feedbackText(text, size: 12, at: .zero, parent: outcome, color: .white)
            words.numberOfLines = 1; fitLabel(words, width: 170)
            guide.addChild(outcome)
            for cell in result.matched.union(result.dropped) where board.bubbles[cell] != nil {
                let highlight = SKShapeNode(circleOfRadius: 19)
                highlight.position = point(cell); highlight.fillColor = .clear
                highlight.strokeColor = result.matched.contains(cell) ? .systemYellow : .systemTeal
                highlight.lineWidth = 3; guide.addChild(highlight)
            }
        }
        for (index, point) in flight.points.enumerated() where index % 7 == 0 {
            let dot = SKShapeNode(circleOfRadius: 2.5)
            dot.fillColor = .white
            dot.strokeColor = activeLevel.hasCalmGameplayArtwork ? FestivalStyle.ink.withAlphaComponent(0.7) : .clear
            dot.lineWidth = 1
            dot.alpha = progress.enabled(.contrast) || activeLevel.hasCalmGameplayArtwork ? 1 : 0.82
            dot.position = CGPoint(x: point.x, y: point.y)
            guide.addChild(dot)
        }
        if let landing = flight.landing {
            let hint = SKShapeNode(circleOfRadius: radius)
            hint.strokeColor = .systemYellow
            hint.fillColor = palette[currentColor].withAlphaComponent(0.24)
            hint.lineWidth = 3
            hint.position = point(landing)
            hint.alpha = 0.9
            guide.addChild(hint)
        }
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        gameRoot.removeAction(forKey: "control-help")
        guard !suspended, !aiming, let touch = touches.first else { return }
        let location = touch.location(in: self)
        let names = interactionNames(at: location)
        if levelMenu != nil {
            let wasMoving = menuKind == "map" && mapMomentum.isMoving
            if menuKind == "map" { mapMomentum.stop() }
            if menuKind == "map", !names.contains("map-current-level"), !names.contains("courtyard-greeting"), !names.contains(where: { $0.hasPrefix("quest-") }), FestivalMapLayout.viewport.contains(location),
               let route = levelMenu?.childNode(withName: "//map-route") {
                mapTouch = touch; mapTouchStart = location; mapTouchOffset = route.position.y; mapDragged = false
                mapStoppedByTouch = wasMoving
                mapMomentum.begin(at: location.y, time: touch.timestamp)
                return
            }
            if menuKind == "map", handleMapDiscovery(names: names, location: location) { return }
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
        if names.contains("game-menu") { showGameMenu(); return }
        if names.contains("quest-objective") { showObjectives(); return }

        if let control = names.first(where: { ["rainbow", "bomb"].contains($0) }) {
            gameRoot.run(.sequence([.wait(forDuration: 0.55), .run { [weak self] in self?.showControlHelp(control) }]), withKey: "control-help")
        }

        guard projectile == nil, !loadingBubble, !ceilingMoving else { return }
        if names.contains("rainbow") && rainbowLeft > 0 { armed = armed == .rainbow ? nil : .rainbow; reload(); refreshHUD(); return }
        if names.contains("bomb") && bombLeft > 0 { armed = armed == .bomb ? nil : .bomb; reload(); refreshHUD(); return }
        if names.contains("swap-bubble") { armed = nil; swap(&currentColor, &nextColor); reload(); refreshHUD(); return }
        guard location.y > 350 && location.y < 710 else { return }
        aiming = true
        gameRoot.childNode(withName: "control-tip")?.removeFromParent()
        aimTouch = touch
        aimGesture.begin(at: BubblePoint(x: Double(location.x), y: Double(location.y)))
        updateAim(location)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        if let touch = mapTouch, touches.contains(touch), menuKind == "map" {
            let point = touch.location(in: self)
            if hypot(point.x - mapTouchStart.x, point.y - mapTouchStart.y) > 10 { mapDragged = true }
            mapMomentum.drag(to: point.y, time: touch.timestamp)
            if mapDragged { scrollMap(to: mapTouchOffset + point.y - mapTouchStart.y, preservingMomentum: true) }
            return
        }
        guard aiming, let touch = aimTouch, touches.contains(touch) else { return }
        updateAim(touch.location(in: self))
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        mapTouch = nil
        mapMomentum.stop()
        gameRoot.removeAction(forKey: "control-help")
        guard let touch = aimTouch, touches.contains(touch) else { return }
        aiming = false
        aimGesture.cancel()
        aimTouch = nil
        gameRoot.childNode(withName: "cancel-cue")?.isHidden = true
        guide.removeAllChildren()
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        gameRoot.removeAction(forKey: "control-help")
        if let touch = mapTouch, touches.contains(touch) {
            mapTouch = nil
            let location = touch.location(in: self)
            if mapDragged && !UIAccessibility.isReduceMotionEnabled { mapMomentum.end(time: touch.timestamp) }
            else { mapMomentum.stop() }
            if !mapDragged, !mapStoppedByTouch, menuKind == "map", FestivalMapLayout.viewport.contains(location) {
                let names = interactionNames(at: location)
                menuControlFeedback(names); handleMenu(names)
            }
            return
        }
        guard aiming, let touch = aimTouch, touches.contains(touch), !finished, projectile == nil, !loadingBubble, levelMenu == nil else { return }
        aimTouch = nil
        aiming = false
        guide.removeAllChildren()
        gameRoot.childNode(withName: "cancel-cue")?.isHidden = true
        let lift = touch.location(in: self)
        guard let angle = aimGesture.end(at: BubblePoint(x: Double(lift.x), y: Double(lift.y))) else { return }
        launchShot(angle: angle)
    }

    internal func continueAfterResult(showBuddy: Bool = true) {
        guard finished else { return }
        dismissCelebrationEffects()
        if dailyPuzzle != nil {
            if won { showDailyPuzzle() } else { beginSelectedLevel() }
            return
        }
        if !won && progress.lives(for: level, challenge: challengeMode).available == 0 {
            showLives()
            return
        }
        if won && hostStageAdvanced {
            hostStageAdvanced = false
            showCourtyardHome(area: level / LevelCatalog.levelsPerArea, revealStage: true, marketHome: homeArea == 0); return
        }
        if let completedQuest { showQuest(completedQuest); return }
        if let area = newlyCompletedProjectArea {
            newlyCompletedProjectArea = nil
            showFestivalProject(area: area, celebrating: true)
            return
        }
        if won && showBuddy, let buddy = progress.pendingBuddy { showBuddyWelcome(buddy); return }
        if challengeMode && won { challengeMode = false; mapArea = level / LevelCatalog.levelsPerArea; showLevels(); return }
        if won && level == LevelCatalog.levelCount - 1 { showEnding(); return }
        if won { advanceCampaignPuzzle(); return }
        beginSelectedLevel()
    }

    // Consume the result before changing levels or profiles. Persistent rewards live in progress.
    private func clearFinishedAttempt() {
        gameRoot.childNode(withName: "result")?.removeFromParent()
        finished = false; won = false; hasStartedPuzzle = false
        hostStageAdvanced = false; newlyCompletedProjectArea = nil
        completedQuest = nil; residentMilestone = nil
    }

    private func advanceCampaignPuzzle() {
        guard finished, won, dailyPuzzle == nil, !challengeMode,
              level + 1 < LevelCatalog.levelCount else { return }
        dismissCelebrationEffects()
        clearFinishedAttempt()
        level += 1
        mapArea = level / LevelCatalog.levelsPerArea
        homeArea = mapArea < 2 ? mapArea : nil
        showLevelBriefing(restoring: false, useLevelScenery: true)
    }

    internal func launchShot(angle: Double) {
        guard hasStartedPuzzle, !suspended, angle.isFinite, abs(angle) <= BubbleGeometry.maxAngle, !finished, projectile == nil, !loadingBubble, !ceilingMoving, levelMenu == nil, let shot = loaded else { return }
        if !attemptCounted && !ProcessInfo.processInfo.arguments.contains(where: { $0.hasSuffix("-preview") }) {
            if dailyPuzzle == nil {
                guard progress.takeTry(for: level, challenge: challengeMode) else { showLives(); return }
            }
            if !challengeMode { progress.recordAttempt(level) }
            attemptCounted = true
            profiles.persistActive()
        }
        for name in ["level-arrival", "target-feedback", "character-reaction", "drop-feedback"] {
            gameRoot.childNode(withName: name)?.removeFromParent()
        }
        let kind = armed ?? .color(currentColor)
        let flight = BubbleGeometry.flight(angle: angle, board: board, ceilingOffset: ceilingOffset)
        shotsFired += 1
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
        let oldColors = board.bubbles
        let oldSpecials = board.specials
        let oldArmor = board.armor
        let result = board.place(kind, at: cell)
        let rescued = puzzleGoal.remaining.intersection(result.matched.union(result.dropped))
        let completingObjective = !puzzleGoal.remaining.isEmpty && rescued == puzzleGoal.remaining
        for (index, target) in rescued.sorted(by: { $0.row == $1.row ? $0.column < $1.column : $0.row < $1.row }).prefix(8).enumerated() {
            rescueEffect(at: point(target), order: index, completing: completingObjective)
        }
        puzzleGoal.collect(result.matched.union(result.dropped))
        if !rescued.isEmpty && !puzzleGoal.completed(on: board) { showTargetFeedback() }
        for cracked in oldArmor.subtracting(board.armor) where board.bubbles[cracked] != nil {
            nodes[cracked]?.childNode(withName: "puzzle-armor")?.removeFromParent()
            armorCrackEffect(at: point(cracked))
        }
        let bankBonus = PuzzleRewards.bankBonus(bounces: shotBankCount, removed: result.matched.count + result.dropped.count)
        if bankBonus > 0 { bankMatches += 1; score += bankBonus }
        questPlay.collected.formUnion(result.matched.union(result.dropped).compactMap { questMarkers[$0] })
        if level == 0 && !result.matched.isEmpty {
            progress.practiceDone = true; gameRoot.childNode(withName: "practice-caption")?.removeFromParent()
        }
        questPlay.dropped += result.dropped.count
        questPlay.colors.formUnion(result.matched.union(result.dropped).compactMap { oldColors[$0] })
        let refunds = result.matched.filter { oldSpecials[$0] == .riverPearl }.count
        shots = min(attemptShotBudget, shots + refunds)
        let quiet = UIAccessibility.isReduceMotionEnabled || ProcessInfo.processInfo.isLowPowerModeEnabled
        for (index, match) in result.matched.sorted(by: { $0.row == $1.row ? $0.column < $1.column : $0.row < $1.row }).enumerated() {
            if index < (quiet ? 8 : 12) { popEffect(at: point(match), color: palette[oldColors[match] ?? currentColor], special: oldSpecials[match], quiet: quiet) }
            nodes.removeValue(forKey: match)?.run(.sequence([.group([.scale(to: quiet ? 1 : 1.18, duration: 0.12), .fadeOut(withDuration: 0.16)]), .removeFromParent()]))
        }
        for (index, dropped) in result.dropped.enumerated() {
            if !quiet && index < 6 { dropTrail(at: point(dropped), color: palette[oldColors[dropped] ?? currentColor]) }
            nodes.removeValue(forKey: dropped)?.run(.sequence([.group([.moveBy(x: 0, y: quiet ? -24 : -650, duration: quiet ? 0.18 : 0.55), .rotate(byAngle: quiet ? 0 : 1.2, duration: 0.55), .fadeOut(withDuration: quiet ? 0.18 : 0.55)]), .removeFromParent()]))
        }
        score += result.matched.count * 10 + result.dropped.count * 20
        if !result.dropped.isEmpty && rescued.isEmpty {
            let cheers = panel(width: 240, height: 30, point: GameplayHUDLayout.feedbackCenter, parent: gameRoot)
            cheers.name = "drop-feedback"
            cheers.zPosition = 12
            let words = feedbackText("Nice drop! +\(result.dropped.count * 20)", size: 16, at: .zero, parent: cheers, color: .systemYellow)
            words.numberOfLines = 1; fitLabel(words, width: 216)
            cheers.run(.sequence([.wait(forDuration: 0.55), .fadeOut(withDuration: 0.35), .removeFromParent()]))
        }
        // One short message per shot keeps rescues, drops and buddy reactions legible.
        if result.dropped.isEmpty && rescued.isEmpty {
            if bankBonus > 0 { characterReaction(BuddyPersonality.cheer(id: progress.selected(.animal).id, event: .bank), quiet: quiet) }
            else if !warnedLowBoard && (shots <= 5 || board.bubbles.keys.contains(where: { point($0).y < 425 })) {
                warnedLowBoard = true
                characterReaction(BuddyPersonality.cheer(id: progress.selected(.animal).id, event: .low), quiet: quiet)
            }
        }
        if !result.matched.isEmpty {
            for index in 0..<(quiet ? 0 : 1) {
                gameRoot.childNode(withName: "companion-\(index)")?.run(.sequence([.moveBy(x: 0, y: 7, duration: 0.12), .moveBy(x: 0, y: -7, duration: 0.12)]))
            }
            if progress.enabled(.vibration) { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
        }
        let cracked = !oldArmor.subtracting(board.armor).isEmpty
        let cue = !rescued.isEmpty ? "rescue" : result.dropped.count >= 5 ? "big-drop" : cracked ? "armor-crack" : kind == .bomb ? "bomb" : !result.matched.isEmpty ? "pop" : "stick"
        audio.effect(cue, enabled: progress.enabled(.effects), volume: progress.effectsVolume)
        if result.matched.isEmpty && result.dropped.isEmpty && !cracked {
            stickFeedback(on: shot, quiet: quiet)
        }
        if puzzleGoal.completed(on: board) { finish(success: true); return }
        let newOffset = min(240, activeLevel.ceilingOffset(after: shotsFired, seed: pressureSeed, balanceVersion: pressureBalanceVersion) + Double(timedPressure.drops) * activeLevel.timedCeilingStep)
        if newOffset > ceilingOffset {
            ceilingOffset = newOffset
            positionCeiling(animated: true)
        }
        if shots <= 0 || board.bubbles.keys.contains(where: { point($0).y < CGFloat(BubbleGeometry.lossLine) }) { finish(success: false); return }
        currentColor = board.playableColors.contains(nextColor) ? nextColor : availableColor()
        nextColor = availableColor()
        reload(animateLoading: true)
        refreshHUD()
        saveCheckpoint()
    }

    private func finish(success: Bool) {
        guard !finished else { return }
        let previousBest = progress.bestScore(level)
        var newChallengeRibbon = false
        residentMilestone = nil
        hostStageAdvanced = false
        newlyCompletedProjectArea = nil
        if success && !challengeMode && progress.stars(level) == 0, let stop = activeLevel.residentMilestone {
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
        aimGesture.cancel()
        for name in ["rainbow", "bomb"] { gameRoot.childNode(withName: name)?.isHidden = true }
        aiming = false
        guide.removeAllChildren()
        loaded?.removeFromParent()
        nextNode?.removeFromParent()
        animateCompanion(.animal, frames: success ? [3, 0, 3, 0] : [0])
        animateCompanion(.human, frames: success ? [3, 0, 3, 0] : [0])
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
                hostStageAdvanced = (0...2).contains(project.project.area) && !project.complete
                let name = FestivalHost.all.first { $0.area == project.project.area }?.name ?? FestivalNeighbor.all.first { $0.area == project.project.area }?.name ?? "Your neighbor"
                residentMilestone = "\(name): \(project.cleared) levels cleared! " + project.project.story(stage: project.stage)
            }
            if !challengeMode, progress.claimProjectReward(area: level / LevelCatalog.levelsPerArea) {
                newlyCompletedProjectArea = level / LevelCatalog.levelsPerArea
            }
            earnedCourtyardSouvenir = !challengeMode && !hadSouvenir && progress.hasSouvenir(area: level / LevelCatalog.levelsPerArea)
            let newQuests = challengeMode ? [] : progress.adventure.recordWin(level: level, play: questPlay, completedLevels: progress.completedCount)
            completedQuest = newQuests.first
            if let completedQuest { status.text = "Side quest complete: \(completedQuest.title)" }
            else if !challengeMode, let quest = FestivalQuest.all.first(where: {
                $0.area == level / LevelCatalog.levelsPerArea && progress.adventure.accepted($0) && !progress.adventure.completed($0)
            }) {
                status.text = "\(quest.title): \(progress.adventure.count(quest))/\(quest.steps.count)"
            }
            if !unlocked.isEmpty && completedQuest == nil { status.text = "New team member: \(unlocked.map { $0.name }.joined(separator: ", "))" }
            if progress.enabled(.vibration) { UINotificationFeedbackGenerator().notificationOccurred(.success) }
            audio.effect(activeLevel.number.isMultiple(of: 10) ? "milestone" : "victory", enabled: progress.enabled(.effects), volume: progress.effectsVolume)
            if activeLevel.number.isMultiple(of: 10) { celebrateArea() }
            for index in 0..<(UIAccessibility.isReduceMotionEnabled || ProcessInfo.processInfo.isLowPowerModeEnabled ? 0 : 1) {
                gameRoot.childNode(withName: "companion-\(index)")?.run(.repeat(.sequence([.moveBy(x: 0, y: 10, duration: 0.15), .moveBy(x: 0, y: -10, duration: 0.15)]), count: 3))
            }
        } else {
            for index in 0..<(UIAccessibility.isReduceMotionEnabled || ProcessInfo.processInfo.isLowPowerModeEnabled ? 0 : 1) {
                gameRoot.childNode(withName: "companion-\(index)")?.run(.sequence([.rotate(byAngle: 0.08, duration: 0.15), .rotate(byAngle: -0.08, duration: 0.15)]))
            }
        }
        showPuzzleResult(success: success, newBest: success && !challengeMode && score > previousBest, newChallengeRibbon: newChallengeRibbon)
        shotsLabel.text = "\(shots)"
        refreshQuestBadge()
        profiles.persistActive()
    }
}

private extension FestivalScene {
    internal func interactionNames(at location: CGPoint) -> [String] {
        let parent = levelMenu ?? gameRoot
        let point = convert(location, to: parent)
        let hits = parent.nodes(at: point)
        let names = hits.flatMap { node -> [String] in
            if menuKind == "map", !FestivalMapLayout.viewport.contains(point) {
                var ancestor: SKNode? = node
                while let value = ancestor {
                    if value.name == "map-route" { return [] }
                    ancestor = value.parent
                }
            }
            var result: [String] = []; var current: SKNode? = node
            while let value = current { if let name = value.name { result.append(name) }; current = value.parent }
            return result
        }
        // Keep controls at least 44 physical points tall on compact iPhones.
        let scale = min((view?.bounds.width ?? size.width) / size.width, (view?.bounds.height ?? size.height) / size.height)
        let minimum = 44 / max(0.1, scale)
        // The goal bar is decorative behind the gear's padded touch target.
        // Give that target priority on compact phones instead of opening goal help.
        if levelMenu == nil, let gear = gameRoot.childNode(withName: "game-menu"), !gear.isHidden,
           CGRect(x: gear.position.x - max(48, minimum) / 2, y: gear.position.y - max(44, minimum) / 2,
                  width: max(48, minimum), height: max(44, minimum)).contains(point) {
            return ["game-menu"] + names.filter { $0 != "quest-objective" }
        }
        if levelMenu == nil, !finished, let next = nextNode,
           CGRect(x: next.position.x - minimum / 2, y: next.position.y - minimum / 2,
                  width: minimum, height: minimum).contains(point) {
            return names + ["swap-bubble"]
        }
        let decorationNames: Set<String> = ["result", "control-tip", "courtyard-resident",
                                            "map-area-header", "map-activities", "map-journey-header", "courtyard-welcome-introduction",
                                            "courtyard-portrait-frame", "courtyard-reward-preview", "companion-preview-card", "reward-medallion",
                                            "wheel-information", "map-reward-caption", "quest-information", "quest-heading"]
        var targets: [SKNode] = []
        func collectTargets(_ container: SKNode) {
            for node in container.children where !node.isHidden && node.alpha > 0 && node.zPosition >= 0 {
                if node.name?.hasPrefix("journey-") == true { continue }
                if node.name == "map-route" && !FestivalMapLayout.viewport.contains(point) { continue }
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

    func questIcon(_ name: String, size: CGFloat, color: UIColor = .white) -> SKSpriteNode {
        let resolvedColor = color.resolvedColor(with: view?.traitCollection ?? UITraitCollection.current)
        let key = "\(name)|\(size)|\(resolvedColor.cgColor)"
        let canvas = CGSize(width: size, height: size)
        if let texture = symbolTextures[key] { return SKSpriteNode(texture: texture, size: canvas) }
        let image = (UIImage(systemName: name) ?? UIImage(systemName: "star.fill")!)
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
        panel(width: 342, height: 150, point: CGPoint(x: 195, y: 702), parent: overlay)
        label("Side quests", size: 30, point: CGPoint(x: 195, y: 744), parent: overlay)
        paragraph("Optional: play regular levels to help neighbors and earn extra rewards.", y: 675, parent: overlay)
        let quests = FestivalQuest.all.filter { $0.area == area && progress.adventure.available($0, unlockedLevel: progress.unlockedLevel) }
        if quests.isEmpty {
            let message = area == 0 && progress.unlockedLevel < 3 ? "Enjoy the first three levels. Your first side quest appears afterward." : "No side quests in this courtyard yet. Enjoy the puzzle path!"
            paragraph(message, y: 520, parent: overlay)
        }
        for (index, quest) in quests.enumerated() {
            let card = panel(width: 342, height: 112, point: CGPoint(x: 195, y: 555 - CGFloat(index) * 136), parent: overlay)
            card.name = "quest-\(quest.id)"
            label(quest.title, size: 20, point: CGPoint(x: 0, y: 25), parent: card)
            let count = progress.adventure.count(quest)
            let text = progress.adventure.completed(quest) ? "Story complete • Choose colors" : progress.adventure.accepted(quest) ? "\(count)/3 • \(quest.steps[count])" : "Tap to hear the story"
            let detail = SKLabelNode(fontNamed: "AvenirNext-Medium")
            detail.text = text; detail.fontSize = 15; detail.numberOfLines = 2
            detail.preferredMaxLayoutWidth = 290; detail.verticalAlignmentMode = .center
            detail.position = CGPoint(x: 0, y: -17); card.addChild(detail)
        }
        if (area * LevelCatalog.levelsPerArea..<area * LevelCatalog.levelsPerArea + LevelCatalog.levelsPerArea).allSatisfy({ progress.stars($0) > 0 }) {
            menuButton("Extra challenge", name: "open-challenge", point: CGPoint(x: 195, y: 272), parent: overlay)
        }
        menuButton(backToLevels, name: "quest-back", point: CGPoint(x: 195, y: 130), parent: overlay)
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
        for (index, neighbor) in FestivalNeighbor.all.filter({ $0.area == questArea }).enumerated() {
            let tile = panel(width: 342, height: 145, point: CGPoint(x: 195, y: 592 - CGFloat(index) * 170), parent: overlay)
            tile.name = "neighbor-\(neighbor.id)"
            let portrait = SKSpriteNode(texture: neighborTexture(neighbor), size: CGSize(width: 128, height: 128))
            portrait.position.x = -96; tile.addChild(portrait)
            for (text, fontSize, y) in [(neighbor.name, CGFloat(23), CGFloat(29)), (neighbor.role, 12, 0), (progress.hasMet(neighbor) ? "Say hello again" : "Tap to meet", 14, -32)] {
                label(text, size: fontSize, point: CGPoint(x: -12, y: y), parent: tile)
                if let words = tile.children.last as? SKLabelNode { words.horizontalAlignmentMode = .left; fitLabel(words, width: 164) }
            }
        }
        if FestivalQuest.all.contains(where: { $0.area == questArea && progress.adventure.available($0, unlockedLevel: progress.unlockedLevel) }) {
            menuButton("Side quests", name: "quest-list", point: CGPoint(x: 195, y: 140), parent: overlay)
            menuButton("Back", name: "quest-back", point: CGPoint(x: 195, y: 70), parent: overlay, height: 44)
        } else {
            menuButton(backToLevels, name: "quest-back", point: CGPoint(x: 195, y: 140), parent: overlay)
        }
    }

    internal func showNeighbor(_ neighbor: FestivalNeighbor) {
        guard progress.neighborIsAvailable(neighbor), let project = progress.festivalProject(area: neighbor.area) else { return }
        questArea = neighbor.area
        if menuKind != "neighbor-detail" { neighborFromMap = menuKind == "map" }
        let met = progress.hasMet(neighbor)
        progress.markMet(neighbor)
        menuKind = "neighbor-detail"
        let overlay = makeMenu(background: LevelCatalog.areas[neighbor.area].background)
        addVisitArt(status: project, portrait: neighborTexture(neighbor), id: neighbor.id, bottom: conversationBase, to: overlay)
        addSpeechBubble(name: neighbor.name, role: neighbor.role, words: met ? neighbor.greeting : neighbor.introduction,
                        below: conversationBase, to: overlay)
        if neighborFromMap {
            conversationButtons("Neighbors", action: "neighbors", back: "neighbor-back", on: overlay)
        } else {
            conversationButtons("Done", action: "neighbor-back", on: overlay)
        }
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
        if menuKind != "quest-detail" { questReturnMenu = menuKind }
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
        let details = panel(width: 342, height: completed ? 276 : 205, point: CGPoint(x: 195, y: completed ? 350 : 380), parent: overlay)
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
        paragraph(completed ? quest.thanks : progress.adventure.accepted(quest) ? quest.conversation(step: progress.adventure.count(quest)) : quest.objectiveSummary, y: 430, parent: overlay)
        if completed {
            if let friend = Companion.all.first(where: { $0.unlockQuest == quest.id }) {
                label(progress.unlocked(friend) ? "\(friend.name) has joined your team!" : "\(friend.name) joins after area \(friend.unlockAfter / LevelCatalog.levelsPerArea)", size: 15, point: CGPoint(x: 195, y: 378), parent: overlay)
            }
            let reward = SKShapeNode(rectOf: CGSize(width: 310, height: 48), cornerRadius: 16)
            reward.name = "quest-earned-reward"; reward.position = CGPoint(x: 195, y: 338)
            reward.fillColor = UIColor(red: 1, green: 0.88, blue: 0.46, alpha: 1)
            FestivalStyle.finish(reward, as: .reward); overlay.addChild(reward)
            let gift = questIcon(quest.rewardSymbol, size: 26, color: .systemOrange)
            gift.position.x = -128; reward.addChild(gift)
            feedbackText("Reward earned", size: 12, at: CGPoint(x: 12, y: 8), parent: reward)
            feedbackText(quest.rewardSummary, size: 13, at: CGPoint(x: 12, y: -10), parent: reward)
            label("Choose a display color", size: 16, point: CGPoint(x: 195, y: 282), parent: overlay)
            for (index, color) in [UIColor.systemPink, .systemYellow, .systemTeal].enumerated() {
                let option = SKShapeNode(circleOfRadius: 22)
                option.position = CGPoint(x: 125 + CGFloat(index) * 70, y: 242)
                option.name = "quest-style-\(index)"; option.fillColor = color
                option.strokeColor = .white; option.lineWidth = progress.adventure.style(quest) == index ? 5 : 1.5
                overlay.addChild(option)
            }
            menuButton("Decorate my garden", name: "quest-garden", point: CGPoint(x: 195, y: 172), parent: overlay, height: 44)
        } else {
            let step = progress.adventure.count(quest)
            label("\(step)/3 • \(quest.steps[step])", size: 15, point: CGPoint(x: 195, y: 343), parent: overlay)
            let buddy = Companion.all.first { $0.unlockQuest == quest.id }
            label(buddy.map { "\($0.name) after area \($0.unlockAfter / LevelCatalog.levelsPerArea) • decor + spin" } ?? "Reward: " + quest.rewardSummary, size: 14, point: CGPoint(x: 195, y: 302), parent: overlay)
            menuButton(progress.adventure.accepted(quest) ? "Play regular levels" : "Accept side quest", name: progress.adventure.accepted(quest) ? "quest-play" : "quest-accept", point: CGPoint(x: 195, y: 222), parent: overlay)
        }
        menuButton(celebrationAfterQuest ? "See the celebration" : progress.adventure.accepted(quest) ? "Back" : "Maybe later", name: "quest-dialogue-back", point: CGPoint(x: 195, y: 104), parent: overlay, width: celebrationAfterQuest ? 248 : 160, height: 44)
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

    func courtyardPinwheel(color: UIColor, unveiling: Bool = false) -> SKNode {
        let pinwheel = SKNode()
        let stem = SKShapeNode(rectOf: CGSize(width: 2, height: 66))
        stem.position.y = -34; stem.fillColor = .white; stem.strokeColor = .clear; pinwheel.addChild(stem)
        let head = SKNode(); pinwheel.addChild(head)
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

    func addQuestDecorations(to station: SKNode) {
        let quests = FestivalQuest.all.filter { $0.area == mapArea && progress.adventure.completed($0) }
        for (index, quest) in quests.enumerated() {
            let colors: [UIColor] = [.systemPink, .systemYellow, .systemTeal]
            let color = colors[progress.adventure.style(quest)]
            if quest.id == "parcels" {
                for x in [CGFloat(-42), -14, 14, 42] {
                    let flag = questIcon("flag.fill", size: 15, color: color)
                    flag.position = CGPoint(x: x, y: 66); station.addChild(flag)
                }
                continue
            }
            for x in [CGFloat(-49), 49] {
                let prop: SKNode
                if quest.id == "lanterns" {
                    let paper = SKShapeNode(ellipseOf: CGSize(width: 17, height: 23))
                    paper.fillColor = color; paper.strokeColor = .white
                    let cord = SKShapeNode(rectOf: CGSize(width: 1.5, height: 79))
                    cord.fillColor = .white; cord.strokeColor = .clear; cord.position.y = 50.5; paper.addChild(cord)
                    prop = paper
                } else if quest.id == "pinwheels" {
                    prop = courtyardPinwheel(color: color)
                } else { prop = questIcon(quest.symbol, size: 19, color: color) }
                prop.position = CGPoint(x: x, y: -10 + CGFloat(index) * 26)
                station.addChild(prop)
                if !UIAccessibility.isReduceMotionEnabled && quest.id != "pinwheels" {
                    prop.run(.repeatForever(.sequence([.fadeAlpha(to: 0.75, duration: 1.2), .fadeAlpha(to: 1, duration: 1.2)])))
                }
            }
        }
        if progress.adventure.hasBunting && !quests.contains(where: { $0.id == "parcels" }) {
            for x in [CGFloat(-30), 0, 30] {
                let flag = questIcon("flag.fill", size: 13, color: .systemTeal)
                flag.position = CGPoint(x: x, y: 66); station.addChild(flag)
            }
        }
        if progress.challengeWon(mapArea) {
            let ribbon = questIcon("rosette", size: 23, color: .systemYellow)
            ribbon.position = CGPoint(x: 52, y: -65); station.addChild(ribbon)
        }
    }

    func showWheel() {
        menuKind = "wheel"; wheelSpinning = false
        let overlay = makeMenu(background: LevelCatalog.areas[mapArea].background)
        panel(width: 342, height: 112, point: CGPoint(x: 195, y: 718), parent: overlay)
        label("Festival Prize Wheel", size: 26, point: CGPoint(x: 195, y: 742), parent: overlay)
        let credits = SKLabelNode(fontNamed: "AvenirNext-Bold")
        credits.name = "wheel-credits"; credits.fontSize = 20
        credits.text = "Free spins: \(progress.adventure.availableSpins)"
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
        let information = panel(width: 342, height: 116, point: CGPoint(x: 195, y: 248), parent: overlay)
        information.name = "wheel-information"; information.fillColor = FestivalStyle.ink
        let result = SKLabelNode(fontNamed: "AvenirNext-Bold")
        result.name = "wheel-result"; result.fontSize = 20
        result.text = progress.adventure.lastPrize.map { "Last gift: \($0.title)" } ?? "A little festival surprise"
        fitLabel(result, width: 310)
        result.position = CGPoint(x: 195, y: 278); overlay.addChild(result)
        label("Earn a spin every five new levels", size: 14, point: CGPoint(x: 195, y: 240), parent: overlay)
        label(progress.adventure.wheelPrizes.count == 2 ? "All keepsakes collected • booster prizes" : "Mostly boosters • keepsakes too", size: 13, point: CGPoint(x: 195, y: 260), parent: overlay)
        label("and for each completed side quest.", size: 14, point: CGPoint(x: 195, y: 219), parent: overlay)
        label("Saved boosters: \(progress.adventure.rainbowGifts) rainbow • \(progress.adventure.bombGifts) bomb", size: 13, point: CGPoint(x: 195, y: 196), parent: overlay)
        menuButton("Spin", name: "wheel-spin", point: CGPoint(x: 195, y: 158), parent: overlay, height: 44)
        overlay.childNode(withName: "wheel-spin")?.alpha = progress.adventure.availableSpins > 0 ? 1 : 0.4
        menuButton(backToLevels, name: "quest-back", point: CGPoint(x: 195, y: 92), parent: overlay, height: 44)
    }

    func spinWheel() {
        guard !wheelSpinning, let overlay = levelMenu, let wheel = overlay.childNode(withName: "prize-wheel") else { return }
        var random = SystemRandomNumberGenerator()
        // Capture sectors before draw changes ownership and therefore future odds.
        let sectors = Dictionary(uniqueKeysWithValues: FestivalPrize.allCases.map { ($0, progress.adventure.wheelSector(for: $0)) })
        guard let prize = progress.adventure.draw(using: &random), let sector = sectors[prize] else { return }
        wheelSpinning = true
        (overlay.childNode(withName: "wheel-credits") as? SKLabelNode)?.text = "Free spins: \(progress.adventure.availableSpins)"
        overlay.childNode(withName: "wheel-spin")?.alpha = 0.4
        var angle = CGFloat.pi / 2 - CGFloat((sector.lowerBound + sector.upperBound) / 2) - wheel.zRotation.truncatingRemainder(dividingBy: .pi * 2)
        while angle < 0 { angle += .pi * 2 }
        let quiet = UIAccessibility.isReduceMotionEnabled || ProcessInfo.processInfo.isLowPowerModeEnabled
        let spin = SKAction.rotate(byAngle: quiet ? angle : .pi * 8 + angle, duration: quiet ? 0.3 : 2.8); spin.timingMode = .easeOut
        wheel.run(.sequence([spin, .run { [weak self, weak overlay] in
            guard let self else { return }
            self.wheelSpinning = false
            (overlay?.childNode(withName: "wheel-result") as? SKLabelNode)?.text = "You won: \(prize.title)!"
            overlay?.childNode(withName: "wheel-spin")?.alpha = self.progress.adventure.availableSpins > 0 ? 1 : 0.4
            self.showWheelReward(prize)
            self.audio.effect("victory", enabled: self.progress.enabled(.effects), volume: self.progress.effectsVolume)
        }]))
    }

    func showCompanionPreview(_ companion: Companion) {
        menuKind = "companion-preview"
        let area = previewReturnMenu == "courtyard-welcome" ? courtyardWelcomeArea ?? mapArea : mapArea
        let overlay = makeMenu(background: LevelCatalog.areas[area].background)
        let card = panel(width: 344, height: 560, point: CGPoint(x: 195, y: 455), parent: overlay)
        card.name = "companion-preview-card"
        label(companion.name, size: 28, point: CGPoint(x: 195, y: 682), parent: overlay)
        label(companion.kind == .animal ? "Buddy • loads bubbles" : "Festival friend • aims the cannon", size: 15, point: CGPoint(x: 195, y: 648), parent: overlay)
        let portrait = SKSpriteNode(texture: companionTexture(companion, frame: 0), size: CGSize(width: 210, height: 210))
        portrait.name = "companion-preview-portrait"; portrait.position = CGPoint(x: 195, y: 513); overlay.addChild(portrait)
        label(progress.unlockLevelProgress(companion), size: 19, point: CGPoint(x: 195, y: 361), parent: overlay)
        if let requirement = progress.unlockQuestProgress(companion) {
            label(requirement, size: 15, point: CGPoint(x: 195, y: 328), parent: overlay)
            if let words = overlay.children.last as? SKLabelNode { fitLabel(words, width: 302) }
        }
        label(progress.unlocked(companion) ? "Choose from Friends in Extras" : companion.unlockDescription, size: 14, point: CGPoint(x: 195, y: 273), parent: overlay)
        if let words = overlay.children.last as? SKLabelNode { fitLabel(words, width: 302) }
        menuButton("Back", name: "preview-back", point: CGPoint(x: 195, y: 131), parent: overlay, height: 48)
    }

    internal func dismissCelebrationEffects() {
        for name in ["victory-confetti", "rescue-flight", "area-celebration", "reward-delivery"] { gameRoot.enumerateChildNodes(withName: "//" + name) { node, _ in node.removeFromParent() } }
        levelMenu?.enumerateChildNodes(withName: "//unlock-confetti") { node, _ in node.removeFromParent() }
        levelMenu?.enumerateChildNodes(withName: "//reward-delivery") { node, _ in node.removeFromParent() }
        gameRoot.enumerateChildNodes(withName: "//result-star-*") { node, _ in node.removeAllActions(); node.setScale(1) }
    }

    func showBuddyWelcome(_ buddy: Companion) {
        welcomedCompanion = buddy
        menuKind = "buddy-welcome"
        let overlay = makeMenu(background: LevelCatalog.areas[level / LevelCatalog.levelsPerArea].background)
        panel(width: 342, height: 74, point: CGPoint(x: 195, y: 729), parent: overlay)
        label(buddy.kind == .human ? "New friend unlocked!" : "New buddy unlocked!", size: 25, point: CGPoint(x: 195, y: 727), parent: overlay)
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
        paragraph(buddy.kind == .human ? "Your festival friend aims the cannon. Add \(buddy.name) to your team for the next puzzle!" : "Your buddy loads bubbles into the cannon. Add \(buddy.name) to your team for the next puzzle!", y: 341, parent: overlay)
        menuButton("Add to team", name: "buddy-choose", point: CGPoint(x: 195, y: 201), parent: overlay, height: 52)
        menuButton("Maybe later", name: "buddy-later", point: CGPoint(x: 195, y: 128), parent: overlay, height: 48)
    }

    internal func showWheelReward(_ prize: FestivalPrize) {
        menuKind = "wheel-reward"
        let overlay = makeMenu(background: LevelCatalog.areas[mapArea].background)
        panel(width: 342, height: 420, point: CGPoint(x: 195, y: 472), parent: overlay)
        label("Your festival gift", size: 28, point: CGPoint(x: 195, y: 640), parent: overlay)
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
        paragraph(prize == .rainbow || prize == .bomb ? "Saved to your booster supply. Use it from the bottom controls during a puzzle." : (prize == .lanternColors ? "Saved to your garden collection. Place it in My festival garden, under Extras." : "Saved to your collection. Choose pins in Extras, then Friends, then Pins."), y: 400, parent: overlay)
        label("\(progress.adventure.rainbowGifts) extra rainbow • \(progress.adventure.bombGifts) extra bomb", size: 15, point: CGPoint(x: 195, y: 299), parent: overlay)
        menuButton("Back to the wheel", name: "wheel-return", point: CGPoint(x: 195, y: 185), parent: overlay, height: 48)
        menuButton("Festival map", name: "quest-back", point: CGPoint(x: 195, y: 115), parent: overlay, height: 48)
    }

    internal func showGameMenu() {
        menuKind = "game-menu"; returnMenu = "game"
        let overlay = makeMenu(background: activeLevel.background)
        panel(width: 330, height: 470, point: CGPoint(x: 195, y: 440), parent: overlay)
        label("Game paused", size: 28, point: CGPoint(x: 195, y: 624), parent: overlay)
        let goalProgress = currentFestivalEvent?.progressText(goal: puzzleGoal, bubblesLeft: board.bubbles.count) ?? puzzleGoal.progressText
        let goalRow = SKShapeNode(rectOf: CGSize(width: 294, height: 28), cornerRadius: 4)
        goalRow.name = "pause-objective"; goalRow.position = CGPoint(x: 195, y: 601)
        goalRow.fillColor = .clear; goalRow.strokeColor = .clear; overlay.addChild(goalRow)
        label((dailyPuzzle == nil ? "Level \(level + 1)" : "Daily puzzle") + " • " + goalProgress, size: 12, point: CGPoint(x: -12, y: -4), parent: goalRow)
        if let goal = goalRow.children.last as? SKLabelNode {
            goal.name = "pause-objective-text"; fitLabel(goal, width: 244)
        }
        let info = questIcon("info.circle", size: 19, color: .white)
        info.position = CGPoint(x: 134, y: 0); goalRow.addChild(info)
        menuButton("Keep playing", name: "game-resume", point: CGPoint(x: 195, y: 560), parent: overlay, height: 50)
        let musicPlaying = progress.enabled(.music) && progress.musicVolume > 0
        menuButton(musicPlaying ? "Mute music" : "Turn music on", name: "game-music", point: CGPoint(x: 195, y: 498), parent: overlay, height: 44)
        decorateMenuIcon(musicPlaying ? "speaker.wave.2.fill" : "speaker.slash.fill", name: "game-music", parent: overlay, x: -108)
        menuButton(homeArea == nil ? "Explore Map" : "Visit " + homeName, name: "game-map", point: CGPoint(x: 195, y: 436), parent: overlay, height: 44)
        menuButton("Restart puzzle", name: "game-restart", point: CGPoint(x: 195, y: 374), parent: overlay, height: 44)
        menuButton("Settings", name: "settings", point: CGPoint(x: 195, y: 312), parent: overlay, height: 44)
        menuButton("Main menu", name: "home", point: CGPoint(x: 195, y: 250), parent: overlay, height: 44)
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
        let tip = panel(width: 320, height: 86, point: CGPoint(x: 195, y: 304), parent: gameRoot)
        tip.name = "control-tip"; tip.zPosition = 25
        let text = SKLabelNode(fontNamed: "AvenirNext-Medium")
        text.text = control == "rainbow" ? "Rainbow pops the largest neighboring color group." : "Bomb pops bubbles nearby. The guide previews its reach."
        text.fontSize = 16; text.numberOfLines = 3; text.preferredMaxLayoutWidth = 285
        text.verticalAlignmentMode = .center; tip.addChild(text)
        tip.run(.sequence([.wait(forDuration: 3), .fadeOut(withDuration: 0.3), .removeFromParent()]))
    }

    func showPracticeHint() {
        guard hasStartedPuzzle, !finished, levelMenu == nil, level == 0, !progress.practiceDone, progress.stars(0) == 0 else { return }
        var best: (Int, Set<Cell>)?
        for angle in stride(from: -1.2, through: 1.2, by: 0.08) {
            guard let landing = BubbleGeometry.flight(angle: angle, board: board).landing else { continue }
            var preview = board
            let result = preview.place(currentColor, at: landing)
            if best == nil || result.matched.count > best!.0 { best = (result.matched.count, result.matched) }
        }
        for cell in best?.1 ?? [] where board.bubbles[cell] != nil {
            let glow = SKShapeNode(circleOfRadius: 24)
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
        let sample = specialBubble(kind); sample.setScale(2); sample.position = CGPoint(x: 195, y: 496); overlay.addChild(sample)
        paragraph(kind.explanation, y: 400, parent: overlay)
        menuButton("Let's try it", name: "special-ready", point: CGPoint(x: 195, y: 310), parent: overlay, height: 44)
    }

    func showChallenge() {
        guard (questArea * LevelCatalog.levelsPerArea..<questArea * LevelCatalog.levelsPerArea + LevelCatalog.levelsPerArea).allSatisfy({ progress.stars($0) > 0 }) else { return }
        menuKind = "challenge"
        let overlay = makeMenu(background: LevelCatalog.areas[questArea].background)
        panel(width: 342, height: 62, point: CGPoint(x: 195, y: 723), parent: overlay)
        label("A little extra challenge", size: 25, point: CGPoint(x: 195, y: 720), parent: overlay)
        panel(width: 342, height: 300, point: CGPoint(x: 195, y: 470), parent: overlay)
        paragraph("Replay this station's opening puzzle with fewer shots and no boosters. Can you earn five stars?", y: 510, parent: overlay)
        label(progress.challengeWon(questArea) ? "Challenge completed ✓" : "An optional festival challenge", size: 17, point: CGPoint(x: 195, y: 375), parent: overlay)
        menuButton("Try the challenge", name: "challenge-play", point: CGPoint(x: 195, y: 248), parent: overlay)
        menuButton("Side quests", name: "quest-list", point: CGPoint(x: 195, y: 160), parent: overlay, height: 44)
    }

    func saveCheckpoint() {
        // A blocked selection must not save the previous board as the selected level.
        guard generatedLevel?.index == level, playingChallenge == challengeMode, playingDailyKey == dailyPuzzle?.day else { return }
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
        profiles.persistActive()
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
        questMarkers.removeAll()
        guard !challengeMode else { return }
        let quests = FestivalQuest.all.filter { quest in
            guard case .clear? = progress.adventure.activeStep(quest, level: level) else { return false }
            return !questPlay.collected.contains(quest.id)
        }
        let cells = board.bubbles.keys.filter { board.specials[$0] == nil && !board.blockers.contains($0) && !puzzleGoal.remaining.contains($0) }
            .sorted { $0.row == $1.row ? $0.column < $1.column : $0.row > $1.row }
        for (quest, cell) in zip(quests, cells) {
            guard let bubble = nodes[cell] else { continue }
            questMarkers[cell] = quest.id
            let marker = questIcon(quest.artifact(step: progress.adventure.count(quest)), size: 13, color: .white)
            marker.position = CGPoint(x: 12, y: -12); marker.zPosition = 1; bubble.addChild(marker)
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
        gameRoot.childNode(withName: "game-menu")?.position = GameplayHUDLayout.settingsCenter
        gameRoot.childNode(withName: "shots-counter")?.position = CGPoint(x: 195, y: 126)
        gameRoot.childNode(withName: "quest-objective")?.position = GameplayHUDLayout.goalCenter
        let boosterNames = ["rainbow", "bomb"]
        let leftHanded = progress.enabled(.leftHand)
        // Anchor the last slot at the right edge; each additional slot grows leftward.
        for (index, name) in boosterNames.enumerated() {
            let x = CGFloat(330 - (boosterNames.count - 1 - index) * 67)
            gameRoot.childNode(withName: name)?.position = CGPoint(x: leftHanded ? size.width - x : x, y: 84)
        }
        gameRoot.childNode(withName: "booster-tray")?.position.x = leftHanded ? 93.5 : 296.5
        gameRoot.childNode(withName: "control-dock")?.position.x = 195
        view?.preferredFramesPerSecond = levelMenu != nil || ProcessInfo.processInfo.isLowPowerModeEnabled ? 30 : 60
        let quiet = UIAccessibility.isReduceMotionEnabled || ProcessInfo.processInfo.isLowPowerModeEnabled
        updateCompanionMotion(quiet: quiet)
        let quietScenery = quiet || activeLevel.hasCalmGameplayArtwork
        gameRoot.childNode(withName: "ambient")?.isHidden = quietScenery
        gameRoot.childNode(withName: "ambient")?.isPaused = quietScenery
        for x in [17, 373] {
            let lantern = gameRoot.childNode(withName: "ambient-lantern-\(x)")
            lantern?.isHidden = activeLevel.hasCalmGameplayArtwork
            lantern?.isPaused = quietScenery
        }
        for node in Array(nodes.values) + [loaded, nextNode].compactMap({ $0 }) {
            let rim = node.childNode(withName: "bubble-rim") as? SKShapeNode
            rim?.strokeColor = UIColor.white.withAlphaComponent(progress.enabled(.contrast) ? 1 : 0.5)
            rim?.lineWidth = progress.enabled(.contrast) ? 2 : 1
        }
    }

    internal func updateCompanionMotion(quiet: Bool) {
        if quiet, let animal = gameRoot.childNode(withName: "companion-0") as? SKSpriteNode {
            animal.removeAllActions(); animal.position.y = 134; animal.setScale(1)
            animal.texture = companionTexture(progress.selected(.animal), frame: 0)
        } else if !quiet, let animal = gameRoot.childNode(withName: "companion-0"), animal.action(forKey: "breathing") == nil {
            animal.run(.repeatForever(.sequence([.scaleY(to: 1.015, duration: 1.5), .scaleY(to: 1, duration: 1.5)])), withKey: "breathing")
        }
        if let animal = gameRoot.childNode(withName: "companion-0") as? SKSpriteNode {
            animal.removeAction(forKey: "idle-expression")
            if !quiet {
                animal.run(.repeatForever(.sequence([
                    .wait(forDuration: 6.5, withRange: 2),
                    .run { [weak self, weak animal] in
                        guard let self, animal?.action(forKey: "loading") == nil else { return }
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

    func showSoundLevels() {
        menuKind = "sound-levels"
        let overlay = makeMenu(background: activeLevel.background)
        panel(width: 342, height: 420, point: CGPoint(x: 195, y: 448), parent: overlay)
        label("Sound & vibration", size: 27, point: CGPoint(x: 195, y: 602), parent: overlay)
        for (index, music) in [true, false].enumerated() {
            let y = CGFloat(505 - index * 112)
            let setting: GameSetting = music ? .music : .effects
            let audible = progress.enabled(setting) && progress.volumeStep(music: music) > 0
            menuButton("\(setting.title): \(audible ? "On" : "Off")", name: "setting-\(setting.rawValue)", point: CGPoint(x: 195, y: y + 58), parent: overlay, width: 200, height: 44)
            label("\(progress.volumeStep(music: music) * 20)%", size: 23, point: CGPoint(x: 195, y: y - 8), parent: overlay)
            menuButton("−", name: music ? "music-down" : "effects-down", point: CGPoint(x: 80, y: y), parent: overlay, width: 64, height: 44)
            menuButton("+", name: music ? "music-up" : "effects-up", point: CGPoint(x: 310, y: y), parent: overlay, width: 64, height: 44)
        }
        menuButton("Vibration: \(progress.enabled(.vibration) ? "On" : "Off")", name: "setting-\(GameSetting.vibration.rawValue)", point: CGPoint(x: 195, y: 300), parent: overlay, height: 44)
        menuButton("Back to settings", name: "sound-back", point: CGPoint(x: 195, y: 190), parent: overlay, height: 44)
    }

    func showAccessories() {
        menuKind = "accessories"
        let overlay = makeMenu(background: "festival-courtyard")
        panel(width: 342, height: 160, point: CGPoint(x: 195, y: 690), parent: overlay)
        label("Team pins", size: 30, point: CGPoint(x: 195, y: 728), parent: overlay)
        paragraph("Little gifts from the festival prize wheel and our friends.", y: 651, parent: overlay)
        menuButton("No pin", name: "pin-none", point: CGPoint(x: 195, y: 550), parent: overlay)
        for (index, prize) in progress.adventure.unlockedPins.enumerated() {
            menuButton(prize.title + (progress.adventure.equippedPin == prize ? " ✓" : ""), name: "pin-\(prize.rawValue)", point: CGPoint(x: 195, y: 478 - CGFloat(index) * 72), parent: overlay)
        }
        menuButton("Back to Team", name: "accessory-back", point: CGPoint(x: 195, y: 120), parent: overlay, height: 44)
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
        let animation = SKAction.animate(with: frames.map { companionTexture(friend, frame: $0, glance: kind == .human && frames == [1, 2]) }, timePerFrame: 0.16, resize: false, restore: true)
        sprite.run(repeating ? .repeatForever(animation) : animation, withKey: key)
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
        friend.atlasIndex >= 6 ? companionTexture(friend, frame: 1) : companionTexture(friend, frame: 0, glance: true)
    }

    func updateOperatorAppearance(quietMotion: Bool? = nil) {
        guard let buddy = gameRoot.childNode(withName: "companion-1") as? SKSpriteNode else { return }
        buddy.removeAction(forKey: "operating"); buddy.removeAction(forKey: "breathing")
        buddy.yScale = 1
        // One complete painted pose keeps the arms attached; the wheel covers the hands.
        buddy.texture = companionTexture(progress.selected(.human), frame: 0)
        buddy.removeAction(forKey: "expression")
        let quiet = quietMotion ?? (UIAccessibility.isReduceMotionEnabled || ProcessInfo.processInfo.isLowPowerModeEnabled)
        guard !quiet else { return }
        buddy.run(.repeatForever(.sequence([.scaleY(to: 1.006, duration: 2.1), .scaleY(to: 1, duration: 2.1)])), withKey: "breathing")
        // Swap complete painted poses, never detach or stretch an individual limb.
        buddy.run(.repeatForever(.sequence([
            .wait(forDuration: 4.8, withRange: 2.0),
            .run { [weak self, weak buddy] in
                guard let self, buddy?.action(forKey: "operating") == nil else { return }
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
        fitLabel(words, width: 212)
        let width = min(240, ceil(words.frame.width) + 28)
        let note = panel(width: width, height: 32, point: GameplayHUDLayout.feedbackCenter, parent: gameRoot)
        note.name = "character-reaction"; note.zPosition = 14
        note.addChild(words)
        note.run(.sequence([.wait(forDuration: quiet ? 2.2 : 1.8), .fadeOut(withDuration: 0.2), .removeFromParent()]))
    }

    func popEffect(at location: CGPoint, color: UIColor, special: SpecialBubble?, quiet: Bool) {
        let ring = SKShapeNode(circleOfRadius: 19)
        ring.position = location; ring.zPosition = 12; ring.strokeColor = special == nil ? color : .systemYellow
        ring.lineWidth = special == nil ? 3 : 5; ring.fillColor = .clear
        gameRoot.addChild(ring)
        ring.run(.sequence([.group([.scale(to: quiet ? 1 : special == nil ? 1.65 : 2.15, duration: 0.25), .fadeOut(withDuration: 0.25)]), .removeFromParent()]))
        guard !quiet else { return }
        for index in 0..<(special == nil ? 5 : 8) {
            let fragment = SKShapeNode(rectOf: CGSize(width: index % 2 == 0 ? 4 : 2, height: index % 2 == 0 ? 8 : 4), cornerRadius: 1)
            fragment.zRotation = CGFloat(index) * .pi / 4
            fragment.fillColor = index % 2 == 0 ? color : .white; fragment.strokeColor = .clear
            fragment.position = location; fragment.zPosition = 13
            gameRoot.addChild(fragment)
            let angle = CGFloat(index) * .pi * 2 / CGFloat(special == nil ? 5 : 8)
            fragment.run(.sequence([.group([.moveBy(x: cos(angle) * 44, y: sin(angle) * 44, duration: 0.3), .fadeOut(withDuration: 0.3), .scale(to: 0.2, duration: 0.3)]), .removeFromParent()]))
        }
    }

    func dropTrail(at location: CGPoint, color: UIColor) {
        for index in 0..<5 {
            let glint = SKShapeNode(circleOfRadius: 2)
            glint.position = CGPoint(x: location.x + CGFloat(index - 1) * 7, y: location.y + CGFloat(index) * 8)
            glint.fillColor = color; glint.strokeColor = .white; glint.zPosition = 11
            gameRoot.addChild(glint)
            glint.run(.sequence([.group([.moveBy(x: 0, y: -160, duration: 0.45), .fadeOut(withDuration: 0.45)]), .removeFromParent()]))
        }
    }

    func refreshQuestBadge() {
        gameRoot.childNode(withName: "quest-objective")?.removeFromParent()
    }

    internal func showObjectives() {
        menuKind = "objectives"
        let overlay = makeMenu(background: activeLevel.background)
        panel(width: 342, height: 550, point: CGPoint(x: 195, y: 443), parent: overlay)
        label(currentFestivalEvent?.mission ?? puzzleGoal.kind.title, size: 25, point: CGPoint(x: 195, y: 675), parent: overlay)
        if let title = overlay.children.last as? SKLabelNode { title.name = "objective-title"; fitLabel(title, width: 306) }
        let instructions = paragraph(activeLevel.objectiveHelp(board: board, goal: puzzleGoal, event: currentFestivalEvent), y: 640, parent: overlay)
        instructions.text = (instructions.text ?? "") + " " + PuzzleRating.fiveStarHint(budget: attemptShotBudget)
        instructions.verticalAlignmentMode = .top
        instructions.name = "objective-instructions"
        var cursor = instructions.frame.minY - 30
        let quests = challengeMode ? [] : FestivalQuest.all.filter { progress.adventure.activeStep($0, level: level) != nil }
        if !quests.isEmpty {
            label("Optional side quests", size: 16, point: CGPoint(x: 195, y: cursor), parent: overlay)
            cursor -= 32
        }
        for quest in quests {
            label(quest.title, size: 19, point: CGPoint(x: 195, y: cursor), parent: overlay)
            let detail = paragraph(quest.steps[progress.adventure.count(quest)], y: cursor - 20, parent: overlay)
            detail.verticalAlignmentMode = .top
            cursor = detail.frame.minY - 30
        }
        menuButton("Keep playing", name: "objective-close", point: CGPoint(x: 195, y: 110), parent: overlay, height: 50)
    }

    func cannonFeedback() {
        guard !UIAccessibility.isReduceMotionEnabled && !ProcessInfo.processInfo.isLowPowerModeEnabled,
              let cannon = gameRoot.childNode(withName: "cannon") else { return }
        cannon.run(.sequence([.moveBy(x: 0, y: -3, duration: 0.05), .moveBy(x: 0, y: 3, duration: 0.13)]), withKey: "cannon-recoil")
        let glow = SKShapeNode(circleOfRadius: 18)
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

    private func clearShotFeedback() {
        for name in ["target-feedback", "character-reaction", "drop-feedback"] {
            gameRoot.childNode(withName: name)?.removeFromParent()
        }
    }

    internal func showTargetFeedback() {
        clearShotFeedback()
        // Leave space on the left for the rescued object and on the right for the ceiling hanger.
        let banner = SKShapeNode(rectOf: CGSize(width: 218, height: 38), cornerRadius: 18)
        banner.name = "target-feedback"; banner.position = CGPoint(x: 231, y: GameplayHUDLayout.feedbackCenter.y); banner.zPosition = 15
        banner.fillColor = UIColor(red: 1, green: 0.91, blue: 0.57, alpha: 0.98)
        banner.strokeColor = .white; banner.lineWidth = 2; gameRoot.addChild(banner)
        let title = currentFestivalEvent.map { "\($0.targetNoun(count: 1).capitalized) ready!" } ?? (puzzleGoal.kind == .lanterns ? "Lantern rescued!" : puzzleGoal.kind == .charms ? "Charm collected!" : "Target reached!")
        let words = feedbackText("\(title) \(puzzleGoal.total - puzzleGoal.remaining.count)/\(puzzleGoal.total)", size: 15, at: .zero, parent: banner)
        words.numberOfLines = 1; fitLabel(words, width: 194)
        banner.run(.sequence([.wait(forDuration: 0.9), .fadeOut(withDuration: 0.2), .removeFromParent()]))
    }

    func showPuzzleResult(success: Bool, newBest: Bool, newChallengeRibbon: Bool) {
        let quiet = UIAccessibility.isReduceMotionEnabled || ProcessInfo.processInfo.isLowPowerModeEnabled
        let area = level / LevelCatalog.levelsPerArea
        let project = progress.festivalProject(area: area)
        // One featured message leaves room for the rating and the actual next action.
        let feature: String?
        var previewLanterns = false
        var countdownOnly = false
        if !success { feature = nil }
        else if dailyPuzzle != nil { feature = earnedDailyReward ? "Rainbow added to your saved boosters" : "Today's reward is already collected" }
        else if hostStageAdvanced { feature = residentMilestone }
        else if let quest = completedQuest { feature = quest.title + " • " + quest.rewardSummary }
        else if newlyCompletedProjectArea != nil { feature = "Festival open! Rainbow and Bomb added." }
        else if let residentMilestone { feature = residentMilestone }
        else if newChallengeRibbon { feature = "Challenge ribbon earned!" }
        else if challengeMode { feature = progress.challengeWon(area) ? nil : "Earn five stars for the challenge ribbon." }
        else if let project, let invitation = project.hostInvitation,
                progress.advancesFestivalProject(project.project, level: level + 1, challenge: challengeMode) {
            previewLanterns = area == Self.summerCourtyard && project.stage == 2
            feature = previewLanterns ? "Ren: " + invitation : invitation
        }
        else if earnedMedals.contains(.bankArtist) { feature = "Medal earned • Three bank matches" }
        else { countdownOnly = true; feature = project.flatMap { $0.complete ? nil : $0.milestonePreview } }
        let optionalVisit = success && dailyPuzzle == nil && !challengeMode && level + 1 < LevelCatalog.levelCount &&
            (hostStageAdvanced || completedQuest != nil || newlyCompletedProjectArea != nil || progress.pendingBuddy != nil)
        let height: CGFloat = (feature != nil ? 402 : 316) + (optionalVisit ? 68 : 0)
        let top = height / 2
        let card = SKShapeNode(rectOf: CGSize(width: 344, height: height), cornerRadius: 28)
        card.name = "result"; card.position = CGPoint(x: 195, y: 425); card.zPosition = 20
        card.fillColor = UIColor(red: 1, green: 0.95, blue: 0.80, alpha: 0.99)
        FestivalStyle.finish(card, as: .reward); gameRoot.addChild(card)
        FestivalStyle.reveal(card, quiet: quiet)
        let ribbon = SKShapeNode(rectOf: CGSize(width: 354, height: 51), cornerRadius: 12)
        ribbon.position.y = top - 24; ribbon.fillColor = FestivalStyle.coral
        FestivalStyle.finish(ribbon, as: .lacquer); card.addChild(ribbon)
        let eventTitle = success && currentFestivalEvent != nil ? project?.project.finale : nil
        let title = eventTitle ?? (dailyPuzzle != nil ? (success ? "Daily puzzle complete!" : "Try the daily puzzle again") : success ? "Level \(level + 1) complete!" : "Try level \(level + 1) again")
        let titleLabel = feedbackText(title, size: 24, at: .zero, parent: ribbon, color: .white)
        titleLabel.numberOfLines = 1; fitLabel(titleLabel, width: 324)
        if success {
            let summary = currentFestivalEvent?.completionSummary(bubblesLeft: board.bubbles.count) ?? puzzleGoal.victorySummary(on: board)
            let objective = feedbackText(summary, size: 13, at: CGPoint(x: 0, y: top - 80), parent: card)
            objective.name = "result-objective-summary"
            if puzzleGoal.kind != .clear {
                objective.position.x = 12
                objective.preferredMaxLayoutWidth = 258
                let object = rescueObject(kind: puzzleGoal.kind)
                object.name = "result-objective-icon"; object.position = CGPoint(x: -142, y: objective.position.y)
                card.addChild(object)
            }
            let stars = PuzzleRating.stars(shotsRemaining: shots, budget: attemptShotBudget)
            for index in 0..<PuzzleRating.maximumStars {
                let star = feedbackStar(radius: index == 2 ? 24 : 20, earned: index < stars)
                star.name = "result-star-\(index)"; star.position = CGPoint(x: CGFloat(index - 2) * 47, y: top - 132); card.addChild(star)
                if !quiet && index < stars {
                    star.setScale(0.05)
                    star.run(.sequence([.wait(forDuration: 0.08 + Double(index) * 0.08), .scale(to: 1.1, duration: 0.12), .scale(to: 1, duration: 0.1)]))
                }
            }
            let rating = feedbackText("\(stars) out of \(PuzzleRating.maximumStars) stars", size: 17, at: CGPoint(x: 0, y: top - 174), parent: card)
            rating.name = "result-star-rating"
            var scoreLine = (newBest ? "New best • " : "Score ") + String(score)
            if earnedCourtyardSouvenir {
                scoreLine += " • " + FestivalCelebration.forArea(area).souvenir + " saved in Album"
            }
            let points = feedbackText(scoreLine, size: 13, at: CGPoint(x: 0, y: top - 201), parent: card)
            points.numberOfLines = 1
            fitLabel(points, width: 304)
            points.name = "result-score"
            if let feature {
                let highlight = panel(width: 302, height: 64, point: CGPoint(x: 0, y: top - 261), parent: card)
                highlight.fillColor = FestivalStyle.ink
                highlight.name = countdownOnly ? "result-milestone" : "result-earned"
                let hasHost = hostStageAdvanced || (residentMilestone != nil && completedQuest == nil && newlyCompletedProjectArea == nil)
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
                let illustrated = portrait != nil || previewLanterns
                let words = feedbackText(feature, size: 14, at: CGPoint(x: illustrated ? 24 : 0, y: 0), parent: highlight, color: .white)
                words.name = dailyPuzzle != nil ? "result-reward-caption" : "result-detail"
                words.numberOfLines = 3
                words.preferredMaxLayoutWidth = illustrated ? 230 : 278
            }
        } else {
            let count = puzzleGoal.kind == .clear ? board.bubbles.count : puzzleGoal.remaining.count
            let noun = currentFestivalEvent?.targetNoun(count: count) ?? puzzleGoal.kind.targetNoun(count: count)
            let objective = feedbackText("\(count) \(noun) left", size: 23, at: CGPoint(x: 0, y: 58), parent: card)
            objective.name = "result-objective-summary"
            let tip = currentFestivalEvent?.retryTip ?? activeLevel.retryHint(board: board, goal: puzzleGoal, consecutiveLosses: progress.levelResults(level).consecutiveLosses)
                ?? (puzzleGoal.kind == .clear ? "Match a group supporting other bubbles to drop them together." : "Clear the bubbles supporting a marked target to bring it down.")
            let words = feedbackText(tip, size: 15, at: .zero, parent: card)
            words.name = "result-detail"; words.numberOfLines = 3
        }
        let next: String
        if dailyPuzzle != nil { next = success ? "Daily puzzle" : "Try again" }
        else if !success { next = progress.lives(for: level, challenge: challengeMode).available > 0 ? "Try again" : "Wait for a try" }
        else if hostStageAdvanced {
            switch level / LevelCatalog.levelsPerArea {
            case 0: next = "Visit Hana’s stall"
            case 2: next = "Visit Aki’s lantern walk"
            default: next = progress.festivalProject(area: Self.summerCourtyard)?.stage == 3 ? "Light the lanterns" : "See the pavilion"
            }
        }
        else if let completedQuest { next = completedQuest.id == "pinwheels" ? "Claim pinwheel decoration" : "Collect reward" }
        else if newlyCompletedProjectArea != nil { next = "See the celebration!" }
        else if let buddy = progress.pendingBuddy { next = "Meet " + buddy.name }
        else if challengeMode { next = homeArea == level / LevelCatalog.levelsPerArea ? backToLevels : "Back to map" }
        else if level == LevelCatalog.levelCount - 1 { next = "Celebrate!" }
        else { next = "Play level \(level + 2)" }
        if !success && dailyPuzzle == nil {
            let state = progress.lives(for: level, challenge: challengeMode)
            let tries = feedbackText("\(state.available)/5 tries" + (state.available < 5 ? " • +1 in " + state.countdown(at: Date()) : ""), size: 15, at: CGPoint(x: 0, y: -59), parent: card)
            tries.name = "result-tries"
        }
        if !success && dailyPuzzle != nil {
            let freeRetry = feedbackText("Free retry • same puzzle", size: 13, at: CGPoint(x: 0, y: -59), parent: card)
            freeRetry.name = "daily-retry-info"
        }
        if optionalVisit {
            menuButton("Play level \(level + 2)", name: "result-play", point: CGPoint(x: 0, y: 110 - top),
                       parent: card, width: 284, height: 56)
        }
        menuButton(next, name: "result-next", point: CGPoint(x: 0, y: 42 - top), parent: card, width: 284, height: 52)
        if success {
            for bubble in nodes.values { bubble.run(.fadeAlpha(to: 0.25, duration: quiet ? 0 : 0.25)) }
            let confetti = SKNode(); confetti.name = "victory-confetti"; confetti.zPosition = 22; gameRoot.addChild(confetti)
            let colors: [UIColor] = [.systemPink, .systemYellow, .systemTeal, .systemOrange]
            for index in 0..<(quiet ? 0 : 22) {
                let piece = SKShapeNode(rectOf: CGSize(width: 5, height: 9), cornerRadius: 1)
                piece.position = CGPoint(x: 35 + CGFloat(index) * 15, y: 677 + CGFloat(index % 3) * 19)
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

    func rescueObject(kind: PuzzleObjective) -> SKNode {
        if levelMenu == nil, let event = currentFestivalEvent, kind == event.objective, kind != .clear {
            return questIcon(event.targetSymbol, size: 22, color: .systemYellow)
        }
        if kind == .charms {
            let object = SKNode()
            let pouch = SKShapeNode(rectOf: CGSize(width: 17, height: 21), cornerRadius: 4)
            pouch.fillColor = .systemPink; pouch.strokeColor = .systemPurple; pouch.lineWidth = 1.5
            object.addChild(pouch)
            let flower = questIcon("sparkles", size: 10, color: .white); object.addChild(flower)
            let cord = SKShapeNode(ellipseOf: CGSize(width: 9, height: 7))
            cord.position.y = 13; cord.strokeColor = .systemOrange; cord.lineWidth = 2
            object.addChild(cord)
            return object
        }
        guard kind == .lanterns else { return questIcon(kind.symbol, size: 22, color: .systemPink) }
        let object = SKNode()
        let lantern = SKShapeNode(rectOf: CGSize(width: 17, height: 21), cornerRadius: 6)
        lantern.fillColor = .systemOrange; lantern.strokeColor = .systemRed; lantern.lineWidth = 1.5
        object.addChild(lantern)
        for x in [CGFloat(-4), 0, 4] {
            let rib = SKShapeNode(rectOf: CGSize(width: 1, height: 17))
            rib.position.x = x; rib.fillColor = .systemYellow; rib.strokeColor = .clear; object.addChild(rib)
        }
        for y in [CGFloat(-11), 11] {
            let cap = SKShapeNode(rectOf: CGSize(width: 12, height: 3), cornerRadius: 1)
            cap.position.y = y; cap.fillColor = .brown; cap.strokeColor = .clear; object.addChild(cap)
        }
        return object
    }

    func rescueEffect(at location: CGPoint, order: Int = 0, completing: Bool = false) {
        let icon = rescueObject(kind: puzzleGoal.kind)
        icon.name = "rescue-flight"; icon.position = location; icon.zPosition = 24; icon.setScale(1.3); gameRoot.addChild(icon)
        let halo = SKShapeNode(circleOfRadius: 22)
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
            self?.gameRoot.childNode(withName: "target-feedback")?.run(.sequence([.scale(to: 1.06, duration: 0.1), .scale(to: 1, duration: 0.1)]), withKey: "rescue-pulse")
        }, .fadeOut(withDuration: 0.1), .removeFromParent()]))
    }

    func celebrateArea() {
        let style = FestivalCelebration.forArea(level / LevelCatalog.levelsPerArea)
        let quiet = UIAccessibility.isReduceMotionEnabled || ProcessInfo.processInfo.isLowPowerModeEnabled
        let colors: [UIColor] = [.systemPink, .systemOrange, .systemTeal, .systemGreen, .systemYellow]
        for index in 0..<(quiet ? 3 : 14) {
            let charm = questIcon(style.symbol, size: quiet ? 15 : 12, color: colors[style.rawValue])
            charm.position = CGPoint(x: 44 + CGFloat(index) * (quiet ? 150 : 23), y: 710)
            charm.name = "area-celebration"; charm.zPosition = 19; gameRoot.addChild(charm)
            let drift = quiet ? SKAction.wait(forDuration: 0.6) : .moveBy(x: index % 2 == 0 ? 18 : -18, y: style == .lanterns ? 60 : -220, duration: 1.25)
            charm.run(.sequence([.group([drift, .fadeOut(withDuration: quiet ? 0.6 : 1.25)]), .removeFromParent()]))
        }
    }

    @discardableResult
    func addMapConversation(to overlay: SKNode) -> Bool {
        mapConversationArea = [mapArea, mapArea - 1].first { $0 >= 0 && progress.hasSouvenir(area: $0) && !progress.collection.readConversations.contains($0) }
        guard let area = mapConversationArea else { return false }
        let host = FestivalHost.all.first { $0.area == area }
        let neighbor = FestivalNeighbor.all.first { $0.area == area }
        let compact = mapArea < FestivalHost.all.count
        let card = panel(width: 112, height: compact ? 60 : 76, point: CGPoint(x: 70, y: compact ? 420 : 576), parent: overlay)
        card.name = "map-chat-dismiss"
        label(host?.name ?? neighbor?.name ?? "Your buddies", size: 14, point: CGPoint(x: 0, y: compact ? 16 : 21), parent: card)
        let words = SKLabelNode(fontNamed: "AvenirNext-Medium")
        let greeting = host?.encouragement ?? neighbor?.greeting ?? "What a lovely festival stop!"
        words.text = greeting.count <= 28 ? greeting : "What a lovely festival stop!"
        words.fontSize = compact ? 12 : 14; words.numberOfLines = 2; words.preferredMaxLayoutWidth = 100
        words.verticalAlignmentMode = .center; words.position.y = compact ? -2 : -4; card.addChild(words)
        label("Tap to close", size: 10, point: CGPoint(x: 0, y: compact ? -24 : -32), parent: card)
        return true
    }

    func addEarnedSouvenir(to overlay: SKNode, markers: [CGPoint]) {
        guard progress.hasSouvenir(area: mapArea), let location = FestivalMapLayout.souvenirPosition(markers: markers) else { return }
        let token = questIcon(FestivalCelebration.forArea(mapArea).symbol, size: 21, color: .systemYellow)
        token.position = location; overlay.addChild(token)
    }

    func showAlbum() {
        menuKind = "album"
        albumArea = min(LevelCatalog.areas.count - 1, max(0, albumArea))
        albumSelection = min(LevelCatalog.areas.count - 1, max(0, albumSelection))
        let overlay = makeMenu(background: LevelCatalog.areas[mapArea].background)
        panel(width: 350, height: 666, point: CGPoint(x: 195, y: 451), parent: overlay)
        label("Festival Album", size: 29, point: CGPoint(x: 195, y: 742), parent: overlay)
        if albumTab == "souvenirs" {
            label("Finish courtyards. Collect keepsakes.", size: 15, point: CGPoint(x: 195, y: 649), parent: overlay)
            let souvenirHelpY = min(CGFloat(380), 520 - CGFloat((LevelCatalog.areas.count - 1) / 5) * 94)
            label("Clear all 20 levels to earn each souvenir.", size: 14, point: CGPoint(x: 195, y: souvenirHelpY), parent: overlay)
        }
        for (index, tab) in ["souvenirs", "cast", "replay"].enumerated() {
            let title = tab == "souvenirs" ? "Souvenirs" : tab == "cast" ? "Cast" : "Replay"
            let name = "album-tab-" + tab
            menuButton(title, name: name, point: CGPoint(x: 85 + CGFloat(index) * 110, y: 687), parent: overlay, width: 102, height: 40)
            (overlay.childNode(withName: name) as? SKShapeNode)?.strokeColor = albumTab == tab ? .systemYellow : .white
        }
        if albumTab == "souvenirs" {
            for area in LevelCatalog.areas.indices {
                let card = panel(width: 55, height: 68, point: CGPoint(x: 67 + CGFloat(area % 5) * 64, y: 590 - CGFloat(area / 5) * 94), parent: overlay)
                card.name = "album-souvenir-\(area)"
                let owned = progress.hasSouvenir(area: area)
                card.addChild(questIcon(owned ? FestivalCelebration.forArea(area).symbol : "lock.fill", size: 26, color: owned ? .systemYellow : .systemGray3))
                label("Area \(area + 1)", size: 10, point: CGPoint(x: 0, y: -26), parent: card)
                card.strokeColor = area == albumSelection ? .systemYellow : .white
            }
            let discovered = albumSelection <= progress.unlockedLevel / LevelCatalog.levelsPerArea
            let owned = progress.hasSouvenir(area: albumSelection)
            let preview = questIcon(discovered ? FestivalCelebration.forArea(albumSelection).symbol : "lock.fill", size: 39, color: owned ? .systemYellow : .white)
            preview.name = "album-keepsake-preview"; preview.position = CGPoint(x: 195, y: 282); overlay.addChild(preview)
            label(discovered ? LevelCatalog.areas[albumSelection].name : "Mystery courtyard", size: 18, point: CGPoint(x: 195, y: 234), parent: overlay)
            label(discovered ? FestivalCelebration.forArea(albumSelection).souvenir : "A keepsake awaits", size: 15, point: CGPoint(x: 195, y: 199), parent: overlay)
            let first = albumSelection * LevelCatalog.levelsPerArea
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
            var cast: [(String, SKTexture, Bool)] = Companion.all.map { ($0.name, companionTexture($0, frame: 0), progress.unlocked($0)) }
            cast += FestivalHost.all.map { ($0.name, atlasTexture("festival-hosts", index: $0.portraitIndex), progress.hasMet($0)) }
            cast += FestivalNeighbor.all.filter { (5..<LevelCatalog.areas.count).contains($0.area) }.map { ($0.name, neighborTexture($0), progress.hasMet($0)) }
            albumPage = min(max(0, (cast.count - 1) / 6), max(0, albumPage))
            for (local, entry) in cast.dropFirst(albumPage * 6).prefix(6).enumerated() {
                let tile = panel(width: 140, height: 132, point: CGPoint(x: local % 2 == 0 ? 111 : 279, y: 574 - CGFloat(local / 2) * 151), parent: overlay)
                let portrait = SKSpriteNode(texture: entry.1, size: CGSize(width: 88, height: 88))
                portrait.position.y = 11; portrait.alpha = entry.2 ? 1 : 0.22; tile.addChild(portrait)
                label(entry.0, size: 14, point: CGPoint(x: 0, y: -48), parent: tile)
                if !entry.2 { tile.addChild(questIcon("lock.fill", size: 22, color: .white)) }
            }
            label("Page \(albumPage + 1)/\((cast.count + 5) / 6) • Meet friends to collect portraits", size: 12, point: CGPoint(x: 195, y: 190), parent: overlay)
        } else {
            label("Area \(albumArea + 1) • Optional replay goals", size: 18, point: CGPoint(x: 195, y: 649), parent: overlay)
            label("Medals: no boosters • 3 bank matches • 5 stars", size: 11, point: CGPoint(x: 195, y: 628), parent: overlay)
            for (index, filter) in ReplayFilter.allCases.enumerated() {
                let name = "album-filter-" + filter.rawValue
                menuButton(filter.rawValue, name: name, point: CGPoint(x: 85 + CGFloat(index) * 110, y: 605), parent: overlay, width: 102, height: 36)
                (overlay.childNode(withName: name) as? SKShapeNode)?.strokeColor = filter == replayFilter ? .systemYellow : .white
            }
            let levels = progress.replayLevels(area: albumArea, filter: replayFilter)
            for (row, index) in levels.enumerated() {
                let stars = progress.stars(index), medals = progress.medals(for: index).count
                menuButton("\(index + 1) • \(stars)/5★ • \(medals)/3 medals", name: "level-\(index)", point: CGPoint(x: row % 2 == 0 ? 103 : 287, y: 552 - CGFloat(row / 2) * 38), parent: overlay, width: 172, height: 34)
            }
            if levels.isEmpty { label("All caught up in this area!", size: 19, point: CGPoint(x: 195, y: 434), parent: overlay) }
        }
        if albumTab != "souvenirs" {
            menuButton("Previous", name: "album-prev", point: CGPoint(x: 105, y: 129), parent: overlay, width: 152, height: 44)
            menuButton("Next", name: "album-next", point: CGPoint(x: 285, y: 129), parent: overlay, width: 152, height: 44)
        }
        menuButton(homeArea == nil ? "Explore Map" : backToLevels, name: "album-back", point: CGPoint(x: 195, y: 65), parent: overlay, height: 44)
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
                // Center the object; the original color remains visible around its ivory window.
                let badge = SKShapeNode(circleOfRadius: 14)
                badge.name = "puzzle-target"; badge.fillColor = UIColor(red: 1, green: 0.97, blue: 0.84, alpha: 0.97)
                badge.strokeColor = .white; badge.lineWidth = 1.5; badge.zPosition = 5
                let rim = SKShapeNode(circleOfRadius: 22)
                rim.name = "target-rim"; rim.fillColor = .clear; rim.strokeColor = .systemYellow; rim.lineWidth = 3
                badge.addChild(rim)
                let object = rescueObject(kind: puzzleGoal.kind)
                object.name = "rescue-object"; object.zPosition = 1; badge.addChild(object)
                let sparkle = questIcon("sparkle", size: 9, color: .white)
                sparkle.position = CGPoint(x: 15, y: 15); badge.addChild(sparkle)
                node.addChild(badge)
            }
        }
    }

    func showPlayResults() {
        menuKind = "play-results"
        let overlay = makeMenu(background: LevelCatalog.areas[resultsArea].background)
        panel(width: 346, height: 606, point: CGPoint(x: 195, y: 455), parent: overlay)
        label("Play history", size: 28, point: CGPoint(x: 195, y: 719), parent: overlay)
        label("\(profiles.active.name) • Area \(resultsArea + 1)", size: 17, point: CGPoint(x: 195, y: 684), parent: overlay)
        label("Level     Attempts     Wins*     Saved*", size: 14, point: CGPoint(x: 195, y: 644), parent: overlay)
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
        label(summary.runs == 0 ? "Play a few puzzles to see your results" : "\(summary.runs) finished runs • \(summary.winPercent)% wins • \(summary.averageSaved) shots saved/win", size: 11, point: CGPoint(x: 195, y: 225), parent: overlay)
        label(String(format: "Boosters per run: %.1f • %d levels played", summary.boostersPerRun, summary.playedLevels), size: 11, point: CGPoint(x: 195, y: 203), parent: overlay)
        label("*Current balance • On this device only", size: 11, point: CGPoint(x: 195, y: 181), parent: overlay)
        menuButton("Previous", name: "results-prev", point: CGPoint(x: 105, y: 128), parent: overlay, width: 156, height: 44)
        menuButton("Next", name: "results-next", point: CGPoint(x: 285, y: 128), parent: overlay, width: 156, height: 44)
        menuButton("Settings", name: "results-back", point: CGPoint(x: 195, y: 65), parent: overlay, height: 44)
    }

    func decorateMechanism() {
        let linkage = SKShapeNode(rectOf: CGSize(width: 72, height: 8), cornerRadius: 3)
        linkage.position = CGPoint(x: 249, y: 153)
        linkage.fillColor = UIColor(red: 0.83, green: 0.61, blue: 0.33, alpha: 1)
        FestivalStyle.finish(linkage, as: .brass)
        gameRoot.addChild(linkage)
        let wheelSupport = SKShapeNode(rectOf: CGSize(width: 9, height: 22), cornerRadius: 3)
        wheelSupport.position = CGPoint(x: 290, y: 159)
        wheelSupport.fillColor = linkage.fillColor
        FestivalStyle.finish(wheelSupport, as: .brass)
        gameRoot.addChild(wheelSupport)
        let wheel = SKNode()
        wheel.name = "handwheel"
        wheel.position = CGPoint(x: 290, y: 173)
        wheel.zPosition = 3
        let rim = SKShapeNode(circleOfRadius: 24)
        rim.fillColor = UIColor(red: 0.36, green: 0.23, blue: 0.18, alpha: 1)
        rim.strokeColor = UIColor(red: 1, green: 0.82, blue: 0.5, alpha: 1)
        FestivalStyle.finish(rim, as: .wood); rim.lineWidth = 3
        wheel.addChild(rim)
        let innerRim = SKShapeNode(circleOfRadius: 20)
        innerRim.fillColor = .clear; innerRim.strokeColor = FestivalStyle.brass.withAlphaComponent(0.42)
        innerRim.lineWidth = 1; wheel.addChild(innerRim)
        for index in 0..<6 {
            let spoke = SKShapeNode(rectOf: CGSize(width: 4, height: 37), cornerRadius: 2)
            spoke.zRotation = CGFloat(index) * .pi / 3
            spoke.fillColor = UIColor(red: 0.89, green: 0.69, blue: 0.4, alpha: 1)
            FestivalStyle.finish(spoke, as: .brass)
            wheel.addChild(spoke)
        }
        let hub = SKShapeNode(circleOfRadius: 4)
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
        rim.strokeColor = UIColor.white.withAlphaComponent(progress.enabled(.contrast) ? 1 : 0.5)
        rim.lineWidth = progress.enabled(.contrast) ? 2 : 1; rim.fillColor = .clear
        sprite.addChild(rim)
        return sprite
    }

    func iconButton(_ symbol: String, name: String, point: CGPoint) {
        let box = panel(width: 48, height: 44, point: point, parent: gameRoot)
        box.fillColor = UIColor(red: 1, green: 0.97, blue: 0.85, alpha: 1)
        box.strokeColor = .systemOrange; box.lineWidth = 2
        box.name = name; box.zPosition = 11
        // Use the same rasterized, explicit tint as the rest of the game icons.
        let icon = questIcon(symbol, size: 28, color: UIColor(white: 0.45, alpha: 1))
        box.addChild(icon)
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
        let badge = SKShapeNode(circleOfRadius: 10)
        badge.fillColor = .darkGray
        badge.strokeColor = .white
        badge.position = CGPoint(x: 17, y: -12)
        box.addChild(badge)
        let count = SKLabelNode(fontNamed: "AvenirNext-Bold")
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
        rail.position = CGPoint(x: 195, y: 717)
        rail.fillColor = UIColor(red: 0.55, green: 0.31, blue: 0.16, alpha: 1)
        rail.strokeColor = UIColor(red: 1, green: 0.82, blue: 0.51, alpha: 1)
        rail.lineWidth = 2
        assembly.addChild(rail)
        for (index, x) in [CGFloat(34), CGFloat(356)].enumerated() {
            let hanger = SKShapeNode(rectOf: CGSize(width: 7, height: 26), cornerRadius: 3)
            hanger.name = "ceiling-support-\(index)"
            hanger.position = CGPoint(x: x, y: 738)
            hanger.fillColor = UIColor(red: 0.92, green: 0.72, blue: 0.43, alpha: 1)
            hanger.strokeColor = .brown
            gameRoot.addChild(hanger)
        }
        for column in 0..<BubbleBoard.columns {
            let hook = SKShapeNode(rectOf: CGSize(width: 3, height: 10), cornerRadius: 1)
            hook.position = CGPoint(x: left + CGFloat(column) * radius * 2, y: 705)
            hook.fillColor = UIColor(red: 1, green: 0.84, blue: 0.58, alpha: 1)
            hook.strokeColor = .clear
            assembly.addChild(hook)
        }
        let line = CGMutablePath(); line.move(to: CGPoint(x: 28, y: 338)); line.addLine(to: CGPoint(x: 362, y: 338))
        let danger = SKShapeNode(path: line); danger.strokeColor = .systemOrange; danger.lineWidth = 2; danger.alpha = 0.7
        gameRoot.addChild(danger)
    }

    func positionCeiling(animated: Bool) {
        let duration = animated && !UIAccessibility.isReduceMotionEnabled ? 0.3 : 0
        for (cell, node) in nodes {
            node.removeAction(forKey: "ceiling-position")
            if duration > 0 { node.run(.move(to: point(cell), duration: duration), withKey: "ceiling-position") }
            else { node.position = point(cell) }
        }
        let rail = gameRoot.childNode(withName: "ceiling-rail")
        rail?.removeAllActions()
        if duration > 0 { rail?.run(.moveTo(y: -CGFloat(ceilingOffset), duration: duration)) }
        else { rail?.position.y = -CGFloat(ceilingOffset) }
        for index in 0..<2 {
            if let support = gameRoot.childNode(withName: "ceiling-support-\(index)") as? SKShapeNode {
                support.path = CGPath(roundedRect: CGRect(x: -3.5, y: -13 - CGFloat(ceilingOffset) / 2, width: 7, height: 26 + CGFloat(ceilingOffset)), cornerWidth: 3, cornerHeight: 3, transform: nil)
                support.position.y = 738 - CGFloat(ceilingOffset) / 2
            }
        }
        if duration > 0 {
            ceilingMoving = true
            gameRoot.run(.sequence([.wait(forDuration: duration), .run { [weak self] in self?.ceilingMoving = false }]), withKey: "ceiling-move")
        }
    }

    internal func closeMenu() {
        glassHost?.reset(); gameRoot.isHidden = false
        childNode(withName: "outgoing-menu")?.removeFromParent()
        levelMenu?.removeFromParent()
        journeyTextures.removeAll(); journeyImages.removeAll()
        levelMenu = nil
        menuKind = "game"
        gameRoot.isPaused = false
        FestivalStyle.reveal(gameRoot)
        updateControlLayout()
        showPracticeHint()
    }

    func showLives() {
        menuKind = "lives"
        let overlay = makeMenu(background: LevelCatalog.level(level).background)
        panel(width: 342, height: 358, point: CGPoint(x: 195, y: 450), parent: overlay)
        label("Level \(level + 1) • Tries", size: 27, point: CGPoint(x: 195, y: 580), parent: overlay)
        for index in 0..<LevelLives.capacity {
            let heart = questIcon("heart.fill", size: 29, color: .systemPink)
            heart.name = "life-heart-\(index)"; heart.position = CGPoint(x: 115 + CGFloat(index) * 40, y: 531); overlay.addChild(heart)
        }
        let count = SKLabelNode(fontNamed: "AvenirNext-Bold")
        count.name = "lives-count"; count.fontSize = 23; count.position = CGPoint(x: 195, y: 480); overlay.addChild(count)
        let timer = SKLabelNode(fontNamed: "AvenirNext-Medium")
        timer.name = "lives-countdown"; timer.fontSize = 19; timer.position = CGPoint(x: 195, y: 441); overlay.addChild(timer)
        let help = paragraph("One try returns every five minutes. You can explore the map or play another unlocked level while you wait.", y: 377, parent: overlay, width: 290)
        help.fontSize = 15
        menuButton("Play level \(level + 1)", name: "lives-play", point: CGPoint(x: 195, y: 303), parent: overlay, width: 284, height: 50)
        menuButton(homeArea == nil ? "Explore Map" : "Visit " + homeName, name: "lives-map", point: CGPoint(x: 195, y: 220), parent: overlay, height: 48)
        refreshLivesScreen()
    }

    func refreshLivesScreen() {
        guard menuKind == "lives", let overlay = levelMenu else { return }
        let now = Date()
        let state = progress.lives(for: level, challenge: challengeMode, now: now)
        (overlay.childNode(withName: "lives-count") as? SKLabelNode)?.text = "\(state.available)/5 tries ready"
        (overlay.childNode(withName: "lives-countdown") as? SKLabelNode)?.text = state.available == 5 ? "All tries restored!" : "+1 try in " + state.countdown(at: now)
        let saved = progress.checkpoint
        let resumable = saved?.level == level && (saved?.challenge ?? false) == challengeMode && (saved?.hasStartedTry ?? false)
        let play = overlay.childNode(withName: "lives-play")
        play?.isHidden = state.available == 0 && !resumable
        if let title = play?.children.compactMap({ $0 as? SKLabelNode }).first {
            let verb = resumable ? "Resume" : "Play"
            title.text = "\(verb) \(challengeMode ? "challenge" : "level") \(level + 1)"
            fitLabel(title, width: 256)
        }
        for index in 0..<LevelLives.capacity { overlay.childNode(withName: "life-heart-\(index)")?.alpha = index < state.available ? 1 : 0.2 }
    }

    private func showLevelBriefing(restoring: Bool, mastery: ChallengeMedal? = nil, useLevelScenery: Bool = false) {
        var walkingMap: SKTexture?
        if !useLevelScenery && menuKind == "map" {
            scrollMap(to: FestivalMapLayout.focusedOffset(local: level))
            // Restore the glass artwork before taking the map snapshot.
            glassHost?.reset()
            walkingMap = levelMenu.flatMap { view?.texture(from: $0, crop: CGRect(origin: .zero, size: size)) }
        }
        if dailyPuzzle == nil && homeArea != level / LevelCatalog.levelsPerArea { homeArea = nil }
        briefingRestores = restoring
        let saved = restoring ? attemptCheckpoint : nil
        let definition = dailyPuzzle?.definition ?? LevelCatalog.level(level)
        let goal = saved.map { $0.goal ?? PuzzleGoal() } ?? definition.goal
        briefingGoal = goal.kind
        let budget = saved?.shotBudget ?? (challengeMode ? max(12, definition.shots * 3 / 4) : definition.shots)
        let candidateEvent = dailyPuzzle == nil && !challengeMode && (saved == nil || saved?.goal != nil) && (saved?.balanceVersion ?? GameLevel.balanceVersion) >= 7 ? FestivalEvent.forLevel(level) : nil
        let event = candidateEvent.flatMap { $0.objective == goal.kind && $0.goal.total == goal.total ? $0 : nil }
        let storyArt = event.flatMap { _ in FestivalProject.forArea(definition.area) }
            .flatMap { projectIllustration($0, fitting: CGSize(width: 300, height: 150)) }
        let previewBoard = saved?.board ?? definition.board
        briefingSpecials = [SpecialBubble.lantern, .riverPearl, .blossomSpark].filter {
            previewBoard.specials.values.contains($0) && !progress.hasLearned($0)
        }
        briefingObstacles = []
        var mechanicNotes: [String] = []
        if event == nil && !briefingSpecials.isEmpty {
            mechanicNotes.append(briefingSpecials.count == 1 ? briefingSpecials[0].previewHint :
                briefingSpecials.map(\.compactPreviewHint).joined(separator: "\n"))
        }
        if !previewBoard.armor.isEmpty && !progress.hasLearnedObstacle("armor") {
            briefingObstacles.append("armor")
            if event == nil { mechanicNotes.append("Ice rings need two matches.") }
        }
        if !previewBoard.blockers.isEmpty && !progress.hasLearnedObstacle("wood") {
            briefingObstacles.append("wood")
            if event == nil { mechanicNotes.append("Drop or bomb wooden blocks.") }
        }
        if event == nil && definition.isPrecision && !progress.hasLearnedObstacle("precision") {
            briefingObstacles.append("precision")
            mechanicNotes.append("Fewer shots: plan each match.")
        }
        let count = goal.remaining.count
        let noun = event?.targetNoun(count: count) ?? goal.kind.targetNoun(count: count)
        let mission: String
        if goal.kind == .clear { mission = "Clear every bubble" }
        else if event != nil { mission = "Free \(count) \(noun)" }
        else if goal.kind == .lanterns { mission = "Rescue \(count) \(noun)" }
        else if goal.kind == .charms { mission = "Collect \(count) \(noun)" }
        else { mission = "Clear \(count) \(noun)" }

        if let event {
            mechanicNotes.append(event.retryTip)
            if briefingObstacles.contains("armor") { mechanicNotes.append("Ice rings need two matches.") }
        } else if mechanicNotes.isEmpty, goal.kind != .clear, !progress.hasSeenObjective(goal.kind) {
            mechanicNotes.append("Pop or drop the glowing bubbles.")
        }
        if let mastery { mechanicNotes.append("Optional medal: " + mastery.title) }

        menuKind = "level-briefing"
        let overlay = makeMenu(background: definition.background)
        if let walkingMap, let art = overlay.children.first as? SKSpriteNode { art.texture = walkingMap }
        let veil = SKSpriteNode(color: UIColor.black.withAlphaComponent(0.58), size: size)
        veil.position = CGPoint(x: 195, y: 422); overlay.addChild(veil)
        // Measure the optional tips first so familiar puzzles have a shorter card.
        let summary = mechanicNotes.isEmpty ? nil : paragraph(mechanicNotes.joined(separator: "\n"), y: 0, parent: overlay)
        summary?.name = "briefing-objective-summary"
        summary?.fontSize = 16
        let artHeight: CGFloat = storyArt == nil ? 64 : 150
        let maxNotes: CGFloat = 280 - artHeight
        if let summary {
            while summary.fontSize > 14 && summary.frame.height > maxNotes { summary.fontSize -= 0.5 }
        }
        let notesHeight: CGFloat = summary.map { ceil($0.frame.height) + 20 } ?? 0
        let height = 310 + artHeight + notesHeight
        let top = 422 + height / 2
        let card = panel(width: 342, height: height, point: CGPoint(x: 195, y: 422), parent: overlay)
        card.name = "level-briefing-card"
        let title = dailyPuzzle != nil ? "Daily puzzle" : challengeMode ? "Challenge • Level \(level + 1)" :
            mastery == nil ? "Level \(level + 1)" : "Replay level \(level + 1)"
        label(title, size: 25, point: CGPoint(x: 195, y: top - 39), parent: overlay)
        if let titleLabel = overlay.children.last as? SKLabelNode { fitLabel(titleLabel, width: 306) }
        let artCenter = CGPoint(x: 195, y: top - 59 - artHeight / 2)
        if let storyArt {
            storyArt.name = "briefing-story-illustration"
            storyArt.position = artCenter; overlay.addChild(storyArt)
        } else {
            let icon = event.map { questIcon($0.targetSymbol, size: 22, color: .systemYellow) } ?? rescueObject(kind: goal.kind)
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
        let shotText = "\(shotsLeft) " + (shotsLeft == 1 ? "shot" : "shots") + (dailyPuzzle == nil ? "" : " • Free retries • No boosters")
        label(shotText, size: 16, point: CGPoint(x: 195, y: headingY - notesHeight - 39), parent: overlay)
        overlay.children.last?.name = "briefing-shot-budget"
        let bottom = top - height
        menuButton("Play", name: "briefing-play", point: CGPoint(x: 195, y: bottom + 114), parent: overlay, height: 54)
        menuButton(dailyPuzzle == nil ? backToLevels : "Back to daily puzzle", name: "briefing-back", point: CGPoint(x: 195, y: bottom + 46), parent: overlay, height: 44)
    }

    func beginSelectedLevel(confirmed: Bool = false) {
        if !confirmed { showLevelBriefing(restoring: false); return }
        if dailyPuzzle == nil, !ProcessInfo.processInfo.arguments.contains(where: { $0.hasSuffix("-preview") }),
           progress.lives(for: level, challenge: challengeMode).available == 0 { showLives(); return }
        hasStartedPuzzle = true
        closeMenu()
        startLevel()
        presentPuzzleIntroduction()
    }

    private func resumeSavedPuzzle(confirmed: Bool = false) {
        guard let saved = attemptCheckpoint else { showLevels(); return }
        level = saved.level
        challengeMode = saved.challenge ?? false
        if !saved.hasStartedTry && !confirmed { showLevelBriefing(restoring: true); return }
        if dailyPuzzle == nil && !saved.hasStartedTry && progress.lives(for: level, challenge: challengeMode).available == 0 { showLives(); return }
        hasStartedPuzzle = true
        closeMenu()
        startLevel(restoring: true)
        presentPuzzleIntroduction()
    }

    private func presentPuzzleIntroduction() {
        if !progress.tutorialSeen {
            tutorialPage = 0
            tutorialFromSettings = false
            returnMenu = "game"
            showTutorial()
        } else if let special = progress.nextSpecialLesson(in: board) {
            showSpecialHelp(special)
        }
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
        if let project = progress.festivalProject(area: host.area) {
            addVisitArt(status: project, portrait: atlasTexture("festival-hosts", index: host.portraitIndex),
                        id: host.id, bottom: conversationBase, to: overlay)
        }
        let returning = progress.hasMet(host)
        let message = returning ? host.greeting : host.introduction[dialoguePage]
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
        case "map": showLevels()
        case "map-extras": showMapExtras()
        case "settings": showSettings()
        case "game-menu": showGameMenu()
        default: closeMenu()
        }
    }

    func showSettings() {
        menuKind = "settings"
        let overlay = makeMenu(background: LevelCatalog.areas[level / LevelCatalog.levelsPerArea].background)
        panel(width: 342, height: 420, point: CGPoint(x: 195, y: 465), parent: overlay)
        label("Settings", size: 31, point: CGPoint(x: 195, y: 623), parent: overlay)
        for (index, item) in [("Sound & vibration", "sound-levels"), ("Controls & display", "control-settings"), ("How to play", "tutorial"), ("Play history", "play-results")].enumerated() {
            menuButton(item.0, name: item.1, point: CGPoint(x: 195, y: 556 - CGFloat(index) * 76), parent: overlay, height: 48)
        }
        menuButton(returnMenu == "game-menu" ? "Back to puzzle menu" : "Main menu", name: returnMenu == "game-menu" ? "back" : "home", point: CGPoint(x: 195, y: 176), parent: overlay, width: 270, height: 50)
    }

    func showControlSettings() {
        menuKind = "control-settings"
        let overlay = makeMenu(background: activeLevel.background)
        panel(width: 342, height: 390, point: CGPoint(x: 195, y: 474), parent: overlay)
        label("Controls & display", size: 27, point: CGPoint(x: 195, y: 618), parent: overlay)
        for (index, setting) in [GameSetting.guide, .contrast, .leftHand, .glass].enumerated() {
            menuButton("\(setting.title): \(progress.enabled(setting) ? "On" : "Off")", name: "setting-\(setting.rawValue)", point: CGPoint(x: 195, y: 552 - CGFloat(index) * 72), parent: overlay, height: 48)
        }
        menuButton("Back to Settings", name: "sound-back", point: CGPoint(x: 195, y: 211), parent: overlay, height: 44)
    }

    func showTutorial() {
        menuKind = "tutorial"
        let overlay = makeMenu(background: "festival-courtyard")
        let titles = ["Aim and pop", "Try a wall bounce", "A little extra help", "Festival surprises"]
        let bodies = ["Drag above the launcher to aim. Release to shoot. Drag back down toward the launcher to cancel. Match three bubbles with the same color and symbol.",
                      "Use the walls to reach tricky spots. Pop a supporting group to drop the bubbles below it. Finish the objective shown before the level to win. Tap the bubble your buddy holds to swap it with the loaded bubble.",
                      "Rainbow pops the largest neighboring color group. Bomb clears nearby bubbles. Their badges show how many you have. Tap one to prepare it, then shoot to use it. Tap it again to cancel. Hold an icon for help!"]
        panel(width: 342, height: 440, point: CGPoint(x: 195, y: 465), parent: overlay)
        label(titles[tutorialPage], size: 26, point: CGPoint(x: 195, y: 632), parent: overlay)
        if tutorialPage == 3 {
            let examples: [(SKNode, String)] = [
                (rescueObject(kind: .lanterns), "Rescue lanterns: pop or drop their glowing bubbles."),
                (specialBubble(.lantern), "Striped lanterns: match their color to clear a row."),
                (specialBubble(.riverPearl), "River pearls: match their color to get a shot back."),
                (specialBubble(.blossomSpark), "Blossom sparks: match their color to pop nearby bubbles.")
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
        menuButton(tutorialPage == 3 ? "Ready to play" : "Next", name: "tutorial-next", point: CGPoint(x: 195, y: 181), parent: overlay)
        menuButton("Skip", name: "tutorial-skip", point: CGPoint(x: 195, y: 109), parent: overlay, width: 132)
    }

    func finishTutorial() {
        progress.tutorialSeen = true
        if tutorialFromSettings { tutorialFromSettings = false; showSettings() }
        else if returnMenu == "game", FestivalHost.all.indices.contains(level / LevelCatalog.levelsPerArea), !progress.hasMet(FestivalHost.all[level / LevelCatalog.levelsPerArea]) {
            menuKind = "game"
            showHost(FestivalHost.all[level / LevelCatalog.levelsPerArea])
        } else { restoreMenu() }
    }

    func showMapBuddies(locked friend: Companion? = nil) {
        showLevels()
        menuKind = "map-buddies"
        guard let overlay = levelMenu else { return }
        for child in overlay.children { child.zPosition -= 20 }
        let picker = panel(width: 360, height: 342, point: CGPoint(x: 195, y: 258), parent: overlay)
        picker.fillColor = FestivalStyle.ink
        label("Friend & Buddy", size: 24, point: CGPoint(x: 195, y: 397), parent: overlay)
        let pages = (Companion.all.count + 5) / 6
        friendsPage = min(max(0, friendsPage), pages - 1)
        for (index, friend) in Companion.all.dropFirst(friendsPage * 6).prefix(6).enumerated() {
            let x = CGFloat(81 + (index % 3) * 114), y = CGFloat(327 - (index / 3) * 103)
            let tile = panel(width: 102, height: 96, point: CGPoint(x: x, y: y), parent: overlay)
            tile.name = "friend-\(friend.id)"
            let available = progress.unlocked(friend)
            let portrait = SKSpriteNode(texture: companionTexture(friend, frame: 0), size: CGSize(width: 56, height: 56))
            portrait.position.y = 17; portrait.alpha = available ? 1 : 0.35; tile.addChild(portrait)
            label(friend.name, size: 12, point: CGPoint(x: 0, y: -22), parent: tile)
            label(available ? progress.selected(friend.kind).id == friend.id ? "Selected ✓" : "Tap to choose" : "Locked", size: 12, point: CGPoint(x: 0, y: -39), parent: tile)
        }
        menuButton("More \(friendsPage + 1)/\(pages)", name: "friends-page", point: CGPoint(x: 81, y: 136), parent: overlay, width: 102, height: 40)
        menuButton("Pins", name: "accessories", point: CGPoint(x: 195, y: 136), parent: overlay, width: 102, height: 40)
        menuButton("Done", name: "map-buddies-close", point: CGPoint(x: 309, y: 136), parent: overlay, width: 102, height: 40)
        if let friend {
            let notice = panel(width: 342, height: 54, point: CGPoint(x: 195, y: 465), parent: overlay)
            notice.name = "team-unlock-notice"
            label(friend.name, size: 16, point: CGPoint(x: 0, y: 10), parent: notice)
            let requirement = SKLabelNode(fontNamed: "AvenirNext-Medium")
            requirement.text = friend.unlockDescription
            requirement.fontSize = 13; requirement.numberOfLines = 2; requirement.preferredMaxLayoutWidth = 310
            requirement.verticalAlignmentMode = .center; requirement.position.y = -11; notice.addChild(requirement)
        }
    }

    func showEnding() {
        menuKind = "ending"
        let overlay = makeMenu(background: "festival-dusk")
        panel(width: 342, height: 112, point: CGPoint(x: 195, y: 707), parent: overlay)
        label("Festival complete!", size: 30, point: CGPoint(x: 195, y: 717), parent: overlay)
        label("\(LevelCatalog.levelCount) stops • \(progress.totalStars)/\(LevelCatalog.maximumStars) stars", size: 18, point: CGPoint(x: 195, y: 682), parent: overlay)
        let ready = FestivalProject.all.filter { progress.festivalProject(area: $0.area)?.complete == true }.count
        label("\(ready)/\(FestivalProject.all.count) neighborhood celebrations", size: 14, point: CGPoint(x: 195, y: 658), parent: overlay)
        let cast = SKSpriteNode(imageNamed: "festival-title-cast")
        cast.size = CGSize(width: 372, height: 372)
        cast.position = CGPoint(x: 195, y: 458)
        overlay.addChild(cast)
        panel(width: 342, height: 100, point: CGPoint(x: 195, y: 243), parent: overlay)
        paragraph("Your festival is alive! Visit the projects you built, meet your friends, and collect every mastery medal.", y: 247, parent: overlay)
        menuButton("Explore again", name: "start-adventure", point: CGPoint(x: 195, y: 145), parent: overlay)
        menuButton("Main menu", name: "home", point: CGPoint(x: 195, y: 77), parent: overlay, width: 150)
        let fireworks = SKAction.sequence([.run { [weak self, weak overlay] in
            guard let self, let overlay else { return }
            let center = CGPoint(x: CGFloat.random(in: 70...320), y: CGFloat.random(in: 540...650))
            for i in 0..<12 {
                let spark = SKShapeNode(circleOfRadius: 3)
                spark.fillColor = self.palette[i % 5]
                spark.strokeColor = .clear
                spark.position = center
                overlay.addChild(spark)
                let angle = CGFloat(i) * .pi / 6
                spark.run(.sequence([.group([.moveBy(x: cos(angle) * 65, y: sin(angle) * 65, duration: 0.8), .fadeOut(withDuration: 0.8)]), .removeFromParent()]))
            }
        }, .wait(forDuration: 1.4)])
        if !UIAccessibility.isReduceMotionEnabled && !ProcessInfo.processInfo.isLowPowerModeEnabled { overlay.run(.repeatForever(fireworks)) }
    }

    internal func handleMenu(_ incomingNames: [String]) {
        if menuKind == "host-visit" {
            if incomingNames.contains("host-visit-back") { showLevels(); return }
            if let quest = FestivalQuest.all.first(where: { $0.area == mapArea && incomingNames.contains("host-quest-" + $0.id) }) {
                guard progress.adventure.available(quest, unlockedLevel: progress.unlockedLevel) else { return }
                if let host = FestivalHost.all.first(where: { $0.area == mapArea }) { progress.markMet(host) }
                showQuest(quest); return
            }
            guard incomingNames.contains("continue-stop") else { return }
        }
        if menuKind == "map-extras", incomingNames.contains("visit-summer-courtyard"),
           progress.unlockedLevel >= Self.summerCourtyard * LevelCatalog.levelsPerArea {
            showCourtyardHome(); return
        }
        if menuKind == "map", incomingNames.contains("market-return") {
            showCourtyardHome(area: 0, marketHome: true); return
        }
        if menuKind == "map", incomingNames.contains("courtyard-return"), campaignInCourtyard {
            showCourtyardHome(); return
        }
        if menuKind == "courtyard-home" {
            if incomingNames.contains("courtyard-levels") { homeArea = nil; showLevels(); return }
            if incomingNames.contains("courtyard-quest"), homeArea == 0 {
                if let quest = FestivalQuest.all.first(where: { $0.area == 0 && progress.adventure.hasPendingReward($0) }) {
                    showQuest(quest)
                } else { showQuests(area: 0) }
                return
            }
            if incomingNames.contains("courtyard-quest"), let quest = FestivalQuest.all.first(where: { $0.id == "pinwheels" }) {
                if let ren = FestivalHost.all.first(where: { $0.area == quest.area }) { progress.markMet(ren) }
                showQuest(quest); return
            }
            guard !Set(incomingNames).isDisjoint(with: ["continue-stop", "home", "album-open"]) else { return }
        }
        if handleProjectMenu(incomingNames) { return }
        if handleActivityMenu(incomingNames) { return }
        if menuKind == "level-briefing" {
            if incomingNames.contains("briefing-play") {
                progress.markObjectiveSeen(briefingGoal); progress.hasSeenTriesHelp = true
                for special in briefingSpecials { progress.markLearned(special) }
                for obstacle in briefingObstacles { progress.learnObstacle(obstacle) }
                profiles.persistActive()
                if briefingRestores { resumeSavedPuzzle(confirmed: true) }
                else { beginSelectedLevel(confirmed: true) }
            } else if incomingNames.contains("briefing-back") {
                if dailyPuzzle != nil { showDailyPuzzle() }
                else { mapArea = level / LevelCatalog.levelsPerArea; showLevels() }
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
        if menuKind == "map", names.contains("map-current-level") { scrollMap(to: FestivalMapLayout.focusedOffset(local: progress.unlockedLevel)); return }
        if names.contains("map-extras") { showMapExtras(); return }
        if names.contains("map-extras-close") { showLevels(); return }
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
        if menuKind == "map-buddies", incomingNames.contains("team-unlock-notice") { return }
        if names.contains("lives-play") {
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
        if names.contains("neighbor-back") { if neighborFromMap { showLevels() } else { showNeighbors() }; return }
        if names.contains("quest-dialogue-back") {
            if continueToQuestCelebration() { return }
            if questReturnMenu == "quests" { showQuests(area: questArea) }
            else if questReturnMenu == "host-visit" { showCourtyardHome(area: questArea) }
            else { mapArea = questArea; showLevels() }
            return
        }
        if names.contains("album-open") { albumTab = "souvenirs"; albumPage = 0; albumArea = mapArea; albumSelection = mapArea; showAlbum(); return }
        if names.contains("album-back") { showLevels(); return }
        if names.contains("album-prev") { if albumTab == "cast" { albumPage = max(0, albumPage - 1) } else { albumArea = max(0, albumArea - 1) }; showAlbum(); return }
        if names.contains("album-next") { if albumTab == "cast" { albumPage += 1 } else { albumArea = min(LevelCatalog.areas.count - 1, albumArea + 1) }; showAlbum(); return }
        if let tab = names.first(where: { $0.hasPrefix("album-tab-") }) { albumTab = String(tab.dropFirst(10)); albumPage = 0; showAlbum(); return }
        if let value = names.first(where: { $0.hasPrefix("album-filter-") }), let filter = ReplayFilter(rawValue: String(value.dropFirst(13))) { replayFilter = filter; showAlbum(); return }
        if let value = names.first(where: { $0.hasPrefix("album-souvenir-") }), let area = Int(value.dropFirst(15)) { albumSelection = area; showAlbum(); return }
        if names.contains("map-chat-dismiss"), let area = mapConversationArea { progress.dismissConversation(area: area); profiles.persistActive(); showLevels(); return }
        if names.contains("game-music"), menuKind == "game-menu" {
            if progress.enabled(.music) && progress.musicVolume > 0 { progress.toggle(.music) }
            else {
                if !progress.enabled(.music) { progress.toggle(.music) }
                if progress.volumeStep(music: true) == 0 { progress.changeVolume(music: true, by: 2) }
            }
            updateMusic()
            profiles.persistActive()
            showGameMenu()
            return
        }
        if names.contains("game-resume") { closeMenu(); return }
        if names.contains("map-resume") { resumeSavedPuzzle(); return }
        if names.contains("game-map") { mapArea = level / LevelCatalog.levelsPerArea; showLevels(); return }
        if names.contains("game-restart") { showRetryPrompt(); return }
        if menuKind == "map-buddies" {
            if names.contains("home") { showTitle(); return }
            if names.contains("map-buddies-close") { showLevels(); return }
            if !names.contains("friends-page") && !names.contains("accessories") && !names.contains(where: { $0.hasPrefix("friend-") }) { showLevels(); return }
        }
        if names.contains("play-results") { resultsArea = level / LevelCatalog.levelsPerArea; showPlayResults(); return }
        if names.contains("results-back") { showSettings(); return }
        if names.contains("results-prev") { resultsArea = max(0, resultsArea - 1); showPlayResults(); return }
        if names.contains("results-next") { resultsArea = min(LevelCatalog.areas.count - 1, resultsArea + 1); showPlayResults(); return }
        if names.contains("players") { showPlayers(); return }
        if names.contains("players-prev") { playersPage = max(0, playersPage - 1); showPlayers(); return }
        if names.contains("players-next") { playersPage += 1; showPlayers(); return }
        if names.contains("player-create") { namePlayer(rename: false); return }
        if names.contains("player-rename") { namePlayer(rename: true); return }
        if let name = names.first(where: { $0.hasPrefix("player-") }) { enterPlayer(String(name.dropFirst(7))); return }
        if names.contains("map-objective") { showQuests(area: mapArea); return }
        if names.contains("festival-menu") { showFestival(); return }
        if names.contains("quick-sound") {
            progress.toggleSound()
            updateMusic()
            showSettings(); return
        }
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
            saveCheckpoint()
            let saved = profiles.persistActive()
            if saved { progress.markSaved() }
            showSavedProgress(message: saved ? "Backup saved on this iPhone." : "Backup could not be confirmed. Check your iPhone’s free storage.")
            return
        }
        if names.contains("objective-close") { closeMenu(); return }
        if names.contains("neighbors") { if menuKind == "map" { questArea = mapArea }; showNeighbors(); return }
        if let name = names.first(where: { $0.hasPrefix("neighbor-") }), let neighbor = FestivalNeighbor.all.first(where: { "neighbor-\($0.id)" == name }) { showNeighbor(neighbor); return }
        if names.contains("special-ready"), let specialToLearn { progress.markLearned(specialToLearn); closeMenu(); return }
        if names.contains("open-challenge") { showChallenge(); return }
        if names.contains("challenge-play") { level = questArea * LevelCatalog.levelsPerArea; challengeMode = true; beginSelectedLevel(); return }
        if names.contains("sound-levels") { showSoundLevels(); return }
        if names.contains("control-settings") { showControlSettings(); return }
        if names.contains("sound-back") { showSettings(); return }
        if let name = names.first(where: { ["music-up", "music-down", "effects-up", "effects-down"].contains($0) }) {
            progress.changeVolume(music: name.hasPrefix("music"), by: name.hasSuffix("up") ? 1 : -1)
            updateMusic()
            showSoundLevels(); return
        }
        if names.contains("accessories") { showAccessories(); return }
        if names.contains("accessory-back") { showMapBuddies(); return }
        if names.contains("friends-page") { friendsPage = (friendsPage + 1) % ((Companion.all.count + 5) / 6); showMapBuddies(); return }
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
        if names.contains("host-quests") { mapArea = introHost?.area ?? mapArea; showLevels(); return }
        if names.contains("quest-list") { showQuests(area: questArea); return }
        if names.contains("quest-back") { mapArea = questArea; showLevels(); return }
        if names.contains("open-wheel") { questArea = mapArea; showWheel(); return }
        if names.contains("wheel-spin") { spinWheel(); return }
        if names.contains("title-visit") || names.contains("title-levels") {
            homeArea = nil
            mapArea = progress.currentLevel / LevelCatalog.levelsPerArea
            if names.contains("title-levels") { showLevels() }
            else if mapArea < 3 { showCourtyardHome(area: mapArea, marketHome: mapArea == 0) }
            else { showFestivalProject(area: mapArea) }
            return
        }
        if names.contains("start-continue") {
            mapArea = progress.currentLevel / LevelCatalog.levelsPerArea
            homeArea = mapArea < 2 && progress.checkpoint?.challenge != true ? mapArea : nil
            level = progress.currentLevel
            if progress.checkpoint != nil { resumeSavedPuzzle() }
            else { challengeMode = false; showLevelBriefing(restoring: false, useLevelScenery: true) }
            return
        }
        if names.contains("courtyard-greeting") {
            if let host = FestivalHost.all.first(where: { $0.area == mapArea }) { showHost(host) }
            else if let neighbor = FestivalNeighbor.all.first(where: { $0.area == mapArea }) { showNeighbor(neighbor) }
            return
        }
        if names.contains("continue-stop") {
            if homeArea != progress.currentLevel / LevelCatalog.levelsPerArea { homeArea = nil }
            level = progress.currentLevel
            if progress.checkpoint != nil { resumeSavedPuzzle() }
            else { challengeMode = false; beginSelectedLevel() }
            return
        }
        if menuKind == "quest-detail", names.contains("quest-accept") || names.contains("quest-play"), let selectedQuest {
            if names.contains("quest-accept") {
                progress.adventure.accept(selectedQuest, unlockedLevel: progress.unlockedLevel)
                if let host = FestivalHost.all.first(where: { $0.area == selectedQuest.area }) { progress.markMet(host) }
            }
            let saved = progress.checkpoint
            if let next = progress.adventure.nextLevel(selectedQuest, unlockedLevel: progress.unlockedLevel,
                                                       savedLevel: saved?.challenge == true ? nil : saved?.level) {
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
        if names.contains("start-adventure") { homeArea = nil; mapArea = progress.currentLevel / LevelCatalog.levelsPerArea; showLevels(allowWelcome: true) }
        else if names.contains("home") { showTitle() }
        else if names.contains("area-prev") { mapArea = max(0, mapArea - 1); showLevels() }
        else if names.contains("area-next") { mapArea = min(LevelCatalog.areas.count - 1, min(progress.unlockedLevel / LevelCatalog.levelsPerArea + 1, mapArea + 1)); showLevels(allowWelcome: true) }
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
        else if names.contains("friends") { showMapBuddies() }
        else if names.contains("back") { restoreMenu() }
        else if names.contains("tutorial") { tutorialFromSettings = true; tutorialPage = 0; showTutorial() }
        else if names.contains("tutorial-skip") { finishTutorial() }
        else if names.contains("tutorial-next") { if tutorialPage < 3 { tutorialPage += 1; showTutorial() } else { finishTutorial() } }
        else if names.contains("dialogue-skip") { finishIntroduction() }
        else if names.contains("dialogue-next"), let host = introHost {
            if !progress.hasMet(host) && dialoguePage < host.introduction.count - 1 { dialoguePage += 1; showHost(host) } else { finishIntroduction() }
        }
        else if let name = names.first(where: { $0.hasPrefix("setting-") }), let setting = GameSetting(rawValue: String(name.dropFirst(8))) {
            if (setting == .music || setting == .effects), progress.volumeStep(music: setting == .music) == 0 {
                if !progress.enabled(setting) { progress.toggle(setting) }
                progress.changeVolume(music: setting == .music, by: setting == .music ? 2 : 3)
            } else { progress.toggle(setting) }
            updateControlLayout()
            updateMusic()
            if menuKind == "sound-levels" { showSoundLevels() }
            else if menuKind == "control-settings" { showControlSettings() }
            else { showSettings() }
        }
        else if let name = names.first(where: { $0.hasPrefix("friend-") }), let friend = Companion.all.first(where: { "friend-\($0.id)" == name }) {
            guard progress.unlocked(friend) else { previewReturnMenu = "map-buddies"; showCompanionPreview(friend); return }
            progress.select(friend)
            progress.welcome(friend)
            if friend.kind == .human { updateOperatorAppearance() }
            showMapBuddies()
        }
        else if let name = names.first(where: { $0.hasPrefix("level-") }), let selected = Int(name.dropFirst(6)), LevelCatalog.levels.indices.contains(selected), selected <= progress.unlockedLevel {
            level = selected
            challengeMode = false
            if let saved = progress.checkpoint, saved.level == level, saved.challenge != true {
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

    func showDailyPuzzle() {
        saveCheckpoint()
        leaveDailyPuzzle()
        let puzzle = progress.activities.daily(unlocked: progress.unlockedLevel)
        let complete = progress.activities.completed(puzzle)
        let saved = progress.activities.checkpoint(for: puzzle)
        menuKind = "daily-puzzle"
        let overlay = makeMenu(background: puzzle.definition.background)
        let card = panel(width: 342, height: 490, point: CGPoint(x: 195, y: 463), parent: overlay)
        card.name = "daily-puzzle-card"
        label("Daily festival puzzle", size: 26, point: CGPoint(x: 195, y: 657), parent: overlay)
        label(puzzle.difficulty, size: 17, point: CGPoint(x: 195, y: 611), parent: overlay)
        let icon = shotNode(.rainbow); icon.position = CGPoint(x: 195, y: 550); icon.setScale(1.4); overlay.addChild(icon)
        paragraph(complete ? "Today's reward is collected. Play again just for fun!" : "Win today's puzzle to save one Rainbow for your journey.", y: 477, parent: overlay)
        label("Free retries • Boosters are disabled", size: 14, point: CGPoint(x: 195, y: 383), parent: overlay)
        label("New puzzle at midnight UTC", size: 12, point: CGPoint(x: 195, y: 353), parent: overlay)
        menuButton(saved == nil ? (complete ? "Play again" : "See today's puzzle") : "Resume daily puzzle", name: "daily-play", point: CGPoint(x: 195, y: 284), parent: overlay, height: 50)
        menuButton(backToLevels, name: "activity-back", point: CGPoint(x: 195, y: 155), parent: overlay, height: 48)
    }

    func showGarden() {
        if menuKind != "festival-garden" {
            gardenReturnHost = menuKind == "quest-detail" && questReturnMenu == "host-visit"
                ? FestivalHost.all.first(where: { $0.area == selectedQuest?.area }) : nil
        }
        menuKind = "festival-garden"
        let overlay = makeMenu(background: "festival-courtyard")
        panel(width: 350, height: 100, point: CGPoint(x: 195, y: 668), parent: overlay)
        let meadow = panel(width: 350, height: 252, point: CGPoint(x: 195, y: 488), parent: overlay)
        meadow.name = "garden-plots"; meadow.fillColor = UIColor(red: 0.19, green: 0.39, blue: 0.27, alpha: 0.98)
        panel(width: 350, height: 200, point: CGPoint(x: 195, y: 245), parent: overlay)
        label("My festival garden", size: 28, point: CGPoint(x: 195, y: 671), parent: overlay)
        label("Choose a decoration, then tap a spot.", size: 14, point: CGPoint(x: 195, y: 633), parent: overlay)
        let available = progress.activities.availableDecorations(adventure: progress.adventure)
        if let selected = gardenSelection, !available.contains(selected) { gardenSelection = .blossoms }
        for slot in 0..<6 {
            let x = CGFloat(83 + slot % 3 * 112), y = CGFloat(551 - slot / 3 * 128)
            let spot = SKShapeNode(circleOfRadius: 38)
            spot.name = "garden-slot-\(slot)"; spot.position = CGPoint(x: x, y: y)
            spot.fillColor = UIColor(red: 0.17, green: 0.35, blue: 0.26, alpha: 1)
            spot.strokeColor = FestivalStyle.cream; spot.lineWidth = 2
            overlay.addChild(spot)
            let decoration = progress.activities.decoration(at: slot)
            let quest = decoration?.questID.flatMap { id in FestivalQuest.all.first { $0.id == id } }
            let style = quest.map { progress.adventure.style($0) } ?? 0
            let tint = decoration == nil ? FestivalStyle.cream : [UIColor.systemPink, .systemYellow, .systemTeal][style]
            spot.addChild(questIcon(decoration?.symbol ?? "plus", size: decoration == nil ? 22 : 40, color: tint))
            label(decoration?.title ?? "Empty spot", size: 10, point: CGPoint(x: x, y: y - 54), parent: overlay)
        }
        label("Selected: " + (gardenSelection?.title ?? "Remove decoration"), size: 16, point: CGPoint(x: 195, y: 314), parent: overlay)
        menuButton("Next decoration", name: "garden-next", point: CGPoint(x: 134, y: 277), parent: overlay, width: 184, height: 46)
        menuButton("Remove", name: "garden-clear", point: CGPoint(x: 288, y: 277), parent: overlay, width: 104, height: 46)
        label("Earn more decorations from side quests.", size: 13, point: CGPoint(x: 195, y: 219), parent: overlay)
        label("Saved automatically for " + profiles.active.name, size: 11, point: CGPoint(x: 195, y: 183), parent: overlay)
        let gardenExit = gardenReturnHost.map { "Back to " + $0.name } ?? backToLevels
        menuButton(celebrationAfterQuest ? "See the celebration" : gardenExit, name: "activity-back", point: CGPoint(x: 195, y: 94), parent: overlay, height: 48)
    }

    func continueToQuestCelebration() -> Bool {
        guard celebrationAfterQuest, let area = newlyCompletedProjectArea else { return false }
        completedQuest = nil
        newlyCompletedProjectArea = nil
        showFestivalProject(area: area, celebrating: true)
        return true
    }

    func handleActivityMenu(_ names: [String]) -> Bool {
        if menuKind == "map-extras", names.contains("daily-open") { showDailyPuzzle(); return true }
        if menuKind == "quest-detail", names.contains("quest-garden"), let selectedQuest, progress.adventure.completed(selectedQuest) { showGarden(); return true }
        if menuKind == "map-extras", names.contains("garden-open") { showGarden(); return true }
        if menuKind == "daily-puzzle" {
            if names.contains("activity-back") { showLevels() }
            else if names.contains("daily-play") {
                let puzzle = progress.activities.daily(unlocked: progress.unlockedLevel)
                dailyPuzzle = puzzle; level = puzzle.level; challengeMode = true
                // Always show the objective and require an explicit Play tap.
                showLevelBriefing(restoring: progress.activities.checkpoint(for: puzzle) != nil)
            }
            return true
        }
        if menuKind == "festival-garden" {
            if names.contains("activity-back") {
                if continueToQuestCelebration() { return true }
                if let host = gardenReturnHost { showCourtyardHome(area: host.area) } else { showLevels() }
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

    func refreshProjectSummary(in overlay: SKNode) {
        guard let header = overlay.childNode(withName: "map-journey-header"),
              let status = progress.festivalProject(area: mapArea) else { return }
        header.childNode(withName: "project-header-content")?.removeFromParent()
        let content = SKNode(); content.name = "project-header-content"; header.addChild(content)
        let icon = questIcon(status.project.symbol, size: 25, color: .systemYellow)
        icon.position = CGPoint(x: -148, y: 3); content.addChild(icon)
        label(status.project.title, size: 18, point: CGPoint(x: 4, y: 9), parent: content)
        if let title = content.children.last as? SKLabelNode { fitLabel(title, width: 260) }
        label(status.nextReward, size: 12, point: CGPoint(x: 4, y: -11), parent: content)
        if let caption = content.children.last as? SKLabelNode { fitLabel(caption, width: 260) }
        let more = questIcon("chevron.right", size: 12, color: FestivalStyle.cream)
        more.position = CGPoint(x: 153, y: 0); content.addChild(more)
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

    func addProjectSites(to route: SKNode) {
        let nearby = FestivalRoadMoment.near(offset: route.position.y)
        let wanted = Set(nearby.map(\.level))
        for node in route.children where node.name?.hasPrefix("project-site-") == true || node.name == "journey-landmark" {
            if let level = node.userData?["momentLevel"] as? Int, !wanted.contains(level) { node.removeFromParent() }
        }
        for moment in nearby {
            let project = moment.project, step = moment.step
            let name = "project-site-\(project.area)-\(step)"
            guard route.childNode(withName: name) == nil else { continue }
            guard let status = progress.festivalProject(area: project.area) else { continue }
            addRoadLandmark(moment, ready: moment.isReady(cleared: status.cleared), to: route)
            let site = SKShapeNode(rect: CGRect(x: -56, y: -29, width: 112, height: 113), cornerRadius: 8)
            site.fillColor = .clear; site.strokeColor = .clear
            site.name = name
            site.position = project.sitePosition(stage: step); site.zPosition = 2
            let display = projectDisplay(project, stage: moment.constructionStage(cleared: status.cleared), includeGuests: false)
            display.setScale(0.56); display.position.y = 8; site.addChild(display)
            addRoadActivity(moment, ready: moment.isReady(cleared: status.cleared), to: site)
            let sign = SKShapeNode(rectOf: CGSize(width: 112, height: 22), cornerRadius: 6)
            sign.name = "journey-scene-sign"; sign.position.y = -17
            sign.fillColor = FestivalStyle.ink; sign.strokeColor = step == 3 ? .systemYellow : FestivalStyle.cream; site.addChild(sign)
            label(moment.caption(cleared: status.cleared), size: 10, point: CGPoint(x: 0, y: -20), parent: site)
            if let caption = site.children.last as? SKLabelNode { fitLabel(caption, width: 104) }
            site.userData = ["momentLevel": moment.level, "finaleLevel": project.finaleLevel, "isControl": true] as NSMutableDictionary
            route.addChild(site)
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
        label(status.complete ? "Built with your regular level wins" : "New level wins build this festival", size: 13, point: CGPoint(x: 195, y: 698), parent: overlay)
        let host = FestivalHost.all.first { $0.area == area }
        let neighbor = FestivalNeighbor.all.first { $0.area == area }
        if let texture = host.map({ atlasTexture("festival-hosts", index: $0.portraitIndex) }) ?? neighbor.map({ neighborTexture($0) }) {
            let portrait = SKSpriteNode(texture: texture, size: CGSize(width: 94, height: 94))
            portrait.name = "project-resident"; portrait.position = CGPoint(x: 79, y: 610); overlay.addChild(portrait)
            label(host?.name ?? neighbor?.name ?? "Your neighbor", size: 13, point: CGPoint(x: 79, y: 553), parent: overlay)
        }
        panel(width: 218, height: 100, point: CGPoint(x: 251, y: 611), parent: overlay)
        let words = paragraph(status.project.story(stage: status.stage),
                              y: 616, parent: overlay, width: 184)
        words.position.x = 251; words.fontSize = 14; words.name = "project-invitation"
        panel(width: 350, height: 196, point: CGPoint(x: 195, y: 449), parent: overlay)
        if let art = projectIllustration(status.project, fitting: CGSize(width: 318, height: 159)) {
            art.position = CGPoint(x: 195, y: 435); overlay.addChild(art)
        } else {
            let display = projectDisplay(status.project, stage: status.stage)
            display.position = CGPoint(x: 195, y: 386); overlay.addChild(display)
        }
        label("\(status.cleared)/20 levels • \(status.stage)/4 preparations", size: 15, point: CGPoint(x: 195, y: 524), parent: overlay)
        label(status.nextReward, size: 13, point: CGPoint(x: 195, y: 326), parent: overlay)
        if let next = overlay.children.last as? SKLabelNode { fitLabel(next, width: 330) }
        let mastery = panel(width: 350, height: 82, point: CGPoint(x: 195, y: 258), parent: overlay)
        mastery.name = "project-mastery"; mastery.userData?["isControl"] = true
        let earned = status.project.levels.filter { progress.medals(for: $0).contains(projectMastery) }.count
        label("Optional replay goal • tap to change", size: 12, point: CGPoint(x: 153, y: 280), parent: overlay)
        overlay.children.last?.name = "project-replay-heading"
        if let heading = overlay.children.last as? SKLabelNode { fitLabel(heading, width: 224) }
        label(projectMastery.title + " • \(earned)/20", size: 15, point: CGPoint(x: 153, y: 256), parent: overlay)
        overlay.children.last?.name = "project-replay-goal"
        if let goal = overlay.children.last as? SKLabelNode { fitLabel(goal, width: 224) }
        label("Replays do not add festival progress", size: 11, point: CGPoint(x: 153, y: 234), parent: overlay)
        overlay.children.last?.name = "project-replay-caption"
        if let caption = overlay.children.last as? SKLabelNode { fitLabel(caption, width: 224) }
        let replay = projectMasteryLevel(status.project)
        menuButton(replay == nil ? (status.cleared == 0 ? "Soon" : "Done") : "Replay", name: "project-mastery-play", point: CGPoint(x: 118, y: 0), parent: mastery, width: 84, height: 44)
        mastery.childNode(withName: "project-mastery-play")?.alpha = replay == nil ? 0.45 : 1
        let canClaim = status.complete && !status.rewardCollected
        let canContinueCelebration = status.complete && status.rewardCollected && celebrating
        let title = canClaim ? "Collect Rainbow + Bomb" : canContinueCelebration ? "Continue journey" : "Back to level map"
        let action = canClaim ? "project-claim" : canContinueCelebration ? "project-continue" : "project-back"
        menuButton(title, name: action, point: CGPoint(x: 195, y: 177), parent: overlay, width: 320, height: 50)
        if action != "project-back" {
            menuButton("Back to level map", name: "project-back", point: CGPoint(x: 195, y: 100), parent: overlay, height: 44)
        } else if let host, (area == 0 || area == 2), progress.hostIsAvailable(host) {
            menuButton("Visit " + host.name, name: "project-visit-host", point: CGPoint(x: 195, y: 100), parent: overlay, width: 210, height: 44)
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

    func projectMasteryLevel(_ project: FestivalProject) -> Int? {
        project.levels.first { $0 <= progress.unlockedLevel && progress.stars($0) > 0 && !progress.medals(for: $0).contains(projectMastery) }
    }

    func nextProjectLevel(_ project: FestivalProject) -> Int {
        project.levels.first { $0 <= progress.unlockedLevel && progress.stars($0) == 0 } ?? min(project.finaleLevel, progress.unlockedLevel)
    }

    func handleProjectMenu(_ names: [String]) -> Bool {
        if menuKind == "map" {
            if names.contains("map-journey-header") { showFestivalProject(area: mapArea); return true }
            if let name = names.first(where: { $0.hasPrefix("project-site-") }),
               let token = name.dropFirst("project-site-".count).split(separator: "-").first,
               let area = Int(token) { showFestivalProject(area: area); return true }
        }
        guard menuKind == "festival-project", let project = FestivalProject.forArea(projectArea) else { return false }
        if names.contains("project-visit-host"), projectArea == 0 || projectArea == 2 {
            showCourtyardHome(area: projectArea)
        } else if names.contains("project-back") {
            homeArea = nil
            mapArea = projectArea; showLevels()
            scrollMap(to: FestivalMapLayout.focusedOffset(local: progress.festivalProject(area: projectArea)?.complete == true ? project.finaleLevel : nextProjectLevel(project)))
        }
        else if names.contains("project-continue") {
            if finished && won && level == project.finaleLevel { continueAfterResult() }
            else if progress.completedCount == LevelCatalog.levelCount { showEnding() }
            else {
                level = progress.currentLevel; challengeMode = false
                if progress.checkpoint != nil { resumeSavedPuzzle() } else { beginSelectedLevel() }
            }
        }
        else if names.contains("project-claim") {
            let earned = progress.claimProjectReward(area: projectArea)
            profiles.persistActive(); showFestivalProject(area: projectArea, celebrating: earned)
        } else if names.contains("project-mastery-play") {
            if let candidate = projectMasteryLevel(project) {
                level = candidate; challengeMode = false
                let saved = progress.checkpoint
                showLevelBriefing(restoring: saved?.level == level && saved?.challenge != true, mastery: projectMastery)
            }
        } else if names.contains("project-mastery") {
            let options = ChallengeMedal.allCases
            let index = options.firstIndex(of: projectMastery) ?? 0
            projectMastery = options[(index + 1) % options.count]; showFestivalProject(area: projectArea)

        }
        return true
    }
}

private extension FestivalScene {
    func updateRoadMomentMotion(in route: SKNode) {
        let quiet = FestivalStyle.quiet
        for site in route.children where site.name?.hasPrefix("project-site-") == true || site.name == "journey-landmark" {
            site.isPaused = site.isHidden || quiet
        }
        if let scenery = route.childNode(withName: "journey-scenery") {
            for segment in scenery.children {
                for visitor in segment.children where visitor.name == "journey-visitor" {
                    visitor.isPaused = visitor.isHidden || quiet
                }
            }
        }
    }

    func addRoadActivity(_ moment: FestivalRoadMoment, ready: Bool, to site: SKNode) {
        let group = SKNode(); group.name = "journey-activity-\(String(describing: moment.activity))"
        group.zPosition = 2; site.addChild(group)
        let humans = Companion.all.filter { $0.kind == .human }
        let animals = Companion.all.filter { $0.kind == .animal }
        let cast = [humans[(moment.project.area + moment.step) % humans.count],
                    animals[(moment.project.area * 2 + moment.step) % animals.count]]
        for (index, friend) in cast.prefix(ready ? 2 : 1).enumerated() {
            let x: CGFloat = index == 0 ? -27 : 26
            let shadow = SKShapeNode(ellipseOf: CGSize(width: 27, height: 7))
            shadow.position = CGPoint(x: x, y: 6); shadow.fillColor = FestivalStyle.shadow
            shadow.strokeColor = .clear; group.addChild(shadow)
            let actor = SKSpriteNode(texture: companionTexture(friend, frame: 0), size: CGSize(width: 48, height: 48))
            actor.name = "journey-scene-friend"
            actor.position = CGPoint(x: x, y: 30)
            actor.xScale = index == 0 ? 1 : -1; group.addChild(actor)
            // The scene root pauses offscreen and in Reduce Motion/Low Power mode.
            let breathe = SKAction.sequence([.scaleY(to: 1.015, duration: 2), .scaleY(to: 1, duration: 2)])
            actor.run(.sequence([.wait(forDuration: Double(moment.step + index) * 0.7), .repeatForever(breathe)]), withKey: "road-idle")
        }
        func shape(_ size: CGSize, at point: CGPoint, color: UIColor) -> SKShapeNode {
            let node = SKShapeNode(rectOf: size, cornerRadius: 3)
            node.position = point; node.fillColor = color; node.strokeColor = FestivalStyle.cream
            node.lineWidth = 1; group.addChild(node); return node
        }
        switch moment.activity {
        case .snacks:
            let table = shape(CGSize(width: 32, height: 6), at: CGPoint(x: 0, y: 24), color: .brown)
            FestivalStyle.finish(table, as: .wood)
            _ = shape(CGSize(width: 5, height: 17), at: CGPoint(x: 0, y: 14), color: .brown)
            for x in [CGFloat(-8), 7] {
                _ = shape(CGSize(width: 9, height: 9), at: CGPoint(x: x, y: 32), color: x < 0 ? FestivalStyle.coral : .systemTeal)
            }
        case .drums:
            _ = shape(CGSize(width: 25, height: 19), at: CGPoint(x: 0, y: 23), color: FestivalStyle.coral)
            let top = SKShapeNode(ellipseOf: CGSize(width: 27, height: 10))
            top.position.y = 33; top.fillColor = FestivalStyle.cream; top.strokeColor = .brown; group.addChild(top)
            for direction in [CGFloat(-1), 1] {
                let pivot = SKNode(); pivot.position = CGPoint(x: direction * 11, y: 36); pivot.zRotation = direction * 0.6
                group.addChild(pivot)
                let stick = SKShapeNode(rectOf: CGSize(width: 3, height: 16), cornerRadius: 1)
                stick.position.y = 7; stick.fillColor = FestivalStyle.brass; stick.strokeColor = .clear; pivot.addChild(stick)
                let beat = SKAction.sequence([.rotate(byAngle: direction * 0.4, duration: 0.25),
                                              .rotate(byAngle: -direction * 0.4, duration: 0.25), .wait(forDuration: 1.6)])
                pivot.run(.sequence([.wait(forDuration: direction < 0 ? 0 : 0.25), .repeatForever(beat)]))
            }
        case .kites:
            let string = CGMutablePath(); string.move(to: CGPoint(x: 0, y: 18))
            string.addQuadCurve(to: CGPoint(x: 10, y: 57), control: CGPoint(x: -5, y: 39))
            let line = SKShapeNode(path: string); line.strokeColor = FestivalStyle.cream; line.lineWidth = 1; group.addChild(line)
            let outline = CGMutablePath(); outline.move(to: CGPoint(x: 0, y: 15))
            outline.addLine(to: CGPoint(x: 11, y: 0)); outline.addLine(to: CGPoint(x: 0, y: -15))
            outline.addLine(to: CGPoint(x: -11, y: 0)); outline.closeSubpath()
            let kite = SKShapeNode(path: outline); kite.position = CGPoint(x: 10, y: 67)
            kite.fillColor = .systemTeal; kite.strokeColor = FestivalStyle.cream; kite.lineWidth = 2; group.addChild(kite)
            let sway = SKAction.sequence([.rotate(toAngle: 0.12, duration: 1.8), .rotate(toAngle: -0.12, duration: 1.8)])
            sway.timingMode = .easeInEaseOut; kite.run(.repeatForever(sway))
        case .greeting:
            let fan = questIcon("fan.fill", size: 23, color: ready ? .systemYellow : FestivalStyle.cream)
            fan.position = CGPoint(x: -4, y: 42); group.addChild(fan)
            let wave = SKAction.sequence([.rotate(toAngle: 0.25, duration: 0.45), .rotate(toAngle: -0.2, duration: 0.45),
                                         .rotate(toAngle: 0, duration: 0.3), .wait(forDuration: 3)])
            fan.run(.repeatForever(wave))
        }
    }

    func addRoadLandmark(_ moment: FestivalRoadMoment, ready: Bool, to route: SKNode) {
        let root = SKNode(); root.name = "journey-landmark"; root.zPosition = -1
        root.userData = ["momentLevel": moment.level] as NSMutableDictionary
        root.position.y = moment.landmarkHeight; route.addChild(root)
        func road(_ localY: CGFloat) -> CGFloat { FestivalMapLayout.roadX(at: root.position.y + localY) }
        func rail(_ direction: CGFloat, color: UIColor) {
            let path = CGMutablePath()
            for row in stride(from: CGFloat(-14), through: 14, by: 2) {
                let point = CGPoint(x: road(row) + direction * 76, y: row)
                if row == -14 { path.move(to: point) } else { path.addLine(to: point) }
            }
            let edge = SKShapeNode(path: path); edge.strokeColor = color; edge.lineWidth = 4
            edge.lineCap = .round; root.addChild(edge)
            for y in [CGFloat(-12), 0, 12] {
                let post = SKShapeNode(rectOf: CGSize(width: 6, height: 8), cornerRadius: 2)
                post.position = CGPoint(x: road(y) + direction * 76, y: y)
                post.fillColor = color; post.strokeColor = FestivalStyle.cream; root.addChild(post)
            }
        }
        switch moment.landmark {
        case .plaza:
            // A small gathering spot sits beside the street, never over a level button.
            root.position = moment.position; root.zPosition = 0
            let paving = SKShapeNode(ellipseOf: CGSize(width: 116, height: 46))
            paving.position.y = 10; paving.fillColor = UIColor(red: 0.83, green: 0.73, blue: 0.55, alpha: 0.9)
            paving.strokeColor = FestivalStyle.brass.withAlphaComponent(0.6); paving.lineWidth = 1; root.addChild(paving)
        case .bridge:
            // A small inlet makes the crossing purposeful instead of a deck on grass.
            let water = SKShapeNode(ellipseOf: CGSize(width: 216, height: 24))
            water.name = "journey-bridge-water"
            water.position.x = road(0)
            water.fillColor = UIColor(red: 0.34, green: 0.65, blue: 0.70, alpha: 1)
            water.strokeColor = FestivalStyle.cream.withAlphaComponent(0.5); water.lineWidth = 1
            root.addChild(water)
            for direction in [CGFloat(-1), 1] {
                let ripple = SKShapeNode(ellipseOf: CGSize(width: 15, height: 4))
                ripple.position = CGPoint(x: road(0) + direction * 94, y: 0)
                ripple.strokeColor = FestivalStyle.cream.withAlphaComponent(0.45)
                ripple.lineWidth = 1; root.addChild(ripple)
            }
            // Fit the deck and rails to the same world-space curve as the painted road.
            let deck = CGMutablePath()
            for (index, y) in stride(from: CGFloat(-14), through: 14, by: 2).enumerated() {
                let point = CGPoint(x: road(y) - 70, y: y)
                if index == 0 { deck.move(to: point) } else { deck.addLine(to: point) }
            }
            for y in stride(from: CGFloat(14), through: -14, by: -2) { deck.addLine(to: CGPoint(x: road(y) + 70, y: y)) }
            deck.closeSubpath()
            let wood = SKShapeNode(path: deck); wood.fillColor = UIColor(red: 0.72, green: 0.49, blue: 0.28, alpha: 1)
            wood.strokeColor = FestivalStyle.brass; FestivalStyle.finish(wood, as: .wood); root.addChild(wood)
            for y in stride(from: CGFloat(-8), through: 8, by: 8) {
                let path = CGMutablePath(); path.move(to: CGPoint(x: road(y) - 69, y: y))
                path.addLine(to: CGPoint(x: road(y) + 69, y: y))
                let plank = SKShapeNode(path: path); plank.strokeColor = FestivalStyle.cream.withAlphaComponent(0.35)
                plank.lineWidth = 1; root.addChild(plank)
            }
            rail(-1, color: .brown); rail(1, color: .brown)
        case .lanternArch:
            let center = road(0)
            for direction in [CGFloat(-1), 1] {
                let post = SKShapeNode(rectOf: CGSize(width: 6, height: 30), cornerRadius: 2)
                post.position = CGPoint(x: center + direction * 78, y: 0)
                post.fillColor = .brown; FestivalStyle.finish(post, as: .wood); root.addChild(post)
            }
            let beam = SKShapeNode(rectOf: CGSize(width: 170, height: 6), cornerRadius: 3)
            beam.position = CGPoint(x: center, y: 12); beam.fillColor = .brown
            FestivalStyle.finish(beam, as: .wood); root.addChild(beam)
            for dx in [CGFloat(-54), 0, 54] {
                let glow = SKShapeNode(circleOfRadius: 8)
                glow.position = CGPoint(x: center + dx, y: 0); glow.fillColor = .systemYellow.withAlphaComponent(ready ? 0.22 : 0)
                glow.strokeColor = .clear; root.addChild(glow)
                let lantern = questIcon("lightbulb.fill", size: 16, color: ready ? .systemYellow : FestivalStyle.cream)
                lantern.position = glow.position; root.addChild(lantern)
            }
        }
    }
}
