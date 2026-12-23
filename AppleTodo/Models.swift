import Foundation
import SwiftUI

// MARK: - 数据模型（记录级 LWW + 墓碑删除，便于双设备同步传播删除）

struct TodoItem: Codable, Identifiable {
    var id: String = UUID().uuidString
    var title: String = ""
    var note: String = ""
    var mode: String = "pomodoro"      // pomodoro | countup | goal | habit
    var minutes: Int = 25              // 专注时长（倒计时/番茄）；正计时为 0
    var goalMinutes: Int = 0           // 目标时长（定目标/习惯）
    var repeatRule: String = "none"    // none | daily | weekly | monthly
    var colorIndex: Int = 0
    var sortOrder: Int = 0
    var completed: Bool = false
    var createdAt: Double = 0
    var updatedAt: Double = Date().timeIntervalSince1970
    var deleted: Bool = false

    init() {}
    init(title: String = "", note: String = "", mode: String = "pomodoro",
         minutes: Int = 25, goalMinutes: Int = 0, repeatRule: String = "none",
         colorIndex: Int = 0, sortOrder: Int = 0, completed: Bool = false,
         createdAt: Double = 0) {
        self.title = title
        self.note = note
        self.mode = mode
        self.minutes = minutes
        self.goalMinutes = goalMinutes
        self.repeatRule = repeatRule
        self.colorIndex = colorIndex
        self.sortOrder = sortOrder
        self.completed = completed
        self.createdAt = createdAt
    }
}

struct FocusSession: Codable, Identifiable {
    var id: String = UUID().uuidString
    var todoId: String = ""
    var todoTitle: String = ""
    var mode: String = "pomodoro"
    var seconds: Int = 0
    var abandoned: Bool = false
    var dateKey: String = ""
    var startedAt: Double = 0
    var updatedAt: Double = Date().timeIntervalSince1970
    var deleted: Bool = false

    init() {}
    init(todoId: String = "", todoTitle: String = "", mode: String = "pomodoro",
         seconds: Int = 0, abandoned: Bool = false, dateKey: String = "",
         startedAt: Double = 0) {
        self.todoId = todoId
        self.todoTitle = todoTitle
        self.mode = mode
        self.seconds = seconds
        self.abandoned = abandoned
        self.dateKey = dateKey
        self.startedAt = startedAt
    }
}

struct HabitItem: Codable, Identifiable {
    var id: String = UUID().uuidString
    var name: String = ""
    var emoji: String = "✅"
    var colorIndex: Int = 0
    var targetPerDay: Int = 1
    var checkDates: [String] = []      // yyyy-MM-dd
    var createdAt: Double = 0
    var updatedAt: Double = Date().timeIntervalSince1970
    var deleted: Bool = false

    init() {}
}

struct StudyRoom: Codable, Identifiable {
    var id: String = UUID().uuidString
    var code: String = ""
    var name: String = ""
    var createdAt: Double = 0
    var updatedAt: Double = Date().timeIntervalSince1970
    var deleted: Bool = false

    init() {}
}

struct AppSettings: Codable {
    var themeColorIndex: Int = 0
    var pomodoroMinutes: Int = 25
    var shortBreakMinutes: Int = 5
    var longBreakMinutes: Int = 15
    var autoStartBreak: Bool = false
    var strictMode: Bool = false
    var soundEnabled: Bool = true
    var whiteNoise: String = "off"
    var midnightMode: Bool = false
    var syncToken: String = ""
    var syncCode: String = ""
    var autoSync: Bool = true
    var updatedAt: Double = Date().timeIntervalSince1970

    init() {}
}

struct AppSnapshot: Codable {
    var todos: [TodoItem] = []
    var sessions: [FocusSession] = []
    var habits: [HabitItem] = []
    var rooms: [StudyRoom] = []
    var settings: AppSettings = AppSettings()
    var savedAt: Double = 0

