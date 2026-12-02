import Foundation

/// Shot limits for the regular levels leading up to the market opening.
enum OpeningFestival {
    static let shotCaps = [12, 12, 14, 14, 14, 15, 14, 15, 13, 14, 18, 17, 18, 17, 17, 16, 17, 16, 16]
    static func shots(for index: Int, proposed: Int) -> Int {
        shotCaps.indices.contains(index) ? min(proposed, shotCaps[index]) : proposed
    }
}
