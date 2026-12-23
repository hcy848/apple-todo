import SwiftUI

enum Tab: String, CaseIterable {
    case todo = "待办"
    case focus = "专注"
    case habit = "习惯"
    case stats = "统计"
    case mine = "我的"

    var symbol: String {
        switch self {
        case .todo: return "checklist"
        case .focus: return "timer"
        case .habit: return "leaf.fill"
        case .stats: return "chart.bar.fill"
        case .mine: return "person.fill"
        }
    }
}

struct ContentView: View {
    @EnvironmentObject var store: Store
    @State private var tab: Tab = .todo
    @State private var syncStatus = ""
    @State private var showSyncToast = false

    private let timer = Timer.publish(every: 20, on: .main, in: .common).autoconnect()

    var body: some View {
        ZStack(alignment: .bottom) {
            Palette.soft(store.settings.themeColorIndex)
                .ignoresSafeArea()

            Group {
                switch tab {
                case .todo: TodoView()
                case .focus: FocusView()
                case .habit: HabitView()
                case .stats: StatsView()
                case .mine: SettingsView(syncStatus: $syncStatus, showToast: $showSyncToast)
                }
            }
            .environmentObject(store)
            .padding(.bottom, 92)

            dockBar
        }
        .onReceive(timer) { _ in autoSync() }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.willEnterForegroundNotification)) { _ in autoSync() }
        .onReceive(NotificationCenter.default.publisher(for: .startFocus)) { _ in
            withAnimation(.easeInOut(duration: 0.18)) { tab = .focus }
        }
        .overlay(alignment: .top) {
            if showSyncToast {
                Text(syncStatus)
                    .font(.caption.weight(.semibold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 16).padding(.vertical, 8)
                    .background(Palette.main(store.settings.themeColorIndex))
                    .clipShape(Capsule())
                    .padding(.top, 54)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .animation(.easeInOut, value: showSyncToast)
            }
        }
    }

    private func autoSync() {
        guard store.settings.autoSync,
              !store.settings.syncToken.isEmpty,
              !store.settings.syncCode.isEmpty else { return }
        SyncService.shared.sync(store: store) { result in
            switch result {
            case .success(let msg): syncStatus = msg
            case .failure(let msg): syncStatus = msg
            }
            showSyncToast = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) { showSyncToast = false }
        }
    }

    @ViewBuilder
    private var dockBar: some View {
        let main = Palette.main(store.settings.themeColorIndex)
        HStack(spacing: 0) {
            ForEach(Tab.allCases, id: \.self) { t in
                Button {
                    withAnimation(.easeInOut(duration: 0.18)) { tab = t }
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: t.symbol)
                            .font(.system(size: 20, weight: tab == t ? .semibold : .regular))
                        Text(t.rawValue)
                            .font(.system(size: 10, weight: tab == t ? .semibold : .regular))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .foregroundColor(tab == t ? main : .secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 8)
        .padding(.bottom, 4)
        .frame(maxWidth: 560)
        .overlay(
            Group {
                if #available(iOS 26.0, *) {
                    EmptyView()
                } else {
                    RoundedRectangle(cornerRadius: 22)
                        .stroke(Color.primary.opacity(0.08), lineWidth: 0.5)
                }
            }
        )
        .modifier(DockGlassModifier())
        .padding(.horizontal, 14)
        .padding(.bottom, 12)
    }
}

/// iOS 26+ 使用系统原生液态玻璃；iOS 18 及以下保持普通毛玻璃/纯色卡片
private struct DockGlassModifier: ViewModifier {
    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.glassEffect(.regular.interactive(), in: RoundedRectangle(cornerRadius: 24))
        } else {
            content
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22))
                .shadow(color: .black.opacity(0.06), radius: 12, y: 4)
        }
    }
}