    init() {}
    init(todos: [TodoItem], sessions: [FocusSession], habits: [HabitItem],
         rooms: [StudyRoom], settings: AppSettings, savedAt: Double) {
        self.todos = todos
        self.sessions = sessions
        self.habits = habits
        self.rooms = rooms
        self.settings = settings
        self.savedAt = savedAt
    }
}

// MARK: - 主题配色（番茄ToDo 风格：番茄橙红主色 + 简洁浅底）

enum Palette {
    static let colors: [(name: String, main: Color, soft: Color)] = [
        ("番茄红", Color(red: 0.96, green: 0.34, blue: 0.25), Color(red: 0.96, green: 0.34, blue: 0.25).opacity(0.12)),
        ("暖橙",   Color(red: 0.98, green: 0.52, blue: 0.22), Color(red: 0.98, green: 0.52, blue: 0.22).opacity(0.12)),
        ("湖水蓝", Color(red: 0.20, green: 0.58, blue: 0.86), Color(red: 0.20, green: 0.58, blue: 0.86).opacity(0.12)),
        ("青竹绿", Color(red: 0.22, green: 0.68, blue: 0.48), Color(red: 0.22, green: 0.68, blue: 0.48).opacity(0.12)),
        ("丁香紫", Color(red: 0.58, green: 0.42, blue: 0.82), Color(red: 0.58, green: 0.42, blue: 0.82).opacity(0.12)),
        ("墨灰",   Color(red: 0.32, green: 0.34, blue: 0.38), Color(red: 0.32, green: 0.34, blue: 0.38).opacity(0.12))
    ]
    static func main(_ i: Int) -> Color { colors[clamp(i)].main }
    static func soft(_ i: Int) -> Color { colors[clamp(i)].soft }
    static func clamp(_ i: Int) -> Int { max(0, min(i, colors.count - 1)) }
}

enum DateUtil {
    static func key(_ d: Date = Date()) -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.timeZone = TimeZone.current
        return f.string(from: d)
    }
    static func dayStart(_ d: Date = Date()) -> Date {
        var c = Calendar.current.dateComponents([.year, .month, .day], from: d)
        c.hour = 0; c.minute = 0; c.second = 0
        return Calendar.current.date(from: c) ?? d
    }
    static func formatDuration(_ sec: Int) -> String {
        let h = sec / 3600, m = (sec % 3600) / 60, s = sec % 60
        if h > 0 { return String(format: "%d:%02d:%02d", h, m, s) }
        return String(format: "%02d:%02d", m, s)
    }
    static func formatMinutes(_ sec: Int) -> String {
        let m = sec / 60
        if m >= 60 { return String(format: "%d小时%d分", m / 60, m % 60) }
        return "\(m)分钟"
    }
}

// MARK: - 数据存储（本地持久化 + 合并）

final class Store: ObservableObject {
    @Published var todos: [TodoItem] = []
    @Published var sessions: [FocusSession] = []
    @Published var habits: [HabitItem] = []
    @Published var rooms: [StudyRoom] = []
    @Published var settings = AppSettings()

