import MapKit
import SwiftUI

private let widgetGray = Color(red: 0.43, green: 0.43, blue: 0.45)
private let travelBlue = Color(red: 0.0, green: 0.478, blue: 1.0)

struct AgendaView: View {
    var snapshot: AgendaSnapshot
    var family: AgendaLayout
    var showsHeader: Bool = true

    private var visible: [AgendaItem] {
        Array(snapshot.items.prefix(family.limit))
    }

    private var mapItem: AgendaItem? {
        guard family.showsMap else { return nil }
        return visible.first(where: { $0.coordinate != nil })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if showsHeader {
                header
            }

            if !snapshot.hasAnyAccess {
                placeholder("Open Up Next to Allow Access")
            } else if visible.isEmpty {
                placeholder("No Upcoming Events")
            } else {
                rows
                if let mapItem, let coord = mapItem.coordinate {
                    EventMapView(latitude: coord.lat, longitude: coord.lon)
                        .frame(height: family == .app ? 140 : 110)
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                        .padding(.top, 4)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var header: some View {
        HStack(spacing: 6) {
            CalendarGlyph()
            Text("UP NEXT")
                .font(.system(size: 13, weight: .semibold))
                .tracking(0.6)
                .foregroundStyle(widgetGray)
            Spacer(minLength: 0)
        }
    }

    private var rows: some View {
        VStack(alignment: .leading, spacing: family == .small ? 8 : 12) {
            ForEach(Array(visible.enumerated()), id: \.element.id) { index, item in
                AgendaRowView(
                    item: item,
                    style: family.rowStyle(index: index)
                )
            }
        }
    }

    private func placeholder(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 15))
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
            .multilineTextAlignment(.center)
    }
}

enum AgendaLayout {
    case small, medium, large, app

    var limit: Int {
        switch self {
        case .small: return 1
        case .medium: return 2
        case .large: return 6
        case .app: return 40
        }
    }

    var showsMap: Bool {
        self == .large || self == .app
    }

    func rowStyle(index: Int) -> AgendaRowStyle {
        switch self {
        case .small:
            return .hero
        case .medium:
            return index == 0 ? .hero : .secondary
        case .large, .app:
            return index == 0 ? .hero : .secondary
        }
    }
}

enum AgendaRowStyle {
    case hero
    case secondary
}

struct AgendaRowView: View {
    var item: AgendaItem
    var style: AgendaRowStyle

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            timeColumn
            glyph
            detail
        }
    }

    private var timeColumn: some View {
        VStack(alignment: .trailing, spacing: 1) {
            Text(item.leadingTime)
            if item.day == .tomorrow, !item.isAllDay, item.leadingTime == "Tomorrow" {
                Text(item.timeLabel)
            }
        }
        .font(.system(size: 13))
        .foregroundStyle(widgetGray)
        .multilineTextAlignment(.trailing)
        .frame(width: 72, alignment: .trailing)
    }

    @ViewBuilder
    private var glyph: some View {
        if item.kind == .reminder {
            Circle()
                .strokeBorder(item.color, lineWidth: 2)
                .frame(width: 22, height: 22)
                .padding(.top, 1)
        } else {
            RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                .fill(item.color)
                .frame(width: 4)
                .frame(minHeight: style == .hero ? 44 : 22)
        }
    }

    private var detail: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(item.title)
                .font(.system(size: style == .hero ? 17 : 16, weight: .semibold))
                .foregroundStyle(.primary)
                .lineLimit(style == .hero ? 2 : 1)

            if item.kind == .event, style == .hero, let end = item.endTimeLabel {
                Text("\(item.timeLabel) – \(end)")
                    .font(.system(size: 13))
                    .foregroundStyle(widgetGray)
            }

            if style == .hero, let location = item.location, !location.isEmpty {
                Text(location)
                    .font(.system(size: 13))
                    .foregroundStyle(widgetGray)
                    .lineLimit(1)
            }

            if item.kind == .reminder {
                Text(item.listName ?? "Reminders")
                    .font(.system(size: 13))
                    .foregroundStyle(widgetGray)
                    .lineLimit(1)
            }

            if let minutes = item.travelMinutes {
                HStack(spacing: 4) {
                    Image(systemName: "car.fill")
                        .font(.system(size: 11, weight: .semibold))
                    Text(travelLabel(minutes))
                        .font(.system(size: 13, weight: .regular))
                }
                .foregroundStyle(travelBlue)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func travelLabel(_ minutes: Int) -> String {
        if minutes < 1 { return "Less than 1 min travel" }
        if minutes == 1 { return "1 min travel" }
        return "\(minutes) min travel"
    }
}

struct CalendarGlyph: View {
    var body: some View {
        ZStack(alignment: .top) {
            RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                .fill(Color.white)
            VStack(spacing: 0) {
                Color(red: 1, green: 0.23, blue: 0.19)
                    .frame(height: 7)
                Spacer(minLength: 0)
            }
            .clipShape(RoundedRectangle(cornerRadius: 3.5, style: .continuous))
            VStack(spacing: 2) {
                Spacer().frame(height: 8)
                HStack(spacing: 2) {
                    ForEach(0..<3, id: \.self) { _ in
                        Circle().fill(Color.black.opacity(0.18)).frame(width: 2.5, height: 2.5)
                    }
                }
                HStack(spacing: 2) {
                    ForEach(0..<3, id: \.self) { _ in
                        Circle().fill(Color.black.opacity(0.18)).frame(width: 2.5, height: 2.5)
                    }
                }
            }
        }
        .frame(width: 18, height: 18)
        .overlay(
            RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                .stroke(Color.black.opacity(0.12), lineWidth: 0.5)
        )
    }
}

struct EventMapView: View {
    var latitude: Double
    var longitude: Double

    var body: some View {
        let coord = CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
        let region = MKCoordinateRegion(
            center: coord,
            span: MKCoordinateSpan(latitudeDelta: 0.012, longitudeDelta: 0.012)
        )
        Map(position: .constant(.region(region))) {
            Marker("", coordinate: coord)
        }
        .mapControlVisibility(.hidden)
        .disabled(true)
    }
}
