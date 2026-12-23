import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var store: Store
    @Binding var syncStatus: String
    @Binding var showToast: Bool
    @State private var showRoomSheet = false
    @State private var roomCode = ""
    @State private var roomName = ""
    @State private var syncing = false
    private var main: Color { Palette.main(store.settings.themeColorIndex) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    // 头部：全免费标识
                    VStack(spacing: 8) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 18).fill(main)
                                .frame(width: 62, height: 62)
                            Image(systemName: "checkmark.circle.fill").font(.system(size: 32)).foregroundColor(.white)
                        }
                        Text("苹果todo").font(.title2.weight(.bold))
                        Text("全部功能免费 · 无会员 · 无广告").font(.caption).foregroundColor(main)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 20)
                    .background(Color(.systemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 16))

                    // 联网同步（本次重点）
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Label("联网双设备同步", systemImage: "icloud.and.arrow.up")
                                .font(.headline)
                            Spacer()
                            Text(store.settings.autoSync ? "自动" : "手动")
                                .font(.caption).foregroundColor(main)
                        }
                        Text("不用 iCloud：两台设备填相同的 GitHub Token 与同步码，即可联网自动同步待办、专注记录、习惯与设置。")
                            .font(.caption).foregroundColor(.secondary)
                        TextField("GitHub Token（需勾选 gist 权限）", text: Binding(
                            get: { store.settings.syncToken },
                            set: { v in store.updateSettings { $0.syncToken = v } }
                        ))
                        .textFieldStyle(.roundedBorder).textInputAutocapitalization(.never).autocorrectionDisabled()
                        TextField("同步码（两台设备填一样的，如 mytodo2026）", text: Binding(
                            get: { store.settings.syncCode },
                            set: { v in store.updateSettings { $0.syncCode = v } }
                        ))
                        .textFieldStyle(.roundedBorder).textInputAutocapitalization(.never).autocorrectionDisabled()
                        Toggle("自动同步（每 20 秒 + 进入前台）", isOn: Binding(
                            get: { store.settings.autoSync },
                            set: { v in store.updateSettings { $0.autoSync = v } }
                        ))
                        HStack {
                            Button {
                                syncNow()
                            } label: {
                                HStack {
                                    Image(systemName: "arrow.triangle.2.circlepath")
                                    Text(syncing ? "同步中..." : "立即同步")
                                }
                                .font(.subheadline.weight(.semibold)).foregroundColor(.white)
                                .padding(.horizontal, 16).padding(.vertical, 9)
                                .background(main).clipShape(Capsule())
                            }
                            .disabled(syncing)
                            Spacer()
                            if !syncStatus.isEmpty {
                                Text(syncStatus).font(.caption).foregroundColor(.secondary).lineLimit(2)
                            }
                        }
                    }
                    .padding(16)
                    .background(Color(.systemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 16))

                    // 番茄钟设置
                    VStack(alignment: .leading, spacing: 10) {
                        Text("番茄钟设置").font(.headline)
                        Stepper("专注时长：\(store.settings.pomodoroMinutes) 分钟", value: Binding(
                            get: { store.settings.pomodoroMinutes },
                            set: { v in store.updateSettings { $0.pomodoroMinutes = v } }
                        ), in: 5...120, step: 5)
                        Stepper("短休息：\(store.settings.shortBreakMinutes) 分钟", value: Binding(
                            get: { store.settings.shortBreakMinutes },
                            set: { v in store.updateSettings { $0.shortBreakMinutes = v } }
                        ), in: 1...30)
                        Stepper("长休息：\(store.settings.longBreakMinutes) 分钟", value: Binding(
                            get: { store.settings.longBreakMinutes },
                            set: { v in store.updateSettings { $0.longBreakMinutes = v } }
                        ), in: 5...60, step: 5)
                        Toggle("学霸模式（离开提醒）", isOn: Binding(
                            get: { store.settings.strictMode },
                            set: { v in store.updateSettings { $0.strictMode = v } }
                        ))
                        Toggle("提示音与音效", isOn: Binding(
                            get: { store.settings.soundEnabled },
                            set: { v in store.updateSettings { $0.soundEnabled = v } }
                        ))
                        Toggle("午夜模式（凌晨计入前一天）", isOn: Binding(
                            get: { store.settings.midnightMode },
                            set: { v in store.updateSettings { $0.midnightMode = v } }
                        ))
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(.systemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 16))

                    // 主题色
                    VStack(alignment: .leading, spacing: 10) {
                        Text("主题色").font(.headline)
                        HStack(spacing: 12) {
                            ForEach(0..<Palette.colors.count, id: \.self) { i in
                                VStack(spacing: 4) {
                                    Circle().fill(Palette.main(i)).frame(width: 30, height: 30)
                                        .overlay(Circle().stroke(Color.primary, lineWidth: store.settings.themeColorIndex == i ? 2 : 0))
                                        .onTapGesture { store.updateSettings { $0.themeColorIndex = i } }
                                    Text(Palette.colors[i].name).font(.system(size: 9)).foregroundColor(.secondary)
                                }
                            }
                        }
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(.systemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 16))

                    // 自习室
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Label("番茄自习室", systemImage: "person.3.fill").font(.headline)
                            Spacer()
                            Button("加入 / 创建") { showRoomSheet = true }
                                .font(.caption.weight(.semibold)).foregroundColor(main)
                        }
                        Text("通过加入码与好友一起专注；自习室信息随同步码在多设备共享。")
                            .font(.caption).foregroundColor(.secondary)
                        ForEach(store.rooms.filter { !$0.deleted }) { r in
                            HStack {
                                Image(systemName: "door.left.hand.open").foregroundColor(main)
                                VStack(alignment: .leading) {
                                    Text(r.name).font(.subheadline.weight(.medium))
                                    Text("加入码：\(r.code)").font(.caption2).foregroundColor(.secondary)
                                }
                                Spacer()
                                Button("退出") { if let i = store.rooms.firstIndex(where: { $0.id == r.id }) { store.rooms[i].deleted = true; store.save() } }
                                    .font(.caption).foregroundColor(.secondary)
                            }
                            .padding(.top, 4)
                        }
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(.systemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                }
                .padding(.horizontal, 16).padding(.top, 8)
            }
            .navigationTitle("我的")
            .sheet(isPresented: $showRoomSheet) {
                NavigationStack {
                    Form {
                        Section("自习室名称") { TextField("例如：考研自习室", text: $roomName) }
                        Section("加入码") { TextField("输入已有加入码，或留空自动创建", text: $roomCode) }
                    }
                    .navigationTitle("番茄自习室")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) { Button("取消") { showRoomSheet = false } }
                        ToolbarItem(placement: .confirmationAction) {
                            Button("确定") {
                                var r = StudyRoom()
                                r.name = roomName.isEmpty ? "自习室" : roomName
                                r.code = roomCode.isEmpty ? String(format: "%06d", Int.random(in: 100000...999999)) : roomCode
                                r.createdAt = Date().timeIntervalSince1970
                                store.rooms.append(r); store.save()
                                roomName = ""; roomCode = ""; showRoomSheet = false
                            }
                        }
                    }
                }
            }
        }
    }

    private func syncNow() {
        syncing = true
        SyncService.shared.sync(store: store) { result in
            syncing = false
            switch result {
            case .success(let msg): syncStatus = msg
            case .failure(let msg): syncStatus = msg
            }
            showToast = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) { showToast = false }
        }
    }
}
