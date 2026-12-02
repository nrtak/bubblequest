import Foundation

struct FestivalNeighbor {
    let id: String
    let name: String
    let role: String
    let area: Int
    let portraitIndex: Int
    let introduction: String
    let greeting: String

    static let all: [FestivalNeighbor] = [
        FestivalNeighbor(id: "miki", name: "Miki", role: "Tea stall neighbor", area: 0, portraitIndex: 0,
                         introduction: "Try a sip! I picked these tea leaves at sunrise.",
                         greeting: "Another cup? The kettle's still warm."),
        FestivalNeighbor(id: "toma", name: "Toma", role: "Toy boat maker", area: 0, portraitIndex: 1,
                         introduction: "I make tiny boats. This one has a leaf for a sail.",
                         greeting: "My little boat made it across the pond!"),
        FestivalNeighbor(id: "chiyo", name: "Chiyo", role: "Courtyard gardener", area: 1, portraitIndex: 2,
                         introduction: "I plant flowers along the parade route.",
                         greeting: "Look! The first buds are opening."),
        FestivalNeighbor(id: "rika", name: "Rika", role: "Countryside tea grower", area: 2, portraitIndex: 3,
                         introduction: "I brought tea from the hills for the lantern walk.",
                         greeting: "The lanterns look lovely from my tea fields."),
        FestivalNeighbor(id: "jun", name: "Jun", role: "Riverside picnic neighbor", area: 3, portraitIndex: 4,
                         introduction: "I found a shady spot for Sora's picnic.",
                         greeting: "I saved you a spot by the water."),
        FestivalNeighbor(id: "koji", name: "Koji", role: "Festival drummer", area: 4, portraitIndex: 5,
                         introduction: "Hear that beat? I play the drums for Yui's show.",
                         greeting: "Can you clap along with me?"),
        FestivalNeighbor(id: "aya", name: "Aya", role: "Summer flower seller", area: 1, portraitIndex: 6,
                         introduction: "Pick a flower for your hair. I like the pink ones.",
                         greeting: "I put a few blossoms aside for you."),
        FestivalNeighbor(id: "shin", name: "Shin", role: "Lantern street helper", area: 2, portraitIndex: 7,
                         introduction: "I tie ribbons between Aki's lanterns.",
                         greeting: "The ribbons dance when the wind picks up!"),
        FestivalNeighbor(id: "gin", name: "Gin", role: "Gear workshop helper", area: 5, portraitIndex: 8,
                         introduction: "I fix the gears that turn our waterwheel.",
                         greeting: "Hear that hum? The wheel's running smoothly."),
        FestivalNeighbor(id: "rui", name: "Rui", role: "Tea terrace neighbor", area: 6, portraitIndex: 9,
                         introduction: "I know a quiet spot in the tea fields. Come see!",
                         greeting: "The breeze smells like fresh tea today."),
        FestivalNeighbor(id: "souta", name: "Shota", role: "Seaside kite maker", area: 7, portraitIndex: 10,
                         introduction: "Watch my kite! It climbs with every gust.",
                         greeting: "I added a longer tail. Look how steady it flies!"),
        FestivalNeighbor(id: "midori", name: "Midori", role: "Windmill garden neighbor", area: 8, portraitIndex: 11,
                         introduction: "I build little windmills for the lakeshore.",
                         greeting: "Look how fast they're spinning today!"),
        FestivalNeighbor(id: "akane", name: "Akane", role: "Hilltop lantern helper", area: 9, portraitIndex: 12,
                         introduction: "I carry lanterns up the hill for our picnic.",
                         greeting: "You can see the whole festival from up here."),
        FestivalNeighbor(id: "rin", name: "Rin", role: "Summer fan maker", area: 10, portraitIndex: 13,
                         introduction: "I paint flowers on fans. This one’s a peony.",
                         greeting: "I tried a cherry blossom on this one.")
    ]
}

