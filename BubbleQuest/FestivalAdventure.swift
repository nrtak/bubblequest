import Foundation

struct FestivalQuest {
    enum Goal { case clear, bounce, drop, color(Int) }
    let id: String
    let title: String
    let area: Int
    let symbol: String
    let invitation: String
    let steps: [String]
    let goals: [Goal]
    let thanks: String
    var unlockLevel: Int { id == "parcels" ? 3 : id == "toy" ? 6 : area * LevelCatalog.levelsPerArea }
    var decoration: GardenDecoration? {
        GardenDecoration.allCases.first { $0.questID == id }
    }
    var rewardItem: String {
        let item = decoration?.title ?? "Garden decoration"
        return item + (id == "toy" ? " + Star Pin" : "")
    }
    var rewardSummary: String { rewardItem + " + 1 wheel spin" }

    // The symbol and instruction share the same step as the board marker.
    func instruction(step: Int) -> String {
        guard goals.indices.contains(step) else { return "Quest complete" }
        switch goals[step] {
        case .clear:
            let mark: String
            switch id {
            case "parcels": mark = "tag"
            case "lanterns": mark = ["leaf", "water drop", "star"][step]
            case "picnic": mark = step == 0 ? "square" : "heart"
            case "toy": mark = "ball"
            default: mark = "quest"
            }
            return "Pop or drop the bubble with the small \(mark) badge."
        case .bounce: return "Bounce a bubble off a side wall at least once."
        case .drop: return "Pop supporting bubbles so another bubble falls."
        case .color(let color):
            let name = [0: "pink", 1: "yellow", 2: "blue"][color] ?? "matching"
            return "Pop or drop at least one \(name) bubble."
        }
    }

    func stepSymbol(_ step: Int) -> String {
        guard goals.indices.contains(step) else { return "checkmark" }
        switch goals[step] {
        case .clear: return artifact(step: step)
        case .bounce: return "arrow.turn.up.right"
        case .drop: return "arrow.down"
        case .color: return "circle.fill"
        }
    }

    var objectiveSummary: String {
        switch id {
        case "parcels": return "Find parcel tags in three market puzzles."
        case "toy": return "Help Hana recover a missing toy in three market puzzles."
        case "pinwheels": return "Win three courtyard puzzles using wall bounces and bubble drops."
        case "lanterns": return "Recover charms in three lantern street puzzles."
        case "picnic": return "Win three riverside puzzles and make a bubble drop."
        default: return "Win three fireworks puzzles, clearing blue, pink, then yellow."
        }
    }
    func conversation(step: Int) -> String {
        guard step > 0 else { return invitation }
        switch id {
        case "lanterns": return step == 1 ? "One leaf charm, back where it belongs!" : "Just the star charm to go!"
        case "parcels": return step == 1 ? "That's the first parcel sorted!" : "One last tag, and I can deliver them all."
        case "pinwheels": return step == 1 ? "That bounce set our first pinwheel spinning!" : "One more bounce should do it!"
        case "picnic": return step == 1 ? "The cloth is spread. Time to pack the basket." : "The basket's ready. Let's call our friends!"
        case "sparks": return step == 1 ? "Blue looks great against the night sky!" : "Yellow will make a lovely finale."
        default: return step == 1 ? "The trail leads past my stall!" : "A scrap of ribbon! We must be close."
        }
    }
    func artifact(step: Int) -> String {
        if id == "lanterns" { return ["leaf.fill", "drop.fill", "star.fill"][min(2, step)] }
        if id == "picnic" { return ["square.grid.3x3.fill", "basket.fill", "heart.fill"][min(2, step)] }
        if id == "toy" && step == 2 { return "tennisball.fill" }
        return symbol
    }

