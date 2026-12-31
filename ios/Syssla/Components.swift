import SwiftUI
import SysslaCore

struct Dot: View {
    let color: Color

    var body: some View {
        Circle().fill(color).frame(width: 10, height: 10).accessibilityHidden(true)
    }
}

extension View {
    /// A list of cards on the app's background.
    func cards() -> some View {
        listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(Theme.background)
    }

    /// Settings, and optionally adding time by hand, in the navigation bar of a main screen.
    func mainToolbar(addsTime: Bool = false) -> some View {
        modifier(MainToolbar(addsTime: addsTime))
    }

    /// Shows a running timer above the tab bar. Tapping it goes to the Timer tab.
    func runningTimerBar() -> some View {
        safeAreaInset(edge: .bottom) { RunningTimerBar() }
    }

    /// Fades out the list behind a panel at the bottom, down to the edge of the screen.
    func fadesContentBehind() -> some View {
        background {
            LinearGradient(
                stops: [.init(color: Theme.background.opacity(0), location: 0),
                    .init(color: Theme.background, location: 0.4)],
                startPoint: .top, endPoint: .bottom
            )
            .padding(.top, -24)
            .ignoresSafeArea(edges: .bottom)
            .allowsHitTesting(false)
        }
    }
}

private struct MainToolbar: ViewModifier {
    let addsTime: Bool
    @State private var isAdding = false
    @State private var showsSettings = false
    @Environment(AmountLock.self) private var amounts

    func body(content: Content) -> some View {
        content
            .toolbar {
                if addsTime {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Add time by hand", systemImage: "plus") { isAdding = true }
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Settings", systemImage: "slider.horizontal.3") {
                        amounts.lock()
                        showsSettings = true
                    }
                }
            }
            .sheet(isPresented: $isAdding) { EntryEditor(entry: nil) }
            .sheet(isPresented: $showsSettings) { SettingsScreen() }
    }
}

private struct RunningTimerBar: View {
    @Environment(AppModel.self) private var model
    @AppStorage(RootView.tabSetting) private var tab = MainTab.timer

    var body: some View {
        if let timer = model.state.activeTimer {
            Button { tab = .timer } label: {
                HStack {
                    Text(model.state.name(of: timer.work)).font(.callout.weight(.semibold)).lineLimit(1)
                    Spacer()
                    Text(timer.start, style: .timer).font(.headline).monospacedDigit()
                        .multilineTextAlignment(.trailing)
                }
                .padding(.horizontal, 20)
                .frame(height: 52)
                .foregroundStyle(Theme.onOrange)
                .background(Theme.orange, in: .capsule)
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 12)
            .padding(.bottom, 8)
            .fadesContentBehind()
            .accessibilityHint("Opens the timer")
        }
    }
}
