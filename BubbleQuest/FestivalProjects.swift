import Foundation
import CoreGraphics

/// Projects use distinct campaign clears, never attempts, replay wins, or daily puzzles.
struct FestivalProject {
    enum DisplayStyle: Equatable { case stall, pinwheels, lanternWalk, picnic, fireworks, kites }
    let area: Int
    let title: String
    let symbol: String
    let finale: String
    let invitation: String
    static let thresholds = [5, 10, 15, 20]
    var levels: Range<Int> {
        let first = area * LevelCatalog.levelsPerArea
        return first..<(first + LevelCatalog.levelsPerArea)
    }
    var finaleLevel: Int { levels.upperBound - 1 }
    /// Each neighborhood keeps its own resident and setting in story scenes.
    var illustrationName: String {
        switch area {
        case 0: return "festival-story-market-v2"
        case 1: return "festival-story-parade-v2"
        case 2: return "festival-story-lantern-v2"
        case 3: return "festival-story-picnic-v2"
        case 4: return "festival-story-fireworks-v2"
        case 5: return "festival-story-river-v2"
        case 6: return "festival-story-tea-v2"
        case 7: return "festival-story-kites-v2"
        case 8: return "festival-story-lake-v2"
        case 9: return "festival-story-hilltop-v2"
        default: return "festival-story-fan-fair-v2"
        }
    }
    // Area order is the saved campaign order. A souvenir is a memory of
    // this project, even when two locations share a celebration animation.
    enum Keepsake: Int, CaseIterable {
        case blossom, pinwheel, lantern, basket, spark, boat, tea, kite, moon, flag, fan

        var title: String {
            switch self {
            case .blossom: return "Blossom charm"
            case .pinwheel: return "Parade pinwheel"
            case .lantern: return "Paper lantern"
            case .basket: return "Picnic basket"
            case .spark: return "Firework brooch"
            case .boat: return "Paper boat"
            case .tea: return "Teacup"
            case .kite: return "Seaside kite"
            case .moon: return "Moonlit lake pendant"
            case .flag: return "Hilltop pennant"
            case .fan: return "Painted fan"
            }
        }

        var memory: String {
            switch self {
            case .blossom: return "Hana tied this charm to her first market basket."
            case .pinwheel: return "Ren saved the first pinwheel from the parade."
            case .lantern: return "Aki lit this lantern to lead everyone home."
            case .basket: return "Sora packed a picnic for the whole riverbank."
            case .spark: return "Yui chose the colors of the final fireworks."
            case .boat: return "The first paper boat to sail past the river stall."
            case .tea: return "A warm cup from opening day in the tea fields."
            case .kite: return "Shota flew this kite above the seaside parade."
            case .moon: return "The lake reflected every light along the shore."
            case .flag: return "This flag flew high above the hilltop gathering."
            case .fan: return "Everyone signed the back at the final fair."
            }
        }
    }

    var keepsake: Keepsake { Keepsake(rawValue: area) ?? .blossom }

    var milestones: [String] {
        switch area {
        case 0: return ["Hana's stall", "market parcels", "stall lights", "market day"]
        case 1: return ["Ren's pavilion", "pinwheels", "Ren's lanterns", "the parade"]
        case 2: return ["Aki's arch", "paper lanterns", "lantern lights", "the lantern walk"]
        case 3: return ["the picnic spot", "the picnic baskets", "the first guests", "Sora's picnic"]
        case 4: return ["Yui's stage", "the rehearsal", "the stage lights", "the fireworks"]
        case 5: return ["the river stall", "the paper boats", "the river lights", "the boat launch"]
        case 6: return ["the tea garden", "the tea service", "the first guests", "the tea party"]
        case 7: return ["Shota's kite stand", "the colorful kites", "the parade lights", "the kite parade"]
        case 8: return ["the lakeside arch", "the shore lanterns", "the lake lights", "the moonlit walk"]
        case 9: return ["the lookout", "the hilltop flags", "the lanterns", "the hilltop gathering"]
        default: return ["the fair stage", "the painted fans", "the stage lights", "the grand fan fair"]
        }
    }