    static let all: [FestivalQuest] = [
        FestivalQuest(id: "parcels", title: "Hana's delivery", area: 0, symbol: "tag.fill",
                      invitation: "The wind scattered my parcel tags!",
                      steps: ["Find the first parcel tag", "Find the next parcel tag", "Bring home the final tag"],
                      goals: [.clear, .clear, .clear], thanks: "Every parcel has a home. Thank you!"),
        FestivalQuest(id: "pinwheels", title: "Ren's pinwheel garden", area: 1, symbol: "sun.max.fill",
                      invitation: "Help me get these pinwheels spinning!",
                      steps: ["Win with a wall bounce", "Win with a bubble drop", "Win another wall-bounce puzzle"],
                      goals: [.bounce, .drop, .bounce], thanks: "Look at our garden spin!"),
        FestivalQuest(id: "lanterns", title: "Aki's lantern display", area: 2, symbol: "lightbulb.fill",
                      invitation: "My lanterns are missing three paper charms.",
                      steps: ["Recover the leaf charm", "Recover the river charm", "Recover the star charm"],
                      goals: [.clear, .clear, .clear], thanks: "You brought the glow back!"),
        FestivalQuest(id: "picnic", title: "Sora's riverside picnic", area: 3, symbol: "basket.fill",
                      invitation: "Will you help me pack our picnic?",
                      steps: ["Find the picnic cloth", "Drop a bubble to pack the basket", "Bring the buddies together"],
                      goals: [.clear, .drop, .clear], thanks: "Lunch is ready! Come sit with us."),
        FestivalQuest(id: "sparks", title: "Yui's fireworks rehearsal", area: 4, symbol: "sparkles",
                      invitation: "Let's try three colors for the show!",
                      steps: ["Win after clearing blue sparks", "Win after clearing pink sparks", "Win after clearing yellow sparks"],
                      goals: [.color(2), .color(0), .color(1)], thanks: "That finale lit up the whole sky!"),
        FestivalQuest(id: "toy", title: "Hana's missing toy", area: 0, symbol: "tennisball.fill",
                      invitation: "I lost a toy near the stall. Help me look?",
                      steps: ["Find the first clue", "Follow the next clue", "Recover the missing toy"],
                      goals: [.clear, .clear, .clear], thanks: "You found my missing toy!" )
    ]
}

struct QuestPlay: Codable {
    var bounces = 0
    var dropped = 0
    var colors: Set<Int> = []
    var collected: Set<String> = []

    func satisfies(_ goal: FestivalQuest.Goal, for quest: FestivalQuest) -> Bool {
        switch goal {
        case .clear: return collected.contains(quest.id)
        case .bounce: return bounces > 0
        case .drop: return dropped > 0
        case .color(let color): return colors.contains(color)
        }
    }

    func canPursue(_ goal: FestivalQuest.Goal, for quest: FestivalQuest, on board: BubbleBoard,
                    current: Int, next: Int, shots: Int) -> Bool {
        if satisfies(goal, for: quest) { return true }
        switch goal {
        case .clear: return markers?[quest.id] != nil
        case .color(let color):
            // A queued color absent from the board must first stick, then be removed.
            return board.playableColors.contains(color) || (shots > 1 && (current == color || next == color))
        case .drop:
            // Ceiling bubbles cannot fall. Allow time to attach another bubble, including a pearl refund.
            return shots > 1 || board.specials.values.contains(.riverPearl) ||
                board.bubbles.keys.contains { $0.row > 0 && !board.blockers.contains($0) }
        case .bounce: return true
        }
    }

    // Older checkpoints have no positions. Keep their original placement rule.
    private(set) var markers: [String: Cell]? = nil

    mutating func placeMarkers(for quests: [String], candidates: [Cell]) {
        let active = quests.filter { !collected.contains($0) }
        var available = Set(candidates)
        var placed: [String: Cell] = [:]
        // Reserve existing targets before assigning newly accepted quests.
        for id in active {
            if let cell = markers?[id], available.remove(cell) != nil { placed[id] = cell }
        }
        for id in active where placed[id] == nil {
            guard let cell = candidates.first(where: { available.contains($0) }) else { break }
            placed[id] = cell
            available.remove(cell)
        }
        markers = placed.isEmpty ? nil : placed
    }

    mutating func recordRemoval(matched: Set<Cell>, dropped fallen: Set<Cell>, from board: BubbleBoard) {
        let removed = matched.union(fallen)
        collectMarkers(at: removed)
        // Wood has a backing color in the board model, but is not a colored bubble.
        dropped += fallen.subtracting(board.blockers).count
        colors.formUnion(removed.subtracting(board.blockers).compactMap { board.bubbles[$0] })
    }

    mutating func collectMarkers(at removed: Set<Cell>) {
        guard let placed = markers else { return }
        for (id, cell) in placed where removed.contains(cell) {
            collected.insert(id)
            markers?.removeValue(forKey: id)
        }
    }
}

