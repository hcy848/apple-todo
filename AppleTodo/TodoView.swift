import SwiftUI

struct TodoView: View {
    @EnvironmentObject var store: Store
    @State private var showAdd = false
    @State private var editing: TodoItem? = nil
    @State private var showStrictTip = false

    private var main: Color { Palette.main(store.settings.themeColorIndex) }
    private var activeTodos: [TodoItem] {
        store.todos.filter { !$0.deleted && !$0.completed }.sorted { $0.sortOrder < $1.sortOrder }
    }
    private var doneTodos: [TodoItem] {
        store.todos.filter { !$0.deleted && $0.completed }.sorted { $0.sortOrder < $1.sortOrder }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    // 学霸模式横幅（番茄ToDo 首页标志性元素）
                    Button {
                        showStrictTip = true
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "shield.lefthalf.filled")
                                .font(.title3)
                            Text(store.settings.strictMode ? "学霸模式已开启 · 专注更沉浸" : "点击开启学霸模式")
                                .font(.subheadline.weight(.medium))
                            Spacer()
                            Image(systemName: "chevron.right").font(.caption)
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, 16).padding(.vertical, 13)
                        .background(main)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                    }
                    .buttonStyle(.plain)

                    // 今日待办卡片列表
                    if activeTodos.isEmpty {
                        emptyCard
                    } else {
                        ForEach(activeTodos) { todo in
                            todoCard(todo)
                        }
                    }

                    if !doneTodos.isEmpty {
                        HStack {
                            Text("已完成 \(doneTodos.count)")
                                .font(.caption.weight(.semibold)).foregroundColor(.secondary)
                            Spacer()
                        }
                        .padding(.top, 6)
                        ForEach(doneTodos) { todo in
                            todoCard(todo)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
            }
            .navigationTitle("待办")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button { showAdd = true } label: {
                        Image(systemName: "plus.circle.fill").font(.title2).foregroundColor(main)
                    }
                }
            }
            .sheet(isPresented: $showAdd) {
                TodoEditView(todo: nil).environmentObject(store)
            }
            .sheet(item: $editing) { item in
                TodoEditView(todo: item).environmentObject(store)
            }
            .alert("学霸模式", isPresented: $showStrictTip) {
                Button("取消", role: .cancel) {}
                Button(store.settings.strictMode ? "关闭" : "开启") {
                    store.updateSettings { $0.strictMode.toggle() }
                }
            } message: {
                Text("开启后，专注期间离开应用会记录为打断并提示，帮助你更沉浸地专注。全部功能免费开放。")
            }
        }
    }

    private var emptyCard: some View {
        VStack(spacing: 10) {
            Image(systemName: "checklist").font(.system(size: 38)).foregroundColor(main.opacity(0.5))
            Text("还没有待办，点右上角 + 添加").font(.subheadline).foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 46)
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func todoCard(_ todo: TodoItem) -> some View {
        let minutes = todayMinutes(for: todo.id)
        let progress = progressOf(todo, minutes: minutes)
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 10) {
                Button {
                    var t = todo; t.completed.toggle()
                    store.updateTodo(t)
                } label: {
                    Image(systemName: todo.completed ? "checkmark.circle.fill" : "circle")
                        .font(.title2)
                        .foregroundColor(todo.completed ? main : .secondary)
                }
                .buttonStyle(.plain)

                VStack(alignment: .leading, spacing: 4) {
                    Text(todo.title)
                        .font(.headline)
                        .foregroundColor(todo.completed ? .secondary : .primary)
                        .strikethrough(todo.completed)
                    HStack(spacing: 6) {
                        Text(modeLabel(todo))
                            .font(.caption2.weight(.medium))
                            .foregroundColor(main)
                            .padding(.horizontal, 7).padding(.vertical, 3)
                            .background(Palette.soft(store.settings.themeColorIndex))
                            .clipShape(Capsule())
                        if todo.repeatRule != "none" {
                            Text(repeatLabel(todo.repeatRule))
                                .font(.caption2).foregroundColor(.secondary)
                        }
                        if progress > 0 {
                            Text("\(progress)%")
                                .font(.caption2.weight(.semibold)).foregroundColor(main)
                        }
                    }
                }
                Spacer()
                if !todo.completed {
                    Button {
                        NotificationCenter.default.post(name: .startFocus, object: nil, userInfo: ["todoId": todo.id])
                    } label: {
                        Text("开始")
                            .font(.caption.weight(.semibold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 14).padding(.vertical, 7)
                            .background(main)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            // 进度条
            if progress > 0 {
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Capsule().fill(main.opacity(0.12))
                        Capsule().fill(main).frame(width: g.size.width * CGFloat(min(progress, 100)) / 100)
                    }
                }
                .frame(height: 4)
            }
        }
        .padding(14)
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .contextMenu {
            Button { editing = todo } label: { Label("编辑", systemImage: "pencil") }
            Button(role: .destructive) { store.deleteTodo(todo.id) } label: { Label("删除", systemImage: "trash") }
        }
    }

    private func modeLabel(_ t: TodoItem) -> String {
        switch t.mode {
        case "countup": return "正计时"
        case "goal": return "定目标 \(t.goalMinutes)分钟"
        case "habit": return "习惯"
        default: return "\(t.minutes)分钟"
        }
    }
    private func repeatLabel(_ r: String) -> String {
        switch r { case "daily": return "每天"; case "weekly": return "每周"; case "monthly": return "每月"; default: return "" }
    }
    private func todayMinutes(for todoId: String) -> Int {
        let key = DateUtil.key()
        return store.sessions.filter { !$0.deleted && $0.todoId == todoId && $0.dateKey == key }.reduce(0) { $0 + $1.seconds / 60 }
    }
    private func progressOf(_ t: TodoItem, minutes: Int) -> Int {
        if t.mode == "goal" || t.mode == "habit" {
            let target = max(t.goalMinutes, 1)
            return min(100, minutes * 100 / target)
        }
        return 0
    }
}