    var milestoneVisitTitle: String? {
        switch area {
        case 0: return "Visit Hana's stall"
        case 1: return "Visit Ren's pavilion"
        case 2: return "Visit Aki's lantern walk"
        case 3: return "Visit Sora's picnic"
        case 4: return "Visit Yui's stage"
        case 5: return "Visit the river stall"
        case 6: return "Visit the tea garden"
        case 7: return "Visit Shota's kite stand"
        case 8: return "Visit the lake"
        case 9: return "Visit the lookout"
        default: return "Visit the fan fair"
        }
    }
    var displayStyle: DisplayStyle {
        switch area {
        case 1: return .pinwheels
        case 2, 8: return .lanternWalk
        case 3, 6: return .picnic
        case 4, 10: return .fireworks
        case 7: return .kites
        default: return .stall
        }
    }
    func story(stage: Int) -> String {
        guard stage > 0 else { return invitation }
        let local: [String]?
        switch area {
        case 5: local = ["Our riverside stall is up!", "The boats are folded and ready to sail.", "The lanterns will guide our little boats.", "There they go! Look at them sail down the river."]
        case 6: local = ["We found a shady spot beside the tea fields.", "The cups are out. Let's put the kettle on.", "Our guests can smell the fresh tea!", "The first pot is ready. Have a cup with us!"]
        case 8: local = ["The lakeside arch is standing.", "We hung the lanterns along the shore.", "Look at all those lights on the water!", "The whole path is glowing under the moon."]
        case 10: local = ["The last stage of our journey is up.", "Everyone painted a fan for the fair.", "The lights are on. It's almost time!", "We did it! Every neighborhood is here to celebrate."]
        default: local = nil
        }
        if let local { return local[min(3, stage - 1)] }
        if area == 9 {
            let lookout = ["Our lookout is ready for its first flags.", "The flags add color high above the town.",
                           "The lanterns are glowing. Our neighbors are nearly here!", "What a view! Our hilltop gathering is ready for everyone."]
            return lookout[min(3, stage - 1)]
        }
        let lines: [String]
        switch displayStyle {
        case .stall:
            lines = ["Our stall is standing! Let's add some color.", "Our parcels are unpacked. Let's light the lanterns.", "The lights are on! Our first visitors are nearly here.", "We're open! Look at everyone you've brought together."]
        case .pinwheels:
            lines = ["The pavilion is ready for its first pinwheels.", "The parade route is full of color.", "The lanterns are glowing. Our neighbors are gathering!", "Here comes our parade! You gave it a wonderful start."]
        case .lanternWalk:
            lines = ["The arch is ready for its first lanterns.", "The lanterns are hung. Let's bring them to life.", "Look at that glow! One last stretch to light.", "The whole walkway is glowing. Our friends can follow it home."]
        case .picnic:
            lines = ["We've found a lovely gathering spot.", "The cloth and baskets are ready.", "Our friends are on their way. Let's finish preparing!", "There's a place for everyone. We saved you a seat!"]
        case .fireworks:
            lines = ["Our festival stage is standing!", "The colors are ready for rehearsal.", "Just a few more preparations before the big show.", "What a show! Everyone helped make this moment happen."]
        case .kites:
            lines = ["Our kite stand is ready for its first colors.", "The kites and ribbons are ready for the coast.", "The lanterns are on. The parade is nearly ready!", "Our kite gathering is ready for the whole neighborhood."]
        }
        return lines[min(3, stage - 1)]
    }
    static let all: [FestivalProject] = [
        FestivalProject(area: 0, title: "Hana's festival stall", symbol: "basket.fill", finale: "Market opening!", invitation: "Let's turn this quiet corner into a welcoming festival stall."),
        FestivalProject(area: 1, title: "The pinwheel pavilion", symbol: "sun.max.fill", finale: "The pinwheel parade!", invitation: "Help fill the courtyard with spinning pinwheels and happy neighbors."),
        FestivalProject(area: 2, title: "The lantern walk", symbol: "lightbulb.fill", finale: "Lantern lighting!", invitation: "Let's make a glowing lantern walk for everyone to enjoy."),
        FestivalProject(area: 3, title: "The riverside picnic", symbol: "basket.fill", finale: "Picnic by the river!", invitation: "Help prepare a riverside gathering for our festival friends."),
        FestivalProject(area: 4, title: "The fireworks stage", symbol: "sparkles", finale: "Opening night!", invitation: "Build a sparkling stage for a night of festival surprises."),
        FestivalProject(area: 5, title: "The river welcome", symbol: "drop.fill", finale: "The river celebration!", invitation: "Let's prepare a cheerful welcome along the river."),
        FestivalProject(area: 6, title: "The tea garden", symbol: "leaf.fill", finale: "Tea garden opening!", invitation: "Help create a cozy gathering place beside the tea fields."),
        FestivalProject(area: 7, title: "Shota's kite parade", symbol: "wind", finale: "Kites over the coast!", invitation: "Let's fill the sea breeze with colorful kites and ribbons."),
        FestivalProject(area: 8, title: "The lakeside lights", symbol: "lightbulb.fill", finale: "Lights on the lake!", invitation: "Help light a lakeside meeting place for our friends."),
        FestivalProject(area: 9, title: "The hilltop festival", symbol: "flag.fill", finale: "The hilltop gathering!", invitation: "Let's turn the hilltop into a colorful festival lookout."),
        FestivalProject(area: 10, title: "The grand fan fair", symbol: "fan.fill", finale: "The grand festival!", invitation: "Bring everyone together for one last joyful festival gathering.")
    ]
    static func forArea(_ area: Int) -> FestivalProject? { all.first { $0.area == area } }

