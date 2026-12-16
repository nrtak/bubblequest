import Foundation

/// Authored finales change the board and its interactions, not the shot physics.
enum FestivalEvent: String, CaseIterable {
    case market, parade, lanternWalk, picnic, fireworks

    static func forLevel(_ index: Int) -> FestivalEvent? {
        guard index >= 0, (index + 1).isMultiple(of: 20) else { return nil }
        switch index / 20 {
        case 0: return .market
        case 1, 7, 9: return .parade
        case 2, 8: return .lanternWalk
        case 3, 5, 6: return .picnic
        case 4, 10: return .fireworks
        default: return nil
        }
    }
    var rows: [String] {
        switch self {
        case .market: return ["00112233", "0012233", "11223300", "00.11.2", ".001133."]
        case .parade: return ["00112233", "001.233", ".01..23.", "01...23", "00....33", ".0...3."]
        case .lanternWalk: return ["00112233", "2233001", "11002233", "00.11.2", "011.233.", ".11.33."]
        case .picnic: return ["00112233", "00...33", ".01..23.", "01...23", "001..233", "011.233", ".00..33."]
        case .fireworks: return ["00112233", "0012233", "11223300", "22.33.1", "00112233", ".11.33.", "..1..3.."]
        }
    }
    var bubbles: [Cell: Int] {
        var result: [Cell: Int] = [:]
        for (row, line) in rows.enumerated() {
            for (column, token) in line.enumerated() {
                if let color = token.wholeNumberValue { result[Cell(row: row, column: column)] = color }
            }
        }
        return result
    }
    var objective: PuzzleObjective {
        switch self {
        case .market: return .clear
        case .parade: return .ceiling
        case .lanternWalk: return .lanterns
        case .picnic, .fireworks: return .charms
        }
    }
    /// Repeated event families keep their authored routes but start with a distinct palette.
    func startingBubbles(for index: Int) -> [Cell: Int] {
        let original = bubbles
        guard Self.forLevel(index) == self else { return original }
        let palette = Set(original.values).sorted()
        guard !palette.isEmpty else { return original }
        let rotation = stride(from: 19, to: index, by: 20).filter { Self.forLevel($0) == self }.count
        return original.mapValues { color in
            palette[(palette.firstIndex(of: color)! + rotation) % palette.count]
        }
    }
    var goal: PuzzleGoal {
        let cells: [Cell]
        switch self {
        case .market: return PuzzleGoal()
        case .parade: cells = [0, 2, 4, 6].map { Cell(row: 0, column: $0) }
        case .lanternWalk, .fireworks: cells = [0, 2, 5, 7].map { Cell(row: 2, column: $0) }
        case .picnic: cells = [Cell(row: 5, column: 1), Cell(row: 6, column: 1), Cell(row: 5, column: 5), Cell(row: 6, column: 6)]
        }
        return PuzzleGoal(kind: objective, targets: Set(cells))
    }
    var specials: [Cell: SpecialBubble] {
        switch self {
        case .market: return [Cell(row: 2, column: 2): .blossomSpark]
        case .parade: return [:]
        case .lanternWalk: return [Cell(row: 1, column: 2): .lantern, Cell(row: 3, column: 1): .lantern, Cell(row: 3, column: 4): .lantern]
        case .picnic: return [:]
        case .fireworks: return [Cell(row: 6, column: 2): .blossomSpark, Cell(row: 6, column: 5): .blossomSpark,
                                Cell(row: 5, column: 2): .blossomSpark, Cell(row: 5, column: 5): .blossomSpark,
                                Cell(row: 4, column: 3): .blossomSpark, Cell(row: 4, column: 5): .blossomSpark]
        }
    }
    var armor: Set<Cell> {
        switch self {
        case .fireworks, .lanternWalk: return [Cell(row: 1, column: 1), Cell(row: 1, column: 5)]
        case .picnic: return [Cell(row: 1, column: 5)]
        default: return []
        }
    }
    var blockers: Set<Cell> {
        self == .parade ? [Cell(row: 2, column: 2), Cell(row: 2, column: 5)] : []
    }
    var shotBudget: Int {
        switch self {
        case .market: return 14
        case .parade, .picnic: return 12
        case .lanternWalk, .fireworks: return 14
        }
    }
    var mission: String {
        switch self {
        case .market: return "Open the market"
        case .parade: return "Reach the parade flags"
        case .lanternWalk: return "Light the lantern walk"
        case .picnic: return "Bring down the picnic baskets"
        case .fireworks: return "Launch the festival fireworks"
        }
    }
    var retryTip: String {
        switch self {
        case .market: return "Match a blossom spark to clear a larger group."
        case .parade: return "Bounce around the wooden gates to reach the flags."
        case .lanternWalk: return "Match a striped lantern to clear its row."
        case .picnic: return "Pop the bubbles holding the baskets up."
        case .fireworks: return "Match sparkling bubbles to set off a chain."
        }
    }
    var instruction: String {
        switch self {
        case .market: return "Clear every bubble to open the market. Match the blossom spark to start a bigger pop."
        case .parade: return "Free all four flags. Wooden gates cannot be matched. Clear their supports or bounce around them. Other bubbles can stay."
        case .lanternWalk: return "Free all four marked lanterns. Match a striped lantern to clear its row and set off the next lantern. Ice rings need two matches."
        case .picnic: return "Free all four marked baskets. Pop the narrow supports to bring a whole picnic branch down. Matching a basket also frees it. The ice anchor needs two matches."
        case .fireworks: return "Free all four marked fireworks. Match the sparkling bubbles to set off neighboring sparks in a chain. Ice rings need two matches."
        }
    }
    var targetSymbol: String {
        switch self {
        case .market: return "basket.fill"
        case .parade: return "flag.fill"
        case .lanternWalk: return "lightbulb.fill"
        case .picnic: return "basket.fill"
        case .fireworks: return "sparkles"
        }
    }
    func targetNoun(count: Int) -> String {
        let singular: String
        switch self {
        case .market: singular = "bubble"
        case .parade: singular = "flag"
        case .lanternWalk: singular = "lantern"
        case .picnic: singular = "basket"
        case .fireworks: singular = "firework"
        }
        return singular + (count == 1 ? "" : "s")
    }
    func progressText(goal: PuzzleGoal, bubblesLeft: Int) -> String {
        if objective == .clear { return "\(mission) • \(bubblesLeft) \(targetNoun(count: bubblesLeft)) left" }
        return "\(mission) \(goal.total - goal.remaining.count)/\(goal.total)"
    }
    func completionSummary(bubblesLeft: Int) -> String {
        let title: String
        switch self {
        case .market: return "Every bubble cleared. The market is ready!"
        case .parade: title = "All four parade flags freed!"
        case .lanternWalk: title = "All four lanterns are glowing!"
        case .picnic: title = "All four picnic baskets are ready!"
        case .fireworks: title = "All four fireworks are ready for the show!"
        }
        return title + (bubblesLeft > 0 ? "\nOther bubbles didn't need clearing." : "")
    }
}

