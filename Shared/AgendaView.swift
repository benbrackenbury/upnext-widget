import SwiftUI
import WidgetKit

/// The rows of the iOS 10-13 Up Next widget, without its header. Sizes are measured from
/// a 2x screenshot of the original: 20pt icon column, 17pt semibold titles, 13pt subtitles,
/// 2.5pt calendar bar.
struct AgendaView: View {
    enum Layout {
        /// Small widget and StandBy.
        case small
        case medium
        case large
        /// The landscape extra large size on iPad, with the map beside the rows.
        case wide
        /// The portrait extra large size.
        case tall
        /// The app itself, which scrolls.
        case app

        func rowLimit(hasMap: Bool) -> Int {
            switch self {
            case .small, .medium: 2
            case .large: hasMap ? 4 : 6
            case .wide: 6
            case .tall: 8
            case .app: .max
            }
        }

        var showsMap: Bool {
            switch self {
            case .small, .medium: false
            case .large, .wide, .tall, .app: true
            }
        }
    }

    @Environment(\.showsWidgetContainerBackground) private var showsBackground
    var snapshot: AgendaSnapshot
    var layout: Layout
    var weather: WeatherSnapshot? = nil
    /// The widget setting. Small and medium layouts still hide the map.
    var showsMap: Bool = true

    /// Hidden when its event is too far down the list to get a row.
    private var map: UIImage? {
        guard showsMap, layout.showsMap else { return nil }
        let rows = snapshot.rows(limit: layout.rowLimit(hasMap: true))
        guard rows.contains(where: { $0.id == snapshot.mapItemID }) else { return nil }
        return snapshot.map
    }

    /// StandBy removes the background and sets its own inset, so the rows can use the full width.
    private var padding: CGFloat {
        showsBackground ? 16 : 0
    }

    var body: some View {
        if snapshot.items.isEmpty {
            ZStack(alignment: .topTrailing) {
                Text(snapshot.hasAccess ? "No Upcoming Events" : "Open Up Next to Allow Access")
                    .font(.system(size: 17))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                weatherBadge
            }
            .padding(padding)
        } else if layout == .wide {
            HStack(alignment: .top, spacing: 16) {
                list.frame(maxWidth: .infinity, alignment: .leading)
                mapCard
            }
            .padding(padding)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        } else {
            VStack(alignment: .leading, spacing: 14) {
                list
                mapCard
            }
            .padding(padding)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: layout.showsMap ? .topLeading : .leading)
        }
    }

    private var list: some View {
        HStack(alignment: .top, spacing: 12) {
            rows.frame(maxWidth: .infinity, alignment: .leading)
            weatherBadge
        }
    }

    private var rows: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(snapshot.rows(limit: layout.rowLimit(hasMap: map != nil))) { item in
                AgendaRow(item: item, isSmall: layout == .small, showsTravel: showsMap && layout.showsMap)
            }
        }
    }

    @ViewBuilder
    private var weatherBadge: some View {
        if let weather {
            WeatherBadge(weather: weather, compact: layout == .small)
        }
    }

    @ViewBuilder
    private var mapCard: some View {
        if let map {
            Color.clear
                .frame(minHeight: 60, idealHeight: 140, maxHeight: .infinity)
                .overlay { mapImage(map).scaledToFill() }
                .overlay {
                    Image(systemName: "mappin.circle.fill")
                        .font(.system(size: 26))
                        .foregroundStyle(.white, .red)
                }
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .accessibilityHidden(true)
        }
    }

    @ViewBuilder
    private func mapImage(_ map: UIImage) -> some View {
        let image = Image(uiImage: map).resizable()
        if #available(iOS 18.0, *) {
            image.widgetAccentedRenderingMode(.desaturated)
        } else {
            image
        }
    }

    /// iOS swaps this for glass when the Home Screen is set to Clear or Tinted. With the
    /// default look it puts an opaque plate behind every widget, even for `.clear`, materials
    /// and `glassEffect`.
    static let card = Color(uiColor: .secondarySystemGroupedBackground)
}

/// Icon over the temperature, so it reads as a corner reading instead of a label on the first event.
private struct WeatherBadge: View {
    var weather: WeatherSnapshot
    var compact: Bool

    var body: some View {
        VStack(alignment: .trailing, spacing: compact ? 1 : 2) {
            Image(systemName: weather.symbolName)
                .font(.system(size: compact ? 22 : 28, weight: .medium))
                .symbolRenderingMode(.hierarchical)
            Text(weather.temperatureText)
                .font(.system(size: compact ? 18 : 22, weight: .semibold, design: .rounded))
                .monospacedDigit()
        }
        .foregroundStyle(.primary)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(weather.accessibilityLabel)
    }
}

private struct AgendaRow: View {
    var item: AgendaItem
    var isSmall: Bool
    var showsTravel: Bool

    var body: some View {
        HStack(alignment: .top, spacing: isSmall ? 6 : 8.5) {
            glyph.frame(width: isSmall ? 14 : 20)
            VStack(alignment: .leading, spacing: 3) {
                Text(item.title)
                    .font(.system(size: 17, weight: .semibold))
                    .minimumScaleFactor(isSmall ? 0.85 : 1)
                Text(isSmall ? item.shortSubtitle : item.subtitle)
                    .font(.system(size: 13))
                    .minimumScaleFactor(0.8)
                if showsTravel, let minutes = item.travelMinutes {
                    Text("\(max(minutes, 1)) min travel time")
                        .font(.system(size: 13))
                }
            }
            .lineLimit(1)
            .foregroundStyle(.primary)
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var glyph: some View {
        switch item.kind {
        case .event:
            Capsule()
                .fill(item.color)
                .frame(width: 2.5)
                .padding(.top, 4)
                .padding(.bottom, 3)
        case .reminder:
            Circle()
                .strokeBorder(item.color, lineWidth: 1.5)
                .frame(width: isSmall ? 14 : 18, height: isSmall ? 14 : 18)
                .padding(.top, isSmall ? 3 : 1)
        }
    }
}
