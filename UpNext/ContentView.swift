import SwiftUI

struct ContentView: View {
    @StateObject private var model = AgendaModel()

    var body: some View {
        NavigationStack {
            Group {
                if model.requesting && !model.snapshot.hasAccess {
                    ProgressView()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if model.needsPermission {
                    PermissionView(requesting: model.requesting) {
                        Task { await model.requestPermissions() }
                    }
                } else {
                    ScrollView {
                        AgendaView(snapshot: model.snapshot, layout: .tall)
                            .frame(maxWidth: 440)
                            .background(AgendaView.card)
                            .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                            .padding(.horizontal, 8)
                            .padding(.top, 12)
                            .frame(maxWidth: .infinity)
                    }
                    .refreshable { await model.refresh() }
                }
            }
            .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
            .navigationTitle("Up Next")
            .navigationBarTitleDisplayMode(.inline)
            .safeAreaInset(edge: .bottom) {
                if !model.needsPermission {
                    Text("Add the Up Next widget from the Home Screen.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(.bar)
                }
            }
        }
        .task { await model.start() }
    }
}

private struct PermissionView: View {
    var requesting: Bool
    var onAllow: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Spacer()
            Image(systemName: "calendar.badge.clock")
                .font(.system(size: 48))
                .foregroundStyle(Color.accentColor)
            Text("Calendar and Reminders")
                .font(.title2.weight(.semibold))
            Text("Up Next reads timed events for today and tomorrow, plus reminders with a due time, the same mix the iOS 13 widget used.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 24)
            Button(action: onAllow) {
                if requesting {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                } else {
                    Text("Allow Access")
                        .frame(maxWidth: .infinity)
                }
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .padding(.horizontal, 32)
            .disabled(requesting)
            Spacer()
        }
    }
}

@MainActor
final class AgendaModel: ObservableObject {
    @Published var snapshot = AgendaSnapshot()
    @Published var requesting = true

    var needsPermission: Bool {
        !snapshot.hasAccess
    }

    func start() async {
        await requestPermissions()
        if snapshot.hasAccess { return }
        try? await Task.sleep(nanoseconds: 500_000_000)
        await refresh()
    }

    func requestPermissions() async {
        requesting = true
        await AgendaService.requestAccess()
        requesting = false
        await refresh()
    }

    func refresh() async {
        #if DEBUG && targetEnvironment(simulator)
        await AgendaService.seedSampleDataIfNeeded()
        #endif
        snapshot = await AgendaService.load(mapSize: CGSize(width: 360, height: 140))
        AgendaService.reloadWidgets()
    }
}
