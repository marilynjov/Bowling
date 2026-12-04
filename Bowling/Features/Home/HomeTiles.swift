import BowlingCore
import Foundation

/// One Home tile's text, ready for `StatTile(title:value:sample:progress:)`.
struct HomeTile: Hashable, Identifiable {
    var card: StatsCardID
    var title: String
    var value: String
    var sample: String?
    /// 0...1 for rates; nil for means and scores.
    var progress: Double?
    var id: StatsCardID { card }
}

/// Turns stats reports into Home's tiles.
enum HomeTiles {
    /// Tiles for `cards` in order, skipping cards that aren't tile-shaped (charts, tables).
    /// `allGames` non-nil means `scoped` is the competition report, so the Average's
    /// sample line also gives the all-games average.
    static func make(cards: [StatsCardID], scoped: StatsReport, allGames: StatsReport?) -> [HomeTile] {
        cards.compactMap { tile($0, scoped, allGames) }
    }

    /// The cards Home shows for a stored layout: its displayed cards that have a tile form,
    /// or the profile's preset when none has.
    static func cards(layout: [String], profile: StatsProfile) -> [StatsCardID] {
        let tiles = StatsPreset.displayedHomeTiles(layout: layout, profile: profile).filter(hasTile)
        return tiles.isEmpty ? StatsPreset.homeTiles(for: profile).filter(hasTile) : tiles
    }

    /// Whether the card has a tile form; charts and tables don't.
    static func hasTile(_ card: StatsCardID) -> Bool {
        StatTileContent.make(card, StatsCardText.emptyReport) != nil
    }

    private static func tile(_ card: StatsCardID, _ report: StatsReport, _ allGames: StatsReport?) -> HomeTile? {
        guard var content = StatTileContent.make(card, report) else { return nil }
        if card == .average, let allGames {
            content.sample = (content.sample ?? "") + " · " + String(localized: "All games \(StatFormat.average(allGames.average))")
        }
        return HomeTile(card: card, title: content.title, value: content.value,
                        sample: content.sample, progress: content.progress)
    }
}
