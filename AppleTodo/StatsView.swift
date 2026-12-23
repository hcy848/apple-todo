import SwiftUI

struct StatsView: View {
    @EnvironmentObject var store: Store
    @State private var range = 0 // 0 周 / 1 月
    private var main: Color { Palette.main(store.settings.themeColorIndex) }
    private var valid: [FocusSession] { store.sessions.filter { !$0.deleted } }

    private var totalSeconds: Int { valid.filter { !$0.abandoned }.reduce(0) { $0 + $1.seconds } }
    private var todaySessions: [FocusSession] { valid.filter { $0.dateKey == DateUtil.key() } }
    private var todaySeconds: Int { todaySessions.filter { !$0.abandoned }.reduce(0) { $0 + $1.seconds } }
    private var abandonCount: Int { todaySessions.filter { $0.abandoned }.count }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    // 累计专注
                    VStack(alignment: .leading, spacing: 12) {
                        Text("累计专注").font(.headline)
                        HStack(alignment: .bottom) {
                            statCell("次数", "\(valid.filter { !$0.abandoned }.count)")
                            Spacer()
                            statCell("时长", DateUtil.formatMinutes(totalSeconds))
                            Spacer()
                            statCell("日均", DateUtil.formatMinutes(activeDaysAvg()))
                        }
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(.systemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 16))

                    // 今日专注
                    VStack(alignment: .leading, spacing: 12) {
                        Text("今日专注").font(.headline)
                        HStack(alignment: .bottom) {
                            statCell("次数", "\(todaySessions.filter { !$0.abandoned }.count)")
                            Spacer()
                            statCell("时长", DateUtil.formatMinutes(todaySeconds))
                            Spacer()
                            statCell("放弃", "\(abandonCount)")
                        }
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(.systemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 16))

                    // 专注时长分布（柱状图）
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("专注时长分布").font(.headline)
                            Spacer()
                            Picker("", selection: $range) {
                                Text("日").tag(0)
                                Text("周").tag(1)
                            }
                            .pickerStyle(.segmented).frame(width: 120)
                        }
                        barChart
                    }
                    .padding(16)
                    .background(Color(.systemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 16))

                    // 专注热力图
                    VStack(alignment: .leading, spacing: 10) {
                        Text("专注热力图").font(.headline)
                        heatmap
                    }
                    .padding(16)
                    .background(Color(.systemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 16))

                    // 历史记录
                    VStack(alignment: .leading, spacing: 10) {
                        Text("历史记录").font(.headline)
                        if valid.isEmpty {
                            Text("完成一次专注后即可查看记录").font(.caption).foregroundColor(.secondary)
                        } else {
                            ForEach(valid.sorted { $0.startedAt > $1.startedAt }.prefix(20)) { s in
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(s.todoTitle).font(.subheadline.weight(.medium))
                                        Text(s.dateKey).font(.caption2).foregroundColor(.secondary)
                                    }
                                    Spacer()
                                    Text(s.abandoned ? "放弃 · \(DateUtil.formatMinutes(s.seconds))" : DateUtil.formatMinutes(s.seconds))
                                        .font(.caption.weight(.semibold))
                                        .foregroundColor(s.abandoned ? .secondary : main)
                                }
                                .padding(.vertical, 4)
                                Divider()
                            }
                        }
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(.systemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                }
                .padding(.horizontal, 16).padding(.top, 8)
            }
            .navigationTitle("统计数据")
        }
    }

    private func statCell(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value).font(.title3.weight(.bold)).foregroundColor(main)
            Text(label).font(.caption).foregroundColor(.secondary)
        }
    }

    private func activeDaysAvg() -> Int {
        let days = Set(valid.filter { !$0.abandoned }.map { $0.dateKey })
        guard !days.isEmpty else { return 0 }
        return totalSeconds / days.count
    }

    // 柱状图：近 7 天（日）或近 5 周（周）
    private var barChart: some View {
        let bars: [(String, Int)] = range == 0 ? last7Days() : last5Weeks()
        let maxV = max(bars.map { $0.1 }.max() ?? 1, 1)
        return HStack(alignment: .bottom, spacing: 8) {
            ForEach(bars.indices, id: \.self) { idx in
                let label = bars[idx].0
                let val = bars[idx].1
                VStack(spacing: 5) {
                    Text(val > 0 ? "\(val / 60)m" : "")
                        .font(.system(size: 9)).foregroundColor(.secondary)
                    RoundedRectangle(cornerRadius: 5)
                        .fill(main.opacity(val > 0 ? 0.9 : 0.15))
                        .frame(height: max(6, CGFloat(val) / CGFloat(maxV) * 110))
                    Text(label).font(.caption2).foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .frame(height: 150)
    }

    private func last7Days() -> [(String, Int)] {
        var res: [(String, Int)] = []
        for i in (0..<7).reversed() {
            let d = Calendar.current.date(byAdding: .day, value: -i, to: Date())!
            let k = DateUtil.key(d)
            let sec = valid.filter { !$0.abandoned && $0.dateKey == k }.reduce(0) { $0 + $1.seconds }
            let f = DateFormatter(); f.dateFormat = "d"; f.locale = Locale(identifier: "zh_CN")
            res.append((f.string(from: d), sec))
        }
        return res
    }
    private func last5Weeks() -> [(String, Int)] {
        var res: [(String, Int)] = []
        let cal = Calendar.current
        for i in (0..<5).reversed() {
            let d = cal.date(byAdding: .weekOfYear, value: -i, to: Date())!
            let start = cal.dateInterval(of: .weekOfYear, for: d)?.start ?? d
            let end = cal.dateInterval(of: .weekOfYear, for: d)?.end ?? d
            let sec = valid.filter { !$0.abandoned && $0.startedAt >= start.timeIntervalSince1970 && $0.startedAt < end.timeIntervalSince1970 }.reduce(0) { $0 + $1.seconds }
            let f = DateFormatter(); f.dateFormat = "M/d"
            res.append((f.string(from: start), sec))
        }
        return res
    }

    // 近 12 周热力图
    private var heatmap: some View {
        let days = 84
        let cols = 12
        let perDay: [String: Int] = Dictionary(uniqueKeysWithValues:
            Dictionary(grouping: valid.filter { !$0.abandoned }, by: { $0.dateKey })
                .map { ($0.key, $0.value.reduce(0) { $0 + $1.seconds }) })
        return HStack(alignment: .top, spacing: 4) {
            ForEach(0..<cols, id: \.self) { c in
                VStack(spacing: 4) {
                    ForEach(0..<7, id: \.self) { r in
                        let idx = c * 7 + r
                        let d = Calendar.current.date(byAdding: .day, value: -(days - 1 - idx), to: Date())!
                        let k = DateUtil.key(d)
                        let sec = perDay[k] ?? 0
                        let alpha: Double = sec <= 0 ? 0.08 : min(1.0, 0.25 + Double(sec) / 7200.0 * 0.75)
                        RoundedRectangle(cornerRadius: 3)
                            .fill(main.opacity(alpha))
                            .frame(width: 14, height: 14)
                    }
                }
            }
            Spacer(minLength: 0)
        }
    }
}