enum FestivalPrize: String, Codable, CaseIterable {
    case rainbow, bomb, blossomPin, starPin, riverPin, lanternColors

    var category: String {
        switch self {
        case .rainbow, .bomb: return "Level booster"
        case .lanternColors: return "Garden decoration"
        case .blossomPin, .starPin, .riverPin: return "Team pin"
        }
    }

    var title: String {
        switch self {
        case .rainbow: return "Extra Rainbow"
        case .bomb: return "Extra Bomb"
        case .blossomPin: return "Blossom Pin"
        case .starPin: return "Star Pin"
        case .riverPin: return "River Pin"
        case .lanternColors: return GardenDecoration.bunting.title
        }
    }
    var symbol: String {
        switch self {
        case .rainbow: return "rainbow"
        case .bomb: return "burst.fill"
        case .blossomPin: return "leaf.fill"
        case .starPin: return "star.fill"
        case .riverPin: return "drop.fill"
        case .lanternColors: return "flag.fill"
        }
    }
}

final class AdventureProgress {
    private struct State: Codable {
        var mapIntroduced: Bool?
        var accepted: Set<String> = []
        var wins: [String: [Int]] = [:]
        var styles: [String: Int] = [:]
        var completedLevels = 0
        var spentSpins = 0
        var pins: Set<FestivalPrize> = []
        var equippedPin: FestivalPrize?
        var rainbowGifts = 0
        var bombGifts = 0
        var dailyRewards: Set<String>?
        var projectRewards: Set<Int>?
        var pendingQuestRewards: Set<String>?
        var lastPrize: FestivalPrize?
    }
    private let defaults: UserDefaults
    private var state: State
    init(defaults: UserDefaults) {
        self.defaults = defaults
        state = defaults.data(forKey: "festivalAdventure").flatMap { try? JSONDecoder().decode(State.self, from: $0) } ?? State()
    }
    private func save() { if let data = try? JSONEncoder().encode(state) { defaults.set(data, forKey: "festivalAdventure"); defaults.set(Date(), forKey: "lastSaved") } }
    func takeMapIntroduction(unlockedLevel: Int, area: Int) -> FestivalQuest? {
        guard state.mapIntroduced != true,
              let quest = FestivalQuest.all.first(where: { $0.area == area && available($0, unlockedLevel: unlockedLevel) && !accepted($0) }) else { return nil }
        state.mapIntroduced = true
        save()
        return quest
    }
    func accepted(_ quest: FestivalQuest) -> Bool { state.accepted.contains(quest.id) }
    func count(_ quest: FestivalQuest) -> Int { min(quest.steps.count, state.wins[quest.id]?.count ?? 0) }
    func completed(_ quest: FestivalQuest) -> Bool { count(quest) == quest.steps.count }
    func activeStep(_ quest: FestivalQuest, level: Int) -> FestivalQuest.Goal? {
        guard LevelCatalog.levels.indices.contains(level), quest.area == level / LevelCatalog.levelsPerArea,
              accepted(quest), !completed(quest), state.wins[quest.id]?.contains(level) != true else { return nil }
        return quest.goals[count(quest)]
    }
    func hasPendingReward(_ quest: FestivalQuest) -> Bool {
        state.pendingQuestRewards?.contains(quest.id) == true
    }
    func acknowledgeReward(_ quest: FestivalQuest) {
        guard hasPendingReward(quest) else { return }
        state.pendingQuestRewards?.remove(quest.id)
        save()
    }
    func available(_ quest: FestivalQuest, unlockedLevel: Int) -> Bool {
        accepted(quest) || unlockedLevel >= quest.unlockLevel
    }
    func accept(_ quest: FestivalQuest, unlockedLevel: Int) {
        guard available(quest, unlockedLevel: unlockedLevel) else { return }
        state.accepted.insert(quest.id); save()
    }
    func synchronize(completedLevels: Int) {
        guard completedLevels > state.completedLevels else { return }
        state.completedLevels = completedLevels
        save()
    }
    private static let levelsPerSpin = 5
    var availableSpins: Int {
        max(0, state.completedLevels / Self.levelsPerSpin + FestivalQuest.all.filter(completed).count - state.spentSpins)
    }

