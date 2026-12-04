import BowlingCore
import BowlingData
import SwiftUI

/// Arsenal's Compare (spec §7, Arsenal 1b): the active balls side by side under the Stats
/// filter, as on ball detail. A column header sorts by it, again to flip it. The Columns
/// menu picks what shows: three columns by default on an iPhone, all of them with room.
/// The grid shows only as many columns as fit beside a readable name; where fewer than two
/// fit, or at accessibility sizes, each ball becomes a card and a Sort menu replaces the
/// headers. A row opens the ball.
struct BallCompareScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var table: BallCompareTable?
    @State private var sort = BallCompareTable.Sort()
    /// Nil until the bowler picks: the default for the width.
    @State private var picked: Set<BallCompareTable.Column>?
    /// The screen's width inside its padding; nil until measured.
    @State private var width: CGFloat?
    @ScaledMetric(relativeTo: .subheadline) private var columnWidth: CGFloat = 58
    @ScaledMetric(relativeTo: .subheadline) private var nameWidth: CGFloat = 90

    private struct LoadKey: Hashable {
        var revision: Int
        var filter: StatsFilterDraft?
    }

    var body: some View {
        ZStack {
            Color.canvas.ignoresSafeArea()
            if let table {
                if table.rows.isEmpty {
                    ContentUnavailableView("No balls to compare.", systemImage: "circle.circle")
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 12) {
                            Text(AccessibilityText.filterChips(table.chips))
                                .font(.subheadline)
                                .foregroundStyle(.inkMuted)
                            if showsCards {
                                cards(table)
                            } else {
                                grid(table)
                            }
                            Text("Small numbers are the games, first balls, or spare attempts behind each figure.")
                                .font(.footnote)
                                .foregroundStyle(.inkMuted)
                        }
                        .padding(16)
                    }
                    .onGeometryChange(for: CGFloat.self) { $0.size.width - 32 } action: { width = $0 }
                }
            }
        }
        .navigationTitle("Compare")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) { columnsMenu }
        }
        .task(id: LoadKey(revision: app.revision, filter: app.statsFilter)) { load() }
    }

    private func load() {
        guard let filter = StatsFilterDraft.current(app.statsFilter, in: app.store) else { return }
        table = BallCompareTable.load(store: app.store, filter: filter)
    }

    // Grid row metrics: the card's padding each side, the space between items, the chevron.
    private let rowPadding: CGFloat = 14
    private let spacing: CGFloat = 8
    private let chevronWidth: CGFloat = 12

    /// How many figure columns the grid fits beside the name; every column until measured.
    private var fittingColumns: Int {
        guard let width else { return BallCompareTable.Column.allCases.count }
        // The name and the columns share the row, less its padding and the chevron.
        let figures = width - 2 * rowPadding - chevronWidth - spacing
        return BallCompareTable.columnsThatFit(in: figures, columnWidth: columnWidth, spacing: spacing,
                                               nameWidth: nameWidth)
    }

    private var showsCards: Bool {
        typeSize.isAccessibilitySize || fittingColumns < 2
    }

    private var picks: Set<BallCompareTable.Column> {
        picked ?? BallCompareTable.defaultColumns(regularWidth: sizeClass == .regular)
    }

    /// The picked columns in table order, as many as fit; cards show them all.
    private var columns: [BallCompareTable.Column] {
        BallCompareTable.shown(picks, limit: showsCards ? BallCompareTable.Column.allCases.count : fittingColumns)
    }

    /// `sort`, or a column that shows when its column is hidden.
    private var shownSort: Sort {
        sort.showing(columns)
    }

    private var columnsMenu: some View {
        let isFull = !showsCards && columns.count >= fittingColumns
        return Menu {
            Section {
                ForEach(BallCompareTable.Column.allCases) { column in
                    Toggle(column.title, isOn: Binding(
                        get: { columns.contains(column) },
                        set: { isOn in
                            var shown = Set(columns)
                            if isOn { shown.insert(column) } else { shown.remove(column) }
                            // At least one figure stays.
                            if !shown.isEmpty { picked = shown }
                        }
                    ))
                    // A full row turns a column off before another goes on.
                    .disabled(isFull && !columns.contains(column))
                }
            } header: {
                if isFull { Text("\(fittingColumns) columns fit at this size.") }
            }
        } label: {
            Label("Columns", systemImage: "tablecells")
        }
    }

    // MARK: Table

    private func grid(_ table: BallCompareTable) -> some View {
        VStack(spacing: 0) {
            HStack(alignment: .bottom, spacing: spacing) {
                header(String(localized: "Ball"), key: .name, alignment: .leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                ForEach(columns) { column in
                    header(column.title, key: .column(column), alignment: .trailing)
                        .frame(width: columnWidth, alignment: .trailing)
                }
                chevronSpace
            }
            .padding(.horizontal, rowPadding)
            .padding(.vertical, 10)
            ForEach(table.sorted(by: shownSort)) { row in
                Divider().overlay(Color.hairline)
                NavigationLink(value: ArsenalRoute.ball(row.id)) {
                    HStack(alignment: .firstTextBaseline, spacing: spacing) {
                        Text(row.name)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.ink)
                            .lineLimit(2)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        ForEach(columns) { column in
                            figure(row.cells[column])
                                .frame(width: columnWidth, alignment: .trailing)
                        }
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.inkMuted)
                            .frame(width: chevronWidth)
                    }
                    .padding(.horizontal, rowPadding)
                    .padding(.vertical, 10)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(row.accessibilityLabel)
                .accessibilityIdentifier("compare.row")
                .accessibilityAddTraits(.isButton)
            }
        }
        .background(.surface, in: .rect(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(.hairline))
    }

    /// Keeps the headers over their figures, past the rows' chevrons.
    private var chevronSpace: some View {
        Color.clear.frame(width: chevronWidth, height: 1).accessibilityHidden(true)
    }

    private func header(_ title: String, key: BallCompareTable.SortKey, alignment: HorizontalAlignment) -> some View {
        let isSorted = shownSort.key == key
        return Button {
            sort = shownSort.tapping(key)
        } label: {
            // A figure's arrow sits above its title, so "Average" keeps the column's width.
            if alignment == .trailing {
                VStack(alignment: .trailing, spacing: 0) {
                    if isSorted { arrow }
                    headerTitle(title, isSorted: isSorted, alignment: alignment)
                }
            } else {
                HStack(spacing: 2) {
                    headerTitle(title, isSorted: isSorted, alignment: alignment)
                    if isSorted { arrow }
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityIdentifier("compare.header")
        .accessibilityValue(isSorted ? sortDescription : "")
        .accessibilityHint(Text("Sorts by this column."))
        .accessibilityAddTraits(isSorted ? [.isHeader, .isSelected] : .isHeader)
    }

    private func headerTitle(_ title: String, isSorted: Bool, alignment: HorizontalAlignment) -> some View {
        Text(title)
            .font(.caption.weight(.semibold))
            .foregroundStyle(isSorted ? Color.accentText : Color.inkMuted)
            .multilineTextAlignment(alignment == .leading ? .leading : .trailing)
    }

    private var arrow: some View {
        Image(systemName: shownSort.ascending ? "chevron.up" : "chevron.down")
            .font(.caption2.weight(.bold))
            .foregroundStyle(.accentText)
            .accessibilityHidden(true)
    }

    private var sortDescription: String {
        let sort = shownSort
        return if sort.key == .name {
            sort.ascending ? String(localized: "Sorted A to Z") : String(localized: "Sorted Z to A")
        } else {
            sort.ascending ? String(localized: "Sorted low to high") : String(localized: "Sorted high to low")
        }
    }

    private func figure(_ cell: BallCompareTable.Cell?) -> some View {
        VStack(alignment: .trailing, spacing: 0) {
            Text(cell?.value ?? "–")
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(.ink)
            if let sample = cell?.sample {
                Text(sample)
                    .font(.figure)
                    .foregroundStyle(.inkMuted)
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.8)
    }

    // MARK: Cards

    /// One card per ball where columns would break up the figures: at accessibility sizes,
    /// or where fewer than two fit beside the name.
    private func cards(_ table: BallCompareTable) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            sortControls
            ForEach(table.sorted(by: shownSort)) { row in
                NavigationLink(value: ArsenalRoute.ball(row.id)) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(row.name).font(.headline).foregroundStyle(.ink)
                        ForEach(columns) { column in
                            let cell = row.cells[column]
                            VStack(alignment: .leading, spacing: 0) {
                                Text(column.title).font(.subheadline).foregroundStyle(.inkMuted)
                                Text([cell?.value ?? "–", cell?.sample].compactMap { $0 }.joined(separator: " · "))
                                    .font(.body.monospacedDigit())
                                    .foregroundStyle(.ink)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                    .background(.surface, in: .rect(cornerRadius: 14, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(.hairline))
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(row.accessibilityLabel)
                .accessibilityIdentifier("compare.row")
                .accessibilityAddTraits(.isButton)
            }
        }
    }

    /// The cards' stand-in for the headers: a Sort menu of the shown columns, where picking
    /// the sorted one flips it as a header tap would, and a button that flips the order.
    private var sortControls: some View {
        let keys = [BallCompareTable.SortKey.name] + columns.map { .column($0) }
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) { sortMenu(keys); orderButton }
            VStack(alignment: .leading, spacing: 8) { sortMenu(keys); orderButton }
        }
    }

    private func sortMenu(_ keys: [BallCompareTable.SortKey]) -> some View {
        Menu {
            ForEach(keys, id: \.self) { key in
                Button {
                    sort = shownSort.tapping(key)
                } label: {
                    if shownSort.key == key {
                        Label(title(of: key), systemImage: "checkmark")
                    } else {
                        Text(title(of: key))
                    }
                }
            }
        } label: {
            Label(String(localized: "Sort by \(title(of: shownSort.key))"), systemImage: "arrow.up.arrow.down")
        }
        .accessibilityIdentifier("compare.sort")
    }

    private var orderButton: some View {
        Button {
            sort = shownSort.tapping(shownSort.key)
        } label: {
            HStack(spacing: 4) {
                arrow
                Text(sortDescription)
            }
        }
        .accessibilityLabel(sortDescription)
        .accessibilityHint(Text("Flips the order."))
        .accessibilityIdentifier("compare.order")
    }

    private func title(of key: BallCompareTable.SortKey) -> String {
        switch key {
        case .name: String(localized: "Ball")
        case .column(let column): column.title
        }
    }

    private typealias Sort = BallCompareTable.Sort
}

#if DEBUG
private struct BallComparePreview: View {
    @State private var app = AppModel.preview()

    var body: some View {
        NavigationStack { BallCompareScreen() }
            .environment(app)
    }
}

#Preview("Light") { BallComparePreview() }
#Preview("Dark") { BallComparePreview().preferredColorScheme(.dark) }
#Preview("AX5") { BallComparePreview().dynamicTypeSize(.accessibility5) }
#Preview("iPhone SE width") { BallComparePreview().frame(width: 320) }
#endif
