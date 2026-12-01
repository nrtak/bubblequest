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
    var rewardSymbol: String { id == "toy" ? "star.fill" : "gift.fill" }
    var rewardSummary: String {
        if id == "toy" { return "Star pin + free spin" }
        return Companion.all.contains(where: { $0.unlockQuest == id }) ? "Friend + decor + spin" : "Decoration + free spin"
    }
    var objectiveSummary: String {
        switch id {
        case "parcels": return "Find parcel tags in three market puzzles."
        case "toy": return "Help Hana recover a missing toy in three market puzzles."
        case "pinwheels": return "Win three courtyard puzzles using wall bounces and bubble drops."
        case "lanterns": return "Recover charms in three lantern street puzzles."
        case "picnic": return "Win three riverside puzzles and make a bubble drop."
        default: return "Win three fireworks puzzles, clearing blue, coral, then gold."
        }
    }
    func conversation(step: Int) -> String {
        guard step > 0 else { return invitation }
        switch id {
        case "lanterns": return step == 1 ? "The blossom charm is back! Let's look for the river charm next." : "Only the star charm is missing now. Then we can light the whole display!"
        case "parcels": return step == 1 ? "I've tied that tag to its parcel. Let's check by the next stall." : "Just one parcel left. Its owner will be so pleased!"
        case "pinwheels": return step == 1 ? "That clever bounce gave us our first pinwheel. Let's send a group tumbling!" : "The garden is coming together. One more clever bounce will finish it."
        case "picnic": return step == 1 ? "The cloth is ready by the river. Can you help bring down our basket?" : "Our basket is packed. Let's gather the last surprise for our friends."
        case "sparks": return step == 1 ? "Those blue sparks are lovely. Let's add a little coral glow." : "A touch of gold will make our rehearsal shine!"
        default: return step == 1 ? "The first clue leads past my stall. Let's follow it!" : "A scrap of ribbon! The missing toy must be close."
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
                      invitation: "Some parcel tags blew into the market! Will you help me gather them?",
                      steps: ["Find the first parcel tag", "Find the next parcel tag", "Bring home the final tag"],
                      goals: [.clear, .clear, .clear], thanks: "Every parcel has a home again! Your stall bunting is ready."),
        FestivalQuest(id: "pinwheels", title: "Ren's pinwheel garden", area: 1, symbol: "sun.max.fill",
                      invitation: "Let's bring some color back to the courtyard's pinwheel garden.",
                      steps: ["Win with a wall bounce", "Win with a bubble drop", "Win another wall-bounce puzzle"],
                      goals: [.bounce, .drop, .bounce], thanks: "Look at our garden spin! Choose its new colors."),
        FestivalQuest(id: "lanterns", title: "Aki's lantern display", area: 2, symbol: "lightbulb.fill",
                      invitation: "Three paper charms are missing from my display. Let's find them together.",
                      steps: ["Recover the blossom charm", "Recover the river charm", "Recover the star charm"],
                      goals: [.clear, .clear, .clear], thanks: "My display is glowing again. Choose your favorite lantern color!"),
        FestivalQuest(id: "picnic", title: "Sora's riverside picnic", area: 3, symbol: "basket.fill",
                      invitation: "A picnic is even better with friends. Can you help gather our supplies?",
                      steps: ["Find the picnic cloth", "Gather the picnic basket", "Bring the buddies together"],
                      goals: [.clear, .drop, .clear], thanks: "The picnic is ready! Everyone saved you a lovely spot by the river."),
        FestivalQuest(id: "sparks", title: "Yui's fireworks rehearsal", area: 4, symbol: "sparkles",
                      invitation: "Let's gather three colors for a little fireworks rehearsal.",
                      steps: ["Win after clearing blue sparks", "Win after clearing coral sparks", "Win after clearing golden sparks"],
                      goals: [.color(2), .color(0), .color(1)], thanks: "What beautiful colors! Pick the glow for our finale."),
        FestivalQuest(id: "toy", title: "Hana's missing toy", area: 0, symbol: "tennisball.fill",
                      invitation: "A little toy went missing along the market path. Can you help me follow the clues?",
                      steps: ["Find the first clue", "Follow the next clue", "Recover the missing toy"],
                      goals: [.clear, .clear, .clear], thanks: "You found it! Please take this lucky star pin as a thank-you." )
    ]
}

struct QuestPlay: Codable {
    var bounces = 0
    var dropped = 0
    var colors: Set<Int> = []
    var collected: Set<String> = []
}

enum FestivalPrize: String, Codable, CaseIterable {
    case rainbow, bomb, blossomPin, starPin, riverPin, lanternColors
    var title: String {
        switch self {
        case .rainbow: return "Extra Rainbow"
        case .bomb: return "Extra Bomb"
        case .blossomPin: return "Blossom Pin"
        case .starPin: return "Star Pin"
        case .riverPin: return "River Pin"
        case .lanternColors: return "Festival Bunting"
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
    func synchronize(completedLevels: Int) { state.completedLevels = max(state.completedLevels, completedLevels); save() }
    var availableSpins: Int { max(0, state.completedLevels / 5 + FestivalQuest.all.filter(completed).count - state.spentSpins) }
    var rainbowGifts: Int { state.rainbowGifts }
    var bombGifts: Int { state.bombGifts }
    var equippedPin: FestivalPrize? { state.equippedPin }
    var lastPrize: FestivalPrize? { state.lastPrize }
    // Draw converts owned keepsakes into a 50/50 booster reward. Show those
    // same effective odds on the wheel instead of six equal-looking sectors.
    var wheelPrizes: [FestivalPrize] { FestivalPrize.allCases.filter { wheelWeight($0) > 0 } }
    func wheelWeight(_ prize: FestivalPrize) -> Double {
        let owned = FestivalPrize.allCases.filter { $0 != .rainbow && $0 != .bomb && state.pins.contains($0) }.count
        if prize == .rainbow || prize == .bomb { return 4 + Double(owned) * 0.25 }
        return state.pins.contains(prize) ? 0 : 0.5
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

    func nextLevel(_ quest: FestivalQuest, unlockedLevel: Int, savedLevel: Int? = nil) -> Int? {
        guard available(quest, unlockedLevel: unlockedLevel), !completed(quest) else { return nil }
        let used = state.wins[quest.id] ?? []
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
        guard pin == nil || state.pins.contains(pin!) else { return }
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
            let qualifies: Bool
            switch goal {
            case .clear: qualifies = play.collected.contains(quest.id)
            case .bounce: qualifies = play.bounces > 0
            case .drop: qualifies = play.dropped > 0
            case .color(let color): qualifies = play.colors.contains(color)
            }
            guard qualifies else { continue }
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
        if state.pins.contains(prize) { prize = Bool.random(using: &random) ? .rainbow : .bomb }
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