// MARK: - 添加/编辑待办（番茄ToDo 风格：番茄钟/正计时/定目标/养习惯）

struct TodoEditView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let todo: TodoItem?

    @State private var title = ""
    @State private var note = ""
    @State private var mode = "pomodoro"
    @State private var minutes = 25
    @State private var goalMinutes = 40
    @State private var repeatRule = "none"
    @State private var colorIndex = 0

    private var main: Color { Palette.main(store.settings.themeColorIndex) }

    init(todo: TodoItem?) {
        self.todo = todo
        if let t = todo {
            _title = State(initialValue: t.title)
            _note = State(initialValue: t.note)
            _mode = State(initialValue: t.mode)
            _minutes = State(initialValue: t.minutes)
            _goalMinutes = State(initialValue: t.goalMinutes)
            _repeatRule = State(initialValue: t.repeatRule)
            _colorIndex = State(initialValue: t.colorIndex)
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("待办名称") {
                    TextField("例如：每日默读 35 分钟", text: $title)
                    TextField("备注（可选）", text: $note)
                }
                Section("计时模式") {
                    Picker("模式", selection: $mode) {
                        Text("番茄钟 · 倒计时").tag("pomodoro")
                        Text("正计时").tag("countup")
                        Text("定目标").tag("goal")
                        Text("养习惯").tag("habit")
                    }
                    .pickerStyle(.segmented)
                    if mode == "pomodoro" {
                        Stepper("专注时长：\(minutes) 分钟", value: $minutes, in: 1...180, step: 5)
                    } else if mode == "goal" || mode == "habit" {
                        Stepper("目标时长：\(goalMinutes) 分钟", value: $goalMinutes, in: 5...600, step: 5)
                    }
                }
                Section("重复") {
                    Picker("重复", selection: $repeatRule) {
                        Text("不重复").tag("none")
                        Text("每天").tag("daily")
                        Text("每周").tag("weekly")
                        Text("每月").tag("monthly")
                    }
                }
                Section("标签颜色") {
                    HStack(spacing: 12) {
                        ForEach(0..<Palette.colors.count, id: \.self) { i in
                            Circle().fill(Palette.main(i)).frame(width: 26, height: 26)
                                .overlay(
                                    Circle().stroke(Color.primary, lineWidth: colorIndex == i ? 2 : 0)
                                )
                                .onTapGesture { colorIndex = i }
                        }
                    }
                }
            }
            .navigationTitle(todo == nil ? "新建待办" : "编辑待办")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") { save() }.disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }

    private func save() {
        var t = todo ?? TodoItem()
        t.title = title.trimmingCharacters(in: .whitespaces)
        t.note = note
        t.mode = mode
        t.minutes = minutes
        t.goalMinutes = goalMinutes
        t.repeatRule = repeatRule
        t.colorIndex = colorIndex
        if todo == nil {
            t.createdAt = Date().timeIntervalSince1970
            t.sortOrder = store.todos.count
            store.addTodo(t)
        } else {
            store.updateTodo(t)
        }
        dismiss()
    }
}

extension Notification.Name {
    static let startFocus = Notification.Name("AppleTodoStartFocus")
}
