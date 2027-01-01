import SwiftUI

/// The iOS 10-13 Up Next card. Sizes are measured from a 2x screenshot of the
/// original: 40pt header band, 20pt icon column centred 18pt from the left edge,
/// 17pt semibold titles, 13pt subtitles, 2.5pt calendar bar.
struct AgendaView: View {
    var snapshot: AgendaSnapshot
    var date: Date
    var expanded: Bool

    private var visible: [AgendaItem] {
        Array(snapshot.items.prefix(expanded ? 5 : 2))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            if visible.isEmpty {
                Text(snapshot.hasAccess ? "No Upcoming Events" : "Open Up Next to Allow Access")
                    .font(.system(size: 17))
                    .foregroundStyle(Self.ink.opacity(0.6))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding()
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(visible) { item in
                        AgendaRow(item: item, showsTravel: expanded)
                    }
                }
                .padding(.top, 12)
                .padding(.trailing, 10)
                .padding(.bottom, expanded ? 12 : 0)
                if expanded, let map = snapshot.map {
                    Color.clear
                        .frame(height: 110)
                        .overlay { Image(uiImage: map).resizable().scaledToFill() }
                        .overlay {
                            Image(systemName: "mappin.circle.fill")
                                .font(.system(size: 26))
                                .foregroundStyle(.white, .red)
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        .padding([.horizontal, .bottom], 10)
                        .accessibilityHidden(true)
                }
                Spacer(minLength: 0)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var header: some View {
        HStack(spacing: 7) {
            CalendarIcon(date: date)
            Text("UP NEXT")
                .font(.system(size: 13))
                .foregroundStyle(Self.headerInk)
            Spacer(minLength: 0)
        }
        .padding(.leading, 10)
        .frame(height: 40)
        .background(Self.headerBand)
    }

    static let ink = Color(light: 0x000A14, dark: 0xFFFFFF)
    static let headerInk = Color(light: 0x0A2346, dark: 0xD5DCE0)
    static let headerBand = Color(uiColor: UIColor { UIColor(white: 1, alpha: $0.userInterfaceStyle == .dark ? 0.12 : 0.35) })

    /// WidgetKit draws materials as opaque on the Home Screen, so the original's
    /// wallpaper blur is painted with colours sampled from that screenshot.
    static let card = LinearGradient(
        colors: [0x97D6EC, 0xA6DCEB, 0xB8DFE8, 0xBDDEE8, 0xB3DFEA, 0xA6E2ED, 0xA2E3EE, 0xADE4ED, 0xB4E3ED]
            .map { Color(light: $0, dark: 0x24343B) },
        startPoint: .leading,
        endPoint: .trailing
    )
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
            .foregroundStyle(AgendaView.ink)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.leading, 7.5)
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

private struct CalendarIcon: View {
    var date: Date

    var body: some View {
        VStack(spacing: -1.5) {
            Text(date, format: .dateTime.weekday(.abbreviated))
                .font(.system(size: 3.5, weight: .medium))
                .foregroundStyle(.red)
            Text(date, format: .dateTime.day())
                .font(.system(size: 13, weight: .light))
                .foregroundStyle(.black)
        }
        .frame(width: 20, height: 20)
        .background(.white, in: RoundedRectangle(cornerRadius: 4.5, style: .continuous))
        .accessibilityHidden(true)
    }
}

private extension Color {
    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { UIColor(Color(hex: $0.userInterfaceStyle == .dark ? dark : light)) })
    }
}