    /// Four small roadside installations mark the preparation milestones.
    func sitePosition(stage: Int) -> CGPoint {
        let level = levels.lowerBound + Self.thresholds[min(3, max(0, stage))] - 1
        let marker = FestivalMapLayout.position(level)
        let y = marker.y - 20
        let road = FestivalMapLayout.roadX(at: y)
        let x = road >= 195 ? max(60, road - 138) : min(330, road + 138)
        return CGPoint(x: x, y: y)
    }
}

struct FestivalProjectStatus {
    let project: FestivalProject
    let cleared: Int
    let medals: Int
    let rewardCollected: Bool
    var stage: Int { FestivalProject.thresholds.filter { cleared >= $0 }.count }
    var complete: Bool { cleared == project.levels.count }
    var nextThreshold: Int { FestivalProject.thresholds.first { $0 > cleared } ?? project.levels.count }
    var hostInvitation: String? {
        guard !complete, nextThreshold - cleared == 1 else { return nil }
        let plans: [String]
        switch project.area {
        case 0: plans = ["set up my stall", "unpack the parcels", "light the stall", "open the market"]
        case 1: plans = ["raise the pavilion", "spin the pinwheels", "light these lanterns", "start the parade"]
        case 2: plans = ["raise the arch", "hang the lanterns", "light the walkway", "open the lantern walk"]
        default: return nil
        }
        return "One more level and we can " + plans[stage] + "!"
    }
    var nearbyMilestone: String? {
        let left = nextThreshold - cleared
        guard !complete, (1...2).contains(left) else { return nil }
        if project.area == 1 && stage == 2 {
            return "\(left) more \(left == 1 ? "level" : "levels") to light Ren's lanterns"
        }
        return milestonePreview
    }

    var milestonePreview: String {
        guard !complete else { return "Festival open!" }
        let goals = project.milestones
        let left = nextThreshold - cleared
        return "\(left) more \(left == 1 ? "level" : "levels") until \(goals[stage])"
    }

    var nextReward: String {
        if complete { return rewardCollected ? "Rainbow and Bomb saved for your levels" : "Collect your Rainbow and Bomb" }
        return milestonePreview
    }
}

extension GameProgress {
    func advancesFestivalProject(_ project: FestivalProject, level: Int, challenge: Bool) -> Bool {
        !challenge && project.levels.contains(level) && stars(level) == 0
    }

    func festivalProject(area: Int) -> FestivalProjectStatus? {
        guard let project = FestivalProject.forArea(area) else { return nil }
        // Decode the collection once per project, not once for each of its 20 levels.
        let storedMedals = collection.medals
        let earnedMedals = project.levels.reduce(0) { total, level in
            var medals = storedMedals[level] ?? []
            if stars(level) == PuzzleRating.maximumStars { medals.insert(.fiveStars) }
            return total + medals.count
        }
        return FestivalProjectStatus(project: project,
                                     cleared: project.levels.filter { stars($0) > 0 }.count,
                                     medals: earnedMedals,
                                     rewardCollected: adventure.hasProjectReward(area))
    }
    @discardableResult
    func claimProjectReward(area: Int) -> Bool {
        guard let status = festivalProject(area: area), status.complete else { return false }
        return adventure.awardProjectReward(area: area)
    }
}

extension FestivalProject {
    /// Each stop contributes something to the same celebration. The guest must
    /// come from a neighborhood the player has already helped.
    struct Chapter {
        let arrival: String
        let midpoint: String
        let challenge: String
        let farewell: String
        let guestArea: Int?
    }

