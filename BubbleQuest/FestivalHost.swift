import Foundation

struct FestivalHost {
    let id: String
    let name: String
    let role: String
    let area: Int
    let portraitIndex: Int
    let introduction: [String]
    let greeting: String
    let encouragement: String

    static let all: [FestivalHost] = [
        FestivalHost(id: "hana", name: "Hana", role: "Market stallkeeper", area: 0, portraitIndex: 0,
                     introduction: ["Morning! Want to smell the peaches?",
                                    "I saved the sweetest ones for opening day."],
                     greeting: "Good to see you! Try a slice of peach.",
                     encouragement: "Lovely popping! The market is cheering you on."),
        FestivalHost(id: "ren", name: "Ren", role: "Courtyard organizer", area: 1, portraitIndex: 1,
                     introduction: ["Feel that breeze? Perfect for pinwheels.",
                                    "My favorite part of the parade is lighting the lanterns."],
                     greeting: "You're back! Shall we take a spin?",
                     encouragement: "That deserves a festival cheer!"),
        FestivalHost(id: "aki", name: "Aki", role: "Lantern maker", area: 2, portraitIndex: 2,
                     introduction: ["I fold each lantern by hand.",
                                    "Hold one up to the light. See the little blossom?"],
                     greeting: "Come see the pattern I made today!",
                     encouragement: "A thoughtful shot can brighten the whole board."),
        FestivalHost(id: "sora", name: "Sora", role: "Riverside food vendor", area: 3, portraitIndex: 3,
                     introduction: ["I packed extra rice balls for the picnic.",
                                    "Come sit by the river. I'll save you a spot."],
                     greeting: "Hungry? There's a rice ball with your name on it.",
                     encouragement: "Nice work! There's always another good stop ahead."),
        FestivalHost(id: "yui", name: "Yui", role: "Fireworks coordinator", area: 4, portraitIndex: 4,
                     introduction: ["I design the fireworks for our festival.",
                                    "Watch for the gold ones. They burst into flowers!"],
                     greeting: "I'm glad you're here! How about a little sparkle?",
                     encouragement: "What a finish! You lit up the festival.")
    ]
}

extension GameProgress {
    func hostIsAvailable(_ host: FestivalHost) -> Bool {
        unlockedLevel >= host.area * LevelCatalog.levelsPerArea
    }
}