    var nextSpinHint: String {
        let remaining = Self.levelsPerSpin - state.completedLevels % Self.levelsPerSpin
        if state.completedLevels + remaining <= LevelCatalog.levels.count {
            let levels = remaining == 1 ? "1 new level" : "\(remaining) new levels"
            return "Clear \(levels) for a spin"
        }
        return FestivalQuest.all.allSatisfy(completed) ? "All spins earned" : "Finish a side quest for a spin"
    }

    var rainbowGifts: Int { state.rainbowGifts }
    var bombGifts: Int { state.bombGifts }
    var equippedPin: FestivalPrize? { state.equippedPin }
    var lastPrize: FestivalPrize? { state.lastPrize }
    // Draw converts owned keepsakes into a 50/50 booster reward. Show those
    // same effective odds on the wheel instead of six equal-looking sectors.
    private func ownsCosmetic(_ prize: FestivalPrize) -> Bool {
        if prize == .rainbow || prize == .bomb { return false }
        if state.pins.contains(prize) { return true }
        // Hana's delivery awards the same bunting as the wheel.
        if prize == .lanternColors, let delivery = FestivalQuest.all.first(where: { $0.id == GardenDecoration.bunting.questID }) {
            return completed(delivery)
        }
        return false
    }
    var wheelPrizes: [FestivalPrize] { FestivalPrize.allCases.filter { wheelWeight($0) > 0 } }
    func wheelWeight(_ prize: FestivalPrize) -> Double {
        let owned = FestivalPrize.allCases.filter { ownsCosmetic($0) }.count
        if prize == .rainbow || prize == .bomb { return 4 + Double(owned) * 0.25 }
        return ownsCosmetic(prize) ? 0 : 0.5
    }
    func wheelSector(for prize: FestivalPrize) -> Range<Double> {
        let total = FestivalPrize.allCases.reduce(0.0) { $0 + wheelWeight($1) }
        var preceding = 0.0
        for value in FestivalPrize.allCases {
            if value == prize { break }
            preceding += wheelWeight(value)
        }
        return (preceding / total * 2 * .pi)..<((preceding + wheelWeight(prize)) / total * 2 * .pi)
    }

    // Preview and play use the same placement rules. The preview may include a
    // quest that the player has not yet accepted and works on a copy of the save.
    func placeQuestMarkers(level: Int, board: BubbleBoard, goal: PuzzleGoal,
                           play: inout QuestPlay, including proposed: FestivalQuest? = nil) -> [FestivalQuest] {
        let quests = FestivalQuest.all.filter { quest in
            guard !play.collected.contains(quest.id) else { return false }
            if quest.id == proposed?.id, !completed(quest) {
                if case .clear = quest.goals[count(quest)] { return true }
                return false
            }
            if case .clear? = activeStep(quest, level: level) { return true }
            return false
        }
        let cells = board.bubbles.keys.filter {
            board.specials[$0] == nil && !board.blockers.contains($0) && !goal.remaining.contains($0)
        }.sorted { $0.row == $1.row ? $0.column < $1.column : $0.row > $1.row }
        play.placeMarkers(for: quests.map(\.id), candidates: cells)
        return quests
    }

    func nextLevel(_ quest: FestivalQuest, unlockedLevel: Int, saved: GameCheckpoint?) -> Int? {
        guard let saved, saved.challenge != true else { return nextLevel(quest, unlockedLevel: unlockedLevel) }
        let preferred = nextLevel(quest, unlockedLevel: unlockedLevel, savedLevel: saved.level)
        guard preferred == saved.level, let board = saved.board else { return preferred }
        let step = quest.goals[count(quest)]
        var preview = saved.play
        if case .clear = step {
            _ = placeQuestMarkers(level: saved.level, board: board, goal: saved.goal ?? PuzzleGoal(),
                                  play: &preview, including: quest)
        }
        if preview.canPursue(step, for: quest, on: board, current: saved.currentColor, next: saved.nextColor, shots: saved.shots) {
            return preferred
        }
        return nextLevel(quest, unlockedLevel: unlockedLevel, excluding: saved.level)
    }

