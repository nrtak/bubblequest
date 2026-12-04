import Foundation

/// A neighborhood's fifteenth stop. Numbers are bubble colors; A through E
/// mark rescue objects of those same five colors. Gaps and supports stay fixed.
struct SignaturePuzzle {
    let title: String
    let goal: PuzzleGoal
    let bubbles: [Cell: Int]

    private init(title: String, objective: PuzzleObjective, rows: [String]) {
        self.title = title
        var bubbles: [Cell: Int] = [:]
        var targets = Set<Cell>()
        let markers = Array("ABCDE")
        for (row, line) in rows.enumerated() {
            for (column, token) in line.enumerated() where token != "." {
                let cell = Cell(row: row, column: column)
                if let color = markers.firstIndex(of: token) {
                    targets.insert(cell)
                    bubbles[cell] = color
                } else {
                    bubbles[cell] = token.wholeNumberValue
                }
            }
        }
        self.bubbles = bubbles
        goal = PuzzleGoal(kind: objective, targets: targets)
    }

    static func forLevel(_ index: Int) -> SignaturePuzzle? {
        let area = index / LevelCatalog.levelsPerArea
        guard index >= 0, index % LevelCatalog.levelsPerArea == 14, all.indices.contains(area) else { return nil }
        return all[area]
    }

    private static let all = [
        SignaturePuzzle(title: "Market awnings", objective: .lanterns, rows: [
            "23231232", "2B1.330", "23...1C1", "B3...13", ".30.02.."
        ]),
        SignaturePuzzle(title: "Ren's pinwheel", objective: .lanterns, rows: [
            ".00..11.", ".2...3.", ".A1..2B.", "00...11", ".2B..C3.", "..0.1.."
        ]),
        SignaturePuzzle(title: "Lantern arch", objective: .lanterns, rows: [
            "22333132", "B4...2C", "30E..D13", "14...01", "43....40", ".3...3."
        ]),
        SignaturePuzzle(title: "River stepping stones", objective: .charms, rows: [
            "20210.40", "3D.32.0", ".02.B4C0", ".03..33", "..1A.03.", "..01.0.", "...33..."
        ]),
        SignaturePuzzle(title: "Firework trails", objective: .charms, rows: [
            "42.03.04", "A1.23.0", ".A4.3E1.", ".20.A1.", "..0140..", "..044..", "...21..."
        ]),
        SignaturePuzzle(title: "The ferry crossing", objective: .charms, rows: [
            "40304413", "B..1..B", "21.4A.42", "3..4..0", "314B3102", ".03.02.", "..4442.."
        ]),
        SignaturePuzzle(title: "Tea terraces", objective: .lanterns, rows: [
            "13323411", "3A21442", "..4D2304", "..401C3", "...2044C", "...4224", ".....401"
        ]),
        SignaturePuzzle(title: "Kite tails", objective: .charms, rows: [
            ".34..13.", "B32.312", "22E..A31", ".1...3.", ".33..2D.", "..2..0.", "..00..30"
        ]),
        SignaturePuzzle(title: "Lakeside reflections", objective: .lanterns, rows: [
            "20424343", "A3...31", ".2B..B1.", "..4.0..", "..13B3..", ".02.02.", ".34..32."
        ]),
        SignaturePuzzle(title: "Hilltop switchbacks", objective: .charms, rows: [
            "20430013", "..2314D", "...41C2.", "...1D0.", "..144...", ".2B0...", "421....."
        ]),
        SignaturePuzzle(title: "Riverside fans", objective: .lanterns, rows: [
            "10201032", "E433412", "14.A0.4C", ".02.14.", "..31C2..", "..400..", "...4...."
        ])
    ]
}


enum AuthoredLayouts {
    // Each string is one hex-grid row; dots leave a gap in the festival puzzle.
    static let puzzles: [Int: [String]] = [
        8: ["00112200", "0112200", "00....22", ".00..22"],
        18: ["00112233", "0112233", "00....33", "00...33", ".001133.", "..011.."],
        28: ["00223311", "0223311", "22....11", "22...11", ".223311.", "..233..", "..2233.."],
        38: ["00112244", "0112244", "00....44", "00...44", ".001244.", "..122..", "..1122..", "...12.."],
        48: ["00442233", "0442233", "44....33", "44...33", ".441133.", "..412..", "..1122..", "...12.."],
        1: ["00110011", "0011011"],
        3: ["00112200", "0112200", ".112200.", "..122.."],
        5: ["00221100", "0221100", "..2110..", "..110.."],
        7: ["00112200", "0112200", "00....22", "00...22", ".00..22."],
        9: ["00112200", "0112200", ".00..22.", "..012..", "..1122.."],
        11: ["00112233", "0112233", "00....33", "00...33", ".00..33."],
        13: ["00223311", "0223311", ".22..11.", "..2.1..", "..2211.."],
        15: ["00112233", "0012233", ".001233.", "..122.."],
        17: ["00331122", "0331122", "..3311..", "..311..", ".001122.", ".001122"],
        19: ["00113322", "0113322", "00....22", "00...22", ".001122.", "..011.."],
        21: ["00112233", "0112233", ".112233.", "..1223.", "..1122.."],
        23: ["00223311", "0223311", "22....11", "22...11", ".223311.", "..233.."],
        25: ["00113322", "0113322", "..1133..", "..133.."],
        27: ["00332211", "0332211", ".33..11.", "..3.1..", "..3322..", "..322..", "...22..."],
        29: ["00112233", "0112233", "00....33", "00...33", ".001233.", "..122..", "..1122.."],
        31: ["00112244", "0112244", ".112244.", "..1224.", "..1122..", "...12.."],
        33: ["00442233", "0442233", "44....33", "44...33", ".442233.", "..422..", "..2233.."],
        35: ["00112244", "0112244", ".001244.", "..122.."],
        37: ["00334422", "0334422", ".33..22.", "..3.2..", "..3344..", "..344..", "...44..."],
        39: ["00112244", "0112244", "00....44", "00...44", ".001244.", "..122..", "..1122.."],
        41: ["00112244", "0112334", ".112334.", "..1233.", "..2233..", "...23.."],
        43: ["00442233", "0442233", "44....33", "44...33", ".441133.", "..412..", "..1122..", "...12.."],
        45: ["00112244", "0112344", ".001234.", "..122..", "...22..."],
        47: ["00334422", "0334422", ".33..22.", "..3.2..", "..0011..", "..011..", "...11...", "...1..."],
        49: ["00112244", "0112334", "00....44", "00...44", ".001234.", "..123..", "..1122..", "...12.."]
    ]
    static func bubbles(for index: Int) -> [Cell: Int]? {
        guard let rows = puzzles[index] else { return nil }
        var cells: [Cell: Int] = [:]
        for (row, text) in rows.enumerated() {
            for (column, character) in text.enumerated() {
                if let color = character.wholeNumberValue { cells[Cell(row: row, column: column)] = color }
            }
        }
        return cells
    }
}
