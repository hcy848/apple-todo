import SwiftUI

struct HabitView: View {
    @EnvironmentObject var store: Store
    @State private var showAdd = false
    @State private var newName = ""
    @State private var newEmoji = "✅"
    private var main: Color { Palette.main(store.settings.themeColorIndex) }
    private var habits: [HabitItem] { store.habits.filter { !$0.deleted } }

    private let emojis = ["✅", "📖", "🏃", "💧", "🧘", "💪", "🎧", "🌱", "📝", "😴", "🍎", "☀️"]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    if habits.isEmpty {
                        VStack(spacing: 10) {
                            Image(systemName: "leaf.fill").font(.system(size: 38)).foregroundColor(main.opacity(0.5))
                            Text("还没有习惯，点右上角 + 创建").font(.subheadline).foregroundColor(.secondary)
                        }
                        .frame(maxWidth: .infinity).padding(.vertical, 50)
                        .background(Color(.systemBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                    } else {
                        ForEach(habits) { h in habitCard(h) }
                    }
                }
                .padding(.horizontal, 16).padding(.top, 8)
            }
            .navigationTitle("习惯打卡")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button { showAdd = true } label: {
                        Image(systemName: "plus.circle.fill").font(.title2).foregroundColor(main)
                    }
                }
            }
            .sheet(isPresented: $showAdd) {
                NavigationStack {
                    Form {
                        Section("习惯名称") { TextField("例如：每天喝水 8 杯", text: $newName) }
                        Section("图标") {
                            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: 12) {
                                ForEach(emojis, id: \.self) { e in
                                    Text(e).font(.title2)
                                        .frame(width: 40, height: 40)
                                        .background(newEmoji == e ? Palette.soft(store.settings.themeColorIndex) : Color.clear)
                                        .clipShape(RoundedRectangle(cornerRadius: 10))
                                        .onTapGesture { newEmoji = e }
                                }
                            }
                        }
                    }
                    .navigationTitle("新建习惯")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) { Button("取消") { showAdd = false } }
                        ToolbarItem(placement: .confirmationAction) {
                            Button("保存") {
                                var h = HabitItem()
                                h.name = newName.trimmingCharacters(in: .whitespaces)
                                h.emoji = newEmoji
                                h.createdAt = Date().timeIntervalSince1970
                                store.addHabit(h)
                                newName = ""; showAdd = false
                            }.disabled(newName.trimmingCharacters(in: .whitespaces).isEmpty)
                        }
                    }
                }
            }
        }
    }

    private func habitCard(_ h: HabitItem) -> some View {
        let key = DateUtil.key()
        let checked = h.checkDates.contains(key)
        let streak = streakOf(h)
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Text(h.emoji).font(.title)
                VStack(alignment: .leading, spacing: 3) {
                    Text(h.name).font(.headline)
                    Text("连续 \(streak) 天 · 累计 \(h.checkDates.count) 天")
                        .font(.caption).foregroundColor(.secondary)
                }
                Spacer()
                Button {
                    var x = h
                    if checked { x.checkDates.removeAll { $0 == key } }
                    else { x.checkDates.append(key) }
                    store.updateHabit(x)
                } label: {
                    Image(systemName: checked ? "checkmark.circle.fill" : "circle")
                        .font(.title2).foregroundColor(checked ? main : .secondary)
                }
                .buttonStyle(.plain)
            }
            // 最近 7 天打卡格
            HStack(spacing: 8) {
                ForEach(0..<7, id: \.self) { i in
                    let d = Calendar.current.date(byAdding: .day, value: i - 6, to: Date())!
                    let k = DateUtil.key(d)
                    let on = h.checkDates.contains(k)
                    VStack(spacing: 3) {
                        Text(weekday(d)).font(.caption2).foregroundColor(.secondary)
                        Circle().fill(on ? main : Color.primary.opacity(0.08))
                            .frame(width: 22, height: 22)
                            .overlay(Text("\(Calendar.current.component(.day, from: d))")
                                .font(.system(size: 9, weight: .semibold))
                                .foregroundColor(on ? .white : .secondary))
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(14)
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .contextMenu {
            Button(role: .destructive) { store.deleteHabit(h.id) } label: { Label("删除习惯", systemImage: "trash") }
        }
    }

    private func weekday(_ d: Date) -> String {
        let f = DateFormatter(); f.dateFormat = "EEE"; f.locale = Locale(identifier: "zh_CN")
        return f.string(from: d)
    }
    private func streakOf(_ h: HabitItem) -> Int {
        var count = 0
        var d = Date()
        while h.checkDates.contains(DateUtil.key(d)) {
            count += 1
            d = Calendar.current.date(byAdding: .day, value: -1, to: d) ?? Date(timeIntervalSince1970: 0)
            if count > 3650 { break }
        }
        return count
    }
}
