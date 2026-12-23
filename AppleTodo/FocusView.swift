import SwiftUI
import AVFoundation

struct FocusView: View {
    @EnvironmentObject var store: Store
    @State private var selectedTodoId: String = ""
    @State private var running = false
    @State private var elapsed: Int = 0
    @State private var totalSeconds: Int = 25 * 60
    @State private var isCountUp = false
    @State private var showFinish = false
    @State private var interrupted = false
    @State private var noisePlaying = false

    private let noise = NoisePlayer()
    private let tick = Timer.publish(every: 1, on: .main, in: .common).autoconnect()
    private var main: Color { Palette.main(store.settings.themeColorIndex) }

    private var currentTodo: TodoItem? {
        store.todos.first { $0.id == selectedTodoId && !$0.deleted }
    }
    private var displaySeconds: Int {
        if isCountUp { return elapsed }
        return max(0, totalSeconds - elapsed)
    }
    private var progress: Double {
        if isCountUp { return 0 }
        return totalSeconds > 0 ? Double(elapsed) / Double(totalSeconds) : 0
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 22) {
                // 任务选择
                Menu {
                    ForEach(store.todos.filter { !$0.deleted && !$0.completed }) { t in
                        Button {
                            selectedTodoId = t.id
                            configure(from: t)
                        } label: { Text(t.title) }
                    }
                } label: {
                    HStack(spacing: 6) {
                        Text(currentTodo?.title ?? "选择待办或自由专注")
                            .font(.headline).lineLimit(1)
                        Image(systemName: "chevron.down").font(.caption)
                    }
                    .foregroundColor(.primary)
                    .padding(.horizontal, 16).padding(.vertical, 10)
                    .background(Color(.systemBackground))
                    .clipShape(Capsule())
                }

                Spacer(minLength: 10)

                // 圆环计时器
                ZStack {
                    Circle().stroke(main.opacity(0.15), lineWidth: 16)
                    if !isCountUp {
                        Circle()
                            .trim(from: 0, to: min(progress, 1))
                            .stroke(main, style: StrokeStyle(lineWidth: 16, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                            .animation(.linear(duration: 0.5), value: progress)
                    } else {
                        Circle().stroke(main, lineWidth: 16).opacity(0.7)
                    }
                    VStack(spacing: 8) {
                        Text(DateUtil.formatDuration(displaySeconds))
                            .font(.system(size: 54, weight: .light, design: .rounded))
                            .monospacedDigit()
                        Text(running ? (isCountUp ? "正计时中" : "专注中") : "准备开始")
                            .font(.subheadline).foregroundColor(.secondary)
                        if isCountUp && (currentTodo?.mode == "goal" || currentTodo?.mode == "habit") {
                            Text("目标 \(currentTodo?.goalMinutes ?? 40) 分钟")
                                .font(.caption).foregroundColor(main)
                        }
                    }
                }
                .frame(width: 260, height: 260)
                .padding(.vertical, 10)

                // 控制按钮
                HStack(spacing: 22) {
                    if running {
                        Button("放弃") { abandon() }
                            .font(.subheadline.weight(.medium))
                            .foregroundColor(.secondary)
                            .frame(width: 72, height: 72)
                            .background(Color(.systemBackground))
                            .clipShape(Circle())
                        Button {
                            pause()
                        } label: {
                            Image(systemName: "pause.fill").font(.title)
                                .foregroundColor(.white)
                                .frame(width: 78, height: 78)
                                .background(main).clipShape(Circle())
                        }
                    } else {
                        Button {
                            start()
                        } label: {
                            Image(systemName: elapsed > 0 ? "play.fill" : "play.fill")
                                .font(.title)
                                .foregroundColor(.white)
                                .frame(width: 78, height: 78)
                                .background(main).clipShape(Circle())
                        }
                        if elapsed > 0 {
                            Button("完成") { finish(abandoned: false) }
                                .font(.subheadline.weight(.medium))
                                .foregroundColor(main)
                                .frame(width: 72, height: 72)
                                .background(Color(.systemBackground))
                                .clipShape(Circle())
                        }
                    }
                }
                .buttonStyle(.plain)

                // 白噪音
                HStack(spacing: 8) {
                    ForEach(["off", "白噪音", "雨声"], id: \.self) { n in
                        Button {
                            store.updateSettings { $0.whiteNoise = n }
                            applyNoise(n)
                        } label: {
                            Text(n == "off" ? "静音" : n)
                                .font(.caption.weight(.medium))
                                .foregroundColor(store.settings.whiteNoise == n ? .white : .secondary)
                                .padding(.horizontal, 12).padding(.vertical, 7)
                                .background(store.settings.whiteNoise == n ? main : Color(.systemBackground))
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }

                Spacer()
            }
            .padding()
            .navigationTitle("专注")
            .alert("本次专注已完成", isPresented: $showFinish) {
                Button("好", role: .cancel) {}
            } message: {
                Text("已记录 \(DateUtil.formatMinutes(elapsed))，继续保持！")
            }
            .alert("学霸模式提醒", isPresented: $interrupted) {
                Button("继续专注", role: .cancel) {}
                Button("放弃本次") { abandon() }
            } message: {
                Text("检测到你离开了专注页面，是否继续？")
            }
            .onReceive(tick) { _ in
                guard running else { return }
                elapsed += 1
                if !isCountUp && elapsed >= totalSeconds {
                    finish(abandoned: false)
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: .startFocus)) { notif in
                if let id = notif.userInfo?["todoId"] as? String,
                   let t = store.todos.first(where: { $0.id == id }) {
                    selectedTodoId = id
                    configure(from: t)
                }
                resetTimer()
                start()
            }
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.willResignActiveNotification)) { _ in
                if running && store.settings.strictMode { interrupted = true }
            }
            .onAppear {
                if selectedTodoId.isEmpty, let first = store.todos.first(where: { !$0.deleted && !$0.completed }) {
                    selectedTodoId = first.id
                    configure(from: first)
                } else if let t = currentTodo {
                    configure(from: t)
                }
                if store.settings.whiteNoise != "off" { applyNoise(store.settings.whiteNoise) }
            }
            .onDisappear { noise.stop() }
        }
    }