    func nextLevel(_ quest: FestivalQuest, unlockedLevel: Int, savedLevel: Int? = nil, excluding: Int? = nil) -> Int? {
        guard available(quest, unlockedLevel: unlockedLevel), !completed(quest) else { return nil }
        var used = state.wins[quest.id] ?? []
        if let excluding { used.append(excluding) }
        if let savedLevel, LevelCatalog.levels.indices.contains(savedLevel), savedLevel <= unlockedLevel,
           savedLevel / LevelCatalog.levelsPerArea == quest.area, !used.contains(savedLevel) { return savedLevel }
        if unlockedLevel / LevelCatalog.levelsPerArea == quest.area && !used.contains(unlockedLevel) { return unlockedLevel }
        return (quest.area * LevelCatalog.levelsPerArea..<quest.area * LevelCatalog.levelsPerArea + LevelCatalog.levelsPerArea).first {
            $0 <= unlockedLevel && !used.contains($0)
        }
    }
    func awardDailyRainbow(day: String) {
        guard !(state.dailyRewards ?? []).contains(day) else { return }
        state.dailyRewards = (state.dailyRewards ?? []).union([day])
        state.rainbowGifts += 1; save()
    }
    func hasProjectReward(_ area: Int) -> Bool { (state.projectRewards ?? []).contains(area) }
    @discardableResult
    func awardProjectReward(area: Int) -> Bool {
        guard FestivalProject.forArea(area) != nil, !hasProjectReward(area) else { return false }
        state.projectRewards = (state.projectRewards ?? []).union([area])
        state.rainbowGifts += 1; state.bombGifts += 1
        save()
        return true
    }
    func consumeGift(_ shot: BubbleShot) {
        if shot == .rainbow { state.rainbowGifts = max(0, state.rainbowGifts - 1) }
        if shot == .bomb { state.bombGifts = max(0, state.bombGifts - 1) }
        save()
    }
    func style(_ quest: FestivalQuest) -> Int { min(2, max(0, state.styles[quest.id] ?? 0)) }
    func chooseStyle(_ value: Int, for quest: FestivalQuest) {
        guard completed(quest), (0..<3).contains(value) else { return }
        state.styles[quest.id] = value; save()
    }
    func equip(_ pin: FestivalPrize?) {
        if let pin, !unlockedPins.contains(pin) { return }
        state.equippedPin = pin; save()
    }
    var unlockedPins: [FestivalPrize] { FestivalPrize.allCases.filter { state.pins.contains($0) && $0 != .lanternColors } }
    @discardableResult
    func recordWin(level: Int, play: QuestPlay, completedLevels: Int) -> [FestivalQuest] {
        guard LevelCatalog.levels.indices.contains(level) else { return [] }
        state.completedLevels = max(state.completedLevels, completedLevels)
        var newlyFinished: [FestivalQuest] = []
        for quest in FestivalQuest.all {
            guard let goal = activeStep(quest, level: level) else { continue }
            let previous = state.wins[quest.id] ?? []
            guard play.satisfies(goal, for: quest) else { continue }
            state.wins[quest.id] = previous + [level]
            if completed(quest) { newlyFinished.append(quest) }
        }
        if newlyFinished.contains(where: { $0.id == "toy" }) { state.pins.insert(.starPin); state.equippedPin = .starPin }
        if !newlyFinished.isEmpty {
            state.pendingQuestRewards = (state.pendingQuestRewards ?? []).union(newlyFinished.map(\.id))
        }
        save(); return newlyFinished
    }
    func draw<R: RandomNumberGenerator>(using random: inout R) -> FestivalPrize? {
        guard availableSpins > 0 else { return nil }
        // Eight equally likely booster tickets and two cosmetic tickets per ten draws.
        let ticket = Int.random(in: 0..<10, using: &random)
        var prize: FestivalPrize = ticket < 4 ? .rainbow : ticket < 8 ? .bomb
            : [FestivalPrize.blossomPin, .starPin, .riverPin, .lanternColors].randomElement(using: &random)!
        if ownsCosmetic(prize) { prize = Bool.random(using: &random) ? .rainbow : .bomb }
        state.spentSpins += 1
        state.lastPrize = prize
        switch prize {
        case .rainbow: state.rainbowGifts += 1
        case .bomb: state.bombGifts += 1
        default: state.pins.insert(prize); if prize != .lanternColors { state.equippedPin = prize }
        }
        save(); return prize
    }
    var hasBunting: Bool { state.pins.contains(.lanternColors) }
}