    private let fileURL: URL
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    init() {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        fileURL = dir.appendingPathComponent("appletodo_snapshot.json")
        load()
        seedIfEmpty()
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL),
              let snap = try? decoder.decode(AppSnapshot.self, from: data) else { return }
        todos = snap.todos
        sessions = snap.sessions
        habits = snap.habits
        rooms = snap.rooms
        settings = snap.settings
    }

    private func seedIfEmpty() {
        let now = Date().timeIntervalSince1970
        if todos.isEmpty && sessions.isEmpty && habits.isEmpty {
            let t1 = TodoItem(title: "每日默读 35 分钟", mode: "pomodoro", minutes: 35, sortOrder: 0, createdAt: now)
            let t2 = TodoItem(title: "考研英语模拟", mode: "pomodoro", minutes: 180, sortOrder: 1, createdAt: now)
            let t3 = TodoItem(title: "跑步锻炼", mode: "goal", goalMinutes: 40, repeatRule: "daily", sortOrder: 2, createdAt: now)
            let t4 = TodoItem(title: "每周读一本好书", mode: "habit", goalMinutes: 0, repeatRule: "weekly", sortOrder: 3, createdAt: now)
            todos = [t1, t2, t3, t4]
            save()
        }
    }

    func snapshot() -> AppSnapshot {
        AppSnapshot(todos: todos, sessions: sessions, habits: habits, rooms: rooms, settings: settings, savedAt: Date().timeIntervalSince1970)
    }

    func save() {
        let snap = snapshot()
        if let data = try? encoder.encode(snap) {
            try? data.write(to: fileURL, options: .atomic)
        }
    }

    /// 记录级 LWW 合并：同 id 取 updatedAt 更大者；墓碑删除也会合并过来
    func merge(_ other: AppSnapshot) {
        todos = mergeList(local: todos, remote: other.todos)
        sessions = mergeList(local: sessions, remote: other.sessions)
        habits = mergeList(local: habits, remote: other.habits)
        rooms = mergeList(local: rooms, remote: other.rooms)
        if other.settings.updatedAt > settings.updatedAt {
            let localSyncToken = settings.syncToken
            let localSyncCode = settings.syncCode
            settings = other.settings
            // 同步凭据属于本机，不被远端覆盖
            settings.syncToken = localSyncToken
            settings.syncCode = localSyncCode
        }
        // 压缩长期墓碑（保留 30 天）
        let cutoff = Date().timeIntervalSince1970 - 30 * 86400
        todos.removeAll { $0.deleted && $0.updatedAt < cutoff }
        sessions.removeAll { $0.deleted && $0.updatedAt < cutoff }
        habits.removeAll { $0.deleted && $0.updatedAt < cutoff }
        rooms.removeAll { $0.deleted && $0.updatedAt < cutoff }
        save()
        DispatchQueue.main.async { self.objectWillChange.send() }
    }

    private func mergeList<T: Codable & Identifiable>(local: [T], remote: [T]) -> [T]
        where T: LWWRecord, T.ID == String {
        var map: [String: T] = [:]
        for x in local { map[x.id] = x }
        for x in remote {
            if let cur = map[x.id] {
                if x.updatedAt > cur.updatedAt { map[x.id] = x }
            } else {
                map[x.id] = x
            }
        }
        return Array(map.values)
    }

    // 便捷操作
    func addTodo(_ t: TodoItem) { var x = t; x.updatedAt = Date().timeIntervalSince1970; todos.append(x); save() }
    func updateTodo(_ t: TodoItem) { var x = t; x.updatedAt = Date().timeIntervalSince1970; if let i = todos.firstIndex(where: { $0.id == x.id }) { todos[i] = x }; save() }
    func deleteTodo(_ id: String) { if let i = todos.firstIndex(where: { $0.id == id }) { todos[i].deleted = true; todos[i].updatedAt = Date().timeIntervalSince1970; save() } }
    func addSession(_ s: FocusSession) { var x = s; x.updatedAt = Date().timeIntervalSince1970; sessions.append(x); save() }
    func addHabit(_ h: HabitItem) { var x = h; x.updatedAt = Date().timeIntervalSince1970; habits.append(x); save() }
    func updateHabit(_ h: HabitItem) { var x = h; x.updatedAt = Date().timeIntervalSince1970; if let i = habits.firstIndex(where: { $0.id == x.id }) { habits[i] = x }; save() }
    func deleteHabit(_ id: String) { if let i = habits.firstIndex(where: { $0.id == id }) { habits[i].deleted = true; habits[i].updatedAt = Date().timeIntervalSince1970; save() } }
    func updateSettings(_ block: (inout AppSettings) -> Void) {
        block(&settings)
        settings.updatedAt = Date().timeIntervalSince1970
        save()
    }
}

protocol LWWRecord {
    var updatedAt: Double { get set }
}
extension TodoItem: LWWRecord {}
extension FocusSession: LWWRecord {}
extension HabitItem: LWWRecord {}
extension StudyRoom: LWWRecord {}
