import BowlingCore
import BowlingData
import Foundation

/// Which screen's card layout is being customized.
enum LayoutDestination: Hashable, Identifiable {
    case stats, home

    var id: Self { self }
}

/// The working copy of a Stats or Home layout while Customize is open.
struct LayoutDraft: Hashable {
    /// One catalog section: a card group and the cards from it still available to add.
    struct CatalogGroup: Hashable, Identifiable {
        var group: StatsCardGroup
        var cards: [StatsCardID]
        var id: StatsCardGroup { group }
    }

    let destination: LayoutDestination
    private(set) var cards: [StatsCardID]
    /// Whether the owner's stored layout for this destination holds a card it can show.
    let isCustomized: Bool
    /// The known cards of the stored layout, in order, including Home's cards with no tile
    /// form. The draft never shows those; Save puts them back where they were.
    private let stored: [StatsCardID]

    init(destination: LayoutDestination, owner: BowlerRecord) {
        self.destination = destination
        switch destination {
        case .stats:
            stored = StatsPreset.displayedStatsCards(layout: owner.statsLayout, profile: owner.statsProfile)
            cards = stored
            isCustomized = Self.isCustomized(owner.statsLayout, for: .stats)
        case .home:
            stored = StatsPreset.displayedHomeTiles(layout: owner.homeLayout, profile: owner.statsProfile)
            cards = HomeTiles.cards(layout: owner.homeLayout, profile: owner.statsProfile)
            isCustomized = Self.isCustomized(owner.homeLayout, for: .home)
        }
    }

    /// What Save hands the repository: `cards`, with each stored card the destination can't
    /// show kept right after the shown card it followed (or the nearest earlier one still
    /// there, or first), the way `StatsPreset.layoutToSave` keeps unknown IDs.
    var cardsToSave: [StatsCardID] {
        var leading: [StatsCardID] = []
        var following: [StatsCardID: [StatsCardID]] = [:]
        var anchor: StatsCardID?
        for card in stored {
            if Self.offers(card, for: destination) {
                if cards.contains(card) { anchor = card }
            } else if let anchor {
                following[anchor, default: []].append(card)
            } else {
                leading.append(card)
            }
        }
        return leading + cards.flatMap { [$0] + following[$0, default: []] }
    }

    /// A stored layout counts as customized when it holds a card the destination can show;
    /// one of only unknown IDs, or (on Home) cards with no tile form, shows the preset.
    static func isCustomized(_ layout: [String], for destination: LayoutDestination) -> Bool {
        layout.contains { StatsCardID(rawValue: $0).map { offers($0, for: destination) } ?? false }
    }

    /// Cards the destination can show and the draft does not hold, by group in catalog
    /// order; groups with nothing left are left out.
    var catalog: [CatalogGroup] {
        let left = StatsCardID.allCases.filter { Self.offers($0, for: destination) && !cards.contains($0) }
        return StatsCardGroup.allCases.compactMap { group in
            let inGroup = left.filter { $0.group == group }
            return inGroup.isEmpty ? nil : CatalogGroup(group: group, cards: inGroup)
        }
    }

    var canSave: Bool { !cards.isEmpty }

    mutating func add(_ card: StatsCardID) {
        guard Self.offers(card, for: destination), !cards.contains(card) else { return }
        cards.append(card)
    }

    mutating func remove(atOffsets offsets: IndexSet) {
        cards = cards.enumerated().filter { !offsets.contains($0.offset) }.map(\.element)
    }

    mutating func move(fromOffsets source: IndexSet, toOffset target: Int) {
        let moving = source.sorted().map { cards[$0] }
        let before = source.filter { $0 < target }.count
        var rest = cards.enumerated().filter { !source.contains($0.offset) }.map(\.element)
        rest.insert(contentsOf: moving, at: target - before)
        cards = rest
    }

    static func offers(_ card: StatsCardID, for destination: LayoutDestination) -> Bool {
        guard card.isAvailable else { return false }
        return switch destination {
        case .stats: true
        case .home: HomeTiles.hasTile(card)
        }
    }
}