/// A destination can reuse a puzzle layout without inheriting another town's story.
/// Keep this separate from FestivalEvent so checkpoint targets and colors never change.
struct FestivalMission {
    let objective: PuzzleObjective
    let mission: String
    let hudTitle: String
    let targetSymbol: String
    let retryTip: String
    let instruction: String
    private let noun: String
    private let payoff: String
    private let classic: FestivalEvent?

    init(event: FestivalEvent, level: Int) {
        objective = event.objective
        let local: (noun: String, symbol: String, title: String, payoff: String)?
        switch level / LevelCatalog.levelsPerArea {
        case 5: local = ("boat", "sailboat.fill", "Launch the boats", "The boats are sailing downriver!")
        case 6: local = ("teacup", "cup.and.saucer.fill", "Set out the teacups", "Tea is served for our guests!")
        case 7: local = ("kite", "diamond.fill", "Release the kites", "The kites are soaring over the coast!")
        case 8: local = ("lantern", "lightbulb.fill", "Light the lake", "Lanterns are glowing on the lake!")
        case 9: local = ("banner", "flag.fill", "Raise the banners", "The banners point the way to the fair!")
        case 10: local = ("fan", "fanblades.fill", "Open the fans", "The fans are open. Let the Grand Festival begin!")
        default: local = nil
        }
        if let local, FestivalEvent.forLevel(level) == event {
            classic = nil
            mission = local.title
            hudTitle = local.title
            targetSymbol = local.symbol
            noun = local.noun
            payoff = local.payoff
            switch event {
            case .picnic: retryTip = "Pop the supports to drop the \(local.noun)s."
            case .parade: retryTip = "Bounce around the blocks to reach the \(local.noun)s."
            default: retryTip = event.retryTip
            }
            let ice = event.armor.isEmpty ? "" : " Ice rings need two matches."
            instruction = "Free all four marked \(local.noun)s by matching or dropping their bubbles. " + retryTip + ice
        } else {
            classic = event
            mission = event.mission
            targetSymbol = event.targetSymbol
            noun = event.targetNoun(count: 1)
            payoff = event.completionSummary(bubblesLeft: 0)
            instruction = event.instruction
            retryTip = event.retryTip
            switch event {
            case .market: hudTitle = "Open the market"
            case .parade: hudTitle = "Reach the flags"
            case .lanternWalk: hudTitle = "Light the lanterns"
            case .picnic: hudTitle = "Drop the baskets"
            case .fireworks: hudTitle = "Launch fireworks"
            }
        }
    }

