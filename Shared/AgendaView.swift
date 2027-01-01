import SwiftUI
import WidgetKit

/// The rows of the iOS 10-13 Up Next widget, without its header. Sizes are measured from
/// a 2x screenshot of the original: 20pt icon column, 17pt semibold titles, 13pt subtitles,
/// 2.5pt calendar bar.
struct AgendaView: View {
    var snapshot: AgendaSnapshot
    var expanded: Bool

    private var visible: [AgendaItem] {
        Array(snapshot.items.prefix(expanded ? 5 : 2))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if visible.isEmpty {
                Text(snapshot.hasAccess ? "No Upcoming Events" : "Open Up Next to Allow Access")
                    .font(.system(size: 17))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding()
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(visible) { item in
                        AgendaRow(item: item, showsTravel: expanded)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, expanded ? 16 : 0)
                if expanded, let map = snapshot.map {
                    Color.clear
                        .frame(height: 110)
                        .overlay { mapImage(map).scaledToFill() }
                        .overlay {
                            Image(systemName: "mappin.circle.fill")
                                .font(.system(size: 26))
                                .foregroundStyle(.white, .red)
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        .padding([.horizontal, .bottom], 16)
                        .accessibilityHidden(true)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: expanded ? .topLeading : .leading)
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

private struct AgendaRow: View {
    var item: AgendaItem
    var showsTravel: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 8.5) {
            glyph.frame(width: 20)
            VStack(alignment: .leading, spacing: 3) {
                Text(item.title)
                    .font(.system(size: 17, weight: .semibold))
                Text(item.subtitle)
                    .font(.system(size: 13))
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
                .frame(width: 18, height: 18)
                .padding(.top, 1)
        }
    }
}
