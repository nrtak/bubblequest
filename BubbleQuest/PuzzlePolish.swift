import Foundation

extension SpecialBubble {
    var compactPreviewHint: String {
        switch self {
        case .lantern: return "Match striped lanterns to clear a row."
        case .riverPearl: return "Match river pearls for one extra shot."
        case .blossomSpark: return "Match blossom sparks to pop neighbors."
        }
    }
    var previewHint: String {
        switch self {
        case .lantern: return "Match a striped lantern to clear its row."
        case .riverPearl: return "Match a river pearl to return one shot."
        case .blossomSpark: return "Match a blossom spark to pop nearby bubbles."
        }
    }
}

extension GameLevel {
    var residentMilestone: Int? {
        let stop = index % LevelCatalog.levelsPerArea + 1
        return [5, 10, LevelCatalog.levelsPerArea].contains(stop) ? stop : nil
    }

    static func woodHint(canUseBomb: Bool) -> String {
        canUseBomb ? "Pop the bubbles holding up wooden blocks or use a Bomb." : "Pop the bubbles holding up wooden blocks to drop them."
    }

    func objectiveHelp(board: BubbleBoard, goal: PuzzleGoal, event: FestivalEvent? = nil, theme: FestivalMission? = nil, canUseBomb: Bool = true) -> String {
        let mission = theme ?? event.map { FestivalMission(event: $0, level: index) }
        var parts = [mission?.instruction ?? goal.kind.instruction]
        if goal.kind != .clear {
            let noun = mission?.targetNoun(count: goal.total) ?? goal.kind.targetNoun(count: goal.total)
            parts.append("\(goal.remaining.count) of \(goal.total) \(noun) left.")
        }
        // Authored event instructions already explain their ice rings.
        if event == nil && !board.armor.isEmpty { parts.append("Ice rings need two matches.") }
        if !board.blockers.isEmpty { parts.append(Self.woodHint(canUseBomb: canUseBomb)) }
        parts.append("After your first shot, the overhead press pushes the bubbles down over time and every few shots. If the cluster crosses the red line, the level ends. Opening a menu pauses the press.")
        parts.append("Bank-shot matches earn 50 extra points.")
        return parts.joined(separator: " ")
    }

    func retryHint(board: BubbleBoard, goal: PuzzleGoal, consecutiveLosses: Int, canUseBomb: Bool = true) -> String? {
        guard consecutiveLosses >= 2 else { return nil }
        if !board.armor.isEmpty { return "Ice rings need two matches. Try clearing the bubbles supporting them." }
        if !board.blockers.isEmpty { return Self.woodHint(canUseBomb: canUseBomb) }
        switch goal.kind {
        case .lanterns, .charms:
            return "Look for the corner badges. Match those bubbles or clear their supports to free the objects."
        case .ceiling:
            return "Open one route upward. You only need the marked targets, not every bubble."
        case .clear:
            return isBankRoute ? "Bounce off a wall to reach behind the lower bubbles." : "Try dropping a branch by matching the bubbles that hold it up."
        }
    }
}

struct CourtyardPlaySummary {
    let runs: Int
    let wins: Int
    let savedShots: Int
    let boosters: Int
    let playedLevels: Int

    init(results: [LevelPlayResults]) {
        runs = results.reduce(0) { $0 + $1.completedRuns }
        wins = results.reduce(0) { $0 + $1.wins }
        savedShots = results.reduce(0) { $0 + $1.shotsSavedOnWins }
        boosters = results.reduce(0) { $0 + $1.boosterShots }
        playedLevels = results.filter { $0.completedRuns > 0 }.count
    }
    var winPercent: Int { runs == 0 ? 0 : wins * 100 / runs }
    var averageSaved: Int { wins == 0 ? 0 : savedShots / wins }
    var boostersPerRun: Double { runs == 0 ? 0 : Double(boosters) / Double(runs) }
}

/// Soften frequent cues while leaving celebration cues a little stronger.
enum FestivalSoundMix {
    static func effectVolume(name: String, requested: Float) -> Float {
        guard requested.isFinite else { return 0 }
        let gain: Float = ["victory", "milestone"].contains(name) ? 0.9 : 0.75
        return min(1, max(0, requested)) * gain
    }
}

enum PuzzleRating {
    static let maximumStars = 5
    static func minimumSaved(for stars: Int, budget: Int) -> Int {
        let budget = max(1, budget)
        switch stars {
        case 5: return max(1, budget / 2)
        case 4: return max(1, budget * 3 / 8)
        case 3: return max(1, budget / 4)
        case 2: return max(1, budget / 8)
        default: return 0
        }
    }
    static func fiveStarHint(budget: Int) -> String {
        "Save \(minimumSaved(for: 5, budget: budget)) shots for 5 stars."
    }
    static func stars(shotsRemaining: Int, budget: Int) -> Int {
        let budget = max(1, budget)
        if shotsRemaining >= minimumSaved(for: 5, budget: budget) { return 5 }
        if shotsRemaining >= minimumSaved(for: 4, budget: budget) { return 4 }
        if shotsRemaining >= minimumSaved(for: 3, budget: budget) { return 3 }
        if shotsRemaining >= minimumSaved(for: 2, budget: budget) { return 2 }
        return 1
    }
}

/// Counts active puzzle time only; movement waits until a shot or aiming gesture settles.
struct TimedCeilingPressure {
    var elapsed: Double = 0
    var drops: Int = 0

    mutating func advance(by seconds: Double, level: GameLevel, canDescend: Bool, balanceVersion: Int = GameLevel.balanceVersion) -> Bool {
        // Ignore a clock jump after suspension, rather than catching up missed drops.
        guard seconds.isFinite, seconds >= 0, seconds <= 1 else { return false }
        let interval = level.timedCeilingInterval(balanceVersion: balanceVersion)
        elapsed = min(interval, elapsed + seconds)
        guard canDescend, elapsed >= interval, drops < 999 else { return false }
        elapsed = 0; drops += 1
        return true
    }
}

extension GameLevel {
    var timedCeilingInterval: Double { timedCeilingInterval(balanceVersion: GameLevel.balanceVersion) }
    func timedCeilingInterval(balanceVersion: Int) -> Double {
        if index < 3 { return 45 }
        return balanceVersion < 5 ? max(16, 36 - Double(index) / 12) : max(16, 30 - Double(index) / 4)
    }
    var timedCeilingStep: Double { max(12, min(24, ceilingStep * 0.6)) }
}
