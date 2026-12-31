import SwiftUI

struct AgendaView: View {
    var snapshot: AgendaSnapshot
    var family: AgendaLayout
    var showsHeader: Bool = true

    private var visible: [AgendaItem] {
        Array(snapshot.items.prefix(family.limit))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if showsHeader {
                Text("UP NEXT")
                    .font(.system(size: 13, weight: .semibold))
                    .tracking(0.4)
                    .foregroundStyle(Color(red: 0.43, green: 0.43, blue: 0.45))
            }

            if !snapshot.hasAnyAccess {
                placeholder("Open Up Next to Allow Access")
            } else if visible.isEmpty {
                placeholder("No Upcoming Events")
            } else {
                agendaList
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    @ViewBuilder
    private var agendaList: some View {
        let rows = grouped(visible)
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                switch row {
                case .header(let title):
                    Text(title)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Color(red: 0.43, green: 0.43, blue: 0.45))
                        .padding(.top, 2)
                case .item(let item):
                    AgendaRowView(item: item, compact: family == .small || family == .medium)
                }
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

    private enum Row {
        case header(String)
        case item(AgendaItem)
    }

    private func grouped(_ items: [AgendaItem]) -> [Row] {
        var rows: [Row] = []
        var last: AgendaDay?
        for item in items {
            if item.day != last {
                if item.day == .tomorrow {
                    rows.append(.header("TOMORROW"))
                } else if item.day == .overdue {
                    rows.append(.header("OVERDUE"))
                }
                last = item.day
            }
            rows.append(.item(item))
        }
        return rows
    }
}

enum AgendaLayout {
    case small, medium, large, app

    var limit: Int {
        switch self {
        case .small: return 1
        case .medium: return 3
        case .large: return 8
        case .app: return 40
        }
    }
}

struct AgendaRowView: View {
    var item: AgendaItem
    var compact: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Text(item.isInProgress ? "Now" : item.timeLabel)
                .font(.system(size: compact ? 12 : 15, weight: .regular))
                .foregroundStyle(Color(red: 0.43, green: 0.43, blue: 0.45))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(width: compact ? 58 : 66, alignment: .trailing)

            if item.kind == .reminder {
                Circle()
                    .strokeBorder(item.color, lineWidth: 1.6)
                    .frame(width: 16, height: 16)
                    .padding(.top, 2)
            } else {
                RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                    .fill(item.color)
                    .frame(width: 3)
                    .frame(minHeight: compact ? 28 : 34)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(item.title)
                    .font(.system(size: compact ? 15 : 17, weight: .semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(compact ? 2 : 3)

                if let end = item.endTimeLabel, item.kind == .event, !compact {
                    Text("\(item.timeLabel) – \(end)")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                }

                if let location = item.location, !location.isEmpty, !compact {
                    Text(location)
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                if let minutes = item.travelMinutes {
                    Text(travelLabel(minutes))
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Color(red: 0.0, green: 0.48, blue: 1.0))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func travelLabel(_ minutes: Int) -> String {
        if minutes < 1 { return "Travel time less than a minute" }
        if minutes == 1 { return "1 min travel time" }
        return "\(minutes) min travel time"
    }
}