    /// The tenth puzzle already has marked ceiling bubbles. Give those same
    /// targets the objects the resident needs at this stage of construction.
    init?(midpoint level: Int, goal: PuzzleGoal) {
        guard level >= 0, level % LevelCatalog.levelsPerArea == 9, goal.kind == .ceiling,
              let project = FestivalProject.forArea(level / LevelCatalog.levelsPerArea) else { return nil }
        classic = nil
        objective = .ceiling
        let item: (String, String)
        switch project.keepsake {
        case .blossom: item = ("parcel", "shippingbox.fill")
        case .pinwheel: item = ("pinwheel", "fanblades.fill")
        case .lantern: item = ("lantern", "lightbulb.fill")
        case .basket: item = ("basket", "basket.fill")
        case .spark: item = ("spark", "sparkles")
        case .boat: item = ("boat", "sailboat.fill")
        case .tea: item = ("teacup", "cup.and.saucer.fill")
        case .kite: item = ("kite", "diamond.fill")
        case .moon: item = ("lantern", "lightbulb.fill")
        case .flag: item = ("banner", "flag.fill")
        case .fan: item = ("fan", "fan.fill")
        }
        noun = item.0
        targetSymbol = item.1
        mission = "Free the \(item.0)s"
        hudTitle = mission
        retryTip = "Open a path to the marked \(item.0)s in the top row."
        instruction = "Match or drop the bubbles with little \(item.0) badges. Other bubbles can stay."
        payoff = "All \(goal.total) \(item.0)s are ready!"
    }

    func targetNoun(count: Int) -> String { noun + (count == 1 ? "" : "s") }

    func progressText(goal: PuzzleGoal, bubblesLeft: Int) -> String {
        if objective == .clear { return "\(mission) • \(bubblesLeft) \(targetNoun(count: bubblesLeft)) left" }
        return "\(mission) \(goal.total - goal.remaining.count)/\(goal.total)"
    }

    func completionSummary(bubblesLeft: Int) -> String {
        classic?.completionSummary(bubblesLeft: bubblesLeft) ?? payoff
    }
}