    private func configure(from t: TodoItem) {
        isCountUp = (t.mode == "countup" || t.mode == "goal" || t.mode == "habit")
        totalSeconds = max(t.minutes, 1) * 60
    }
    private func resetTimer() { running = false; elapsed = 0 }
    private func start() {
        running = true
        if store.settings.whiteNoise != "off" { applyNoise(store.settings.whiteNoise) }
    }
    private func pause() { running = false; noise.stop() }
    private func finish(abandoned: Bool) {
        running = false
        noise.stop()
        if elapsed >= 5 {
            var day = Date()
            if store.settings.midnightMode && Calendar.current.component(.hour, from: day) < 6 {
                day = Calendar.current.date(byAdding: .day, value: -1, to: day) ?? day
            }
            let s = FocusSession(todoId: selectedTodoId, todoTitle: currentTodo?.title ?? "自由专注",
                                 mode: currentTodo?.mode ?? "pomodoro", seconds: elapsed,
                                 abandoned: abandoned, dateKey: DateUtil.key(day), startedAt: Date().timeIntervalSince1970)
            store.addSession(s)
        }
        if !abandoned { showFinish = true }
        elapsed = 0
    }
    private func abandon() { finish(abandoned: true) }
    private func applyNoise(_ n: String) {
        if n == "off" { noise.stop(); noisePlaying = false; return }
        noise.play(kind: n)
        noisePlaying = true
    }
}

/// 轻量白噪音播放器：运行时生成循环缓冲，无需外部音频文件
private final class NoisePlayer {
    private var player: AVAudioPlayer?
    func play(kind: String) {
        stop()
        let sampleRate = 22050.0
        let count = Int(sampleRate * 3)
        var data = Data()
        var last: Float = 0
        for i in 0..<count {
            let white = Float.random(in: -1...1)
            let sample: Float
            if kind == "雨声" {
                last = last * 0.92 + white * 0.08
                sample = last * 1.6
            } else {
                sample = white * 0.18
            }
            var s = Int16(max(-1, min(1, sample)) * 16000)
            data.append(withUnsafeBytes(of: &s) { Data($0) })
        }
        let wav = makeWAV(pcm: data, sampleRate: Int(sampleRate), channels: 1, bits: 16)
        player = try? AVAudioPlayer(data: wav)
        player?.numberOfLoops = -1
        player?.volume = 0.35
        player?.play()
    }
    private func makeWAV(pcm: Data, sampleRate: Int, channels: Int, bits: Int) -> Data {
        var out = Data()
        let byteRate = sampleRate * channels * (bits / 8)
        let blockAlign = channels * (bits / 8)
        out.append("RIFF".data(using: .ascii)!)
        out.append(u32(UInt32(36 + pcm.count)))
        out.append("WAVE".data(using: .ascii)!)
        out.append("fmt ".data(using: .ascii)!)
        out.append(u32(16))
        out.append(u16(1))
        out.append(u16(UInt16(channels)))
        out.append(u32(UInt32(sampleRate)))
        out.append(u32(UInt32(byteRate)))
        out.append(u16(UInt16(blockAlign)))
        out.append(u16(UInt16(bits)))
        out.append("data".data(using: .ascii)!)
        out.append(u32(UInt32(pcm.count)))
        out.append(pcm)
        return out
    }
    private func u16(_ v: UInt16) -> Data { var x = v.littleEndian; return Data(withUnsafeBytes(of: &x) { Data($0) }) }
    private func u32(_ v: UInt32) -> Data { var x = v.littleEndian; return Data(withUnsafeBytes(of: &x) { Data($0) }) }
    func stop() { player?.stop(); player = nil }
}