    var residentName: String {
        FestivalHost.all.first { $0.area == area }?.name
            ?? FestivalNeighbor.all.first { $0.area == area }?.name ?? "Neighbor"
    }

    var chapter: Chapter {
        switch keepsake {
        case .blossom:
            return Chapter(arrival: "Eleven neighborhoods, one Grand Festival! Let's stock my stall.",
                           midpoint: "Clear a spot up top for our market parcels.",
                           challenge: "Help me light the stall before our guests arrive!",
                           farewell: "Our stall is open! I'll bring the supplies to the Grand Festival.", guestArea: nil)
        case .pinwheel:
            return Chapter(arrival: "Let's make pinwheels for the Grand Festival parade.",
                           midpoint: "Make room for the pinwheels above the crowd.",
                           challenge: "Can you light the lanterns around my pinwheel?",
                           farewell: "The parade is on its way! I'll save you a pinwheel.", guestArea: 0)
        case .lantern:
            return Chapter(arrival: "The parade needs a path of light. Will you help?",
                           midpoint: "Help me hang the paper lanterns over the street.",
                           challenge: "Help me light the arch so everyone can find us!",
                           farewell: "You lit the path. I'll bring lanterns for the festival, too!", guestArea: 1)
        case .basket:
            return Chapter(arrival: "Our festival crew needs lunch. Let's pack a picnic.",
                           midpoint: "Help me get the baskets off the top shelf.",
                           challenge: "Find the charms to mark our picnic spot!",
                           farewell: "Everyone loved the picnic. I packed a basket for the fair!", guestArea: 0)
        case .spark:
            return Chapter(arrival: "Let's rehearse the Grand Festival fireworks.",
                           midpoint: "Clear the sky for our practice show.",
                           challenge: "Find the charms that mark the firework trails!",
                           farewell: "That rehearsal was a hit. See you at the big show!", guestArea: 2)
        case .boat:
            return Chapter(arrival: "Let's float paper invitations down the river.",
                           midpoint: "Free the paper boats from the reeds.",
                           challenge: "Gather the charms to guide our boats across!",
                           farewell: "Your little boats delivered our invitations!", guestArea: 3)
        case .tea:
            return Chapter(arrival: "Guests are on their way. Let's brew some tea.",
                           midpoint: "Help me reach the cups on the high shelf.",
                           challenge: "Will you light the tea terrace for our guests?",
                           farewell: "The guests are warm again. I'll bring tea to the fair!", guestArea: 5)
        case .kite:
            return Chapter(arrival: "Kites will show everyone the way from the coast.",
                           midpoint: "Clear the treetops for the kite parade.",
                           challenge: "Can you find the charms for the kite tails?",
                           farewell: "Your kites are flying all the way to the festival!", guestArea: 1)
        case .moon:
            return Chapter(arrival: "Let's guide the boats with lights along the lake.",
                           midpoint: "Make space for the lights above the water.",
                           challenge: "Light the shore so the last boat can find us!",
                           farewell: "Your lights brought the boats safely to shore.", guestArea: 2)
        case .flag:
            return Chapter(arrival: "We need banners to guide the last guests downhill.",
                           midpoint: "Clear the poles for our hilltop banners.",
                           challenge: "Find the charms to mark the hillside turns!",
                           farewell: "Everyone saw your banners. Next stop, the Grand Festival!", guestArea: 7)
        case .fan:
            return Chapter(arrival: "One last job. Let's paint fans for the Grand Festival!",
                           midpoint: "Clear a space to hang our painted fans.",
                           challenge: "Can you light the stage for all our friends?",
                           farewell: "The stage is lit. Come see what we made together!", guestArea: 0)
        }
    }

    func storyCue(level: Int) -> String? {
        guard levels.contains(level) else { return nil }
        switch level - levels.lowerBound + 1 {
        case 1: return chapter.arrival
        case 5: return "One more win to finish " + milestones[0] + "!"
        case 10: return chapter.midpoint
        case 15: return chapter.challenge
        default: return nil
        }
    }
}

extension FestivalProjectStatus {
    var returningGreeting: String? {
        switch stage {
        case 0: return nil
        case 3 where project.keepsake == .pinwheel:
            return "Remember those lanterns you lit? Now we can see the pinwheels after dark!"
        case 4: return project.chapter.farewell
        default: return "Welcome back! " + project.story(stage: stage)
        }
    }
}
