import SwiftUI
import UniformTypeIdentifiers
import UserNotifications

struct NotificationLogItem: Codable, Identifiable {
    let id: UUID
    let date: Date
    let kind: String
    let title: String
    let detail: String
    var isRead: Bool? = nil

    var isUnread: Bool { !(isRead ?? false) }
}

final class StudyReminderManager: ObservableObject {
    @Published var isEnabled: Bool {
        didSet { UserDefaults.standard.set(isEnabled, forKey: "study_reminder_enabled") }
    }
    @Published var reminderTime: Date {
        didSet {
            let comps = Calendar.current.dateComponents([.hour, .minute], from: reminderTime)
            UserDefaults.standard.set(comps.hour ?? 20, forKey: "study_reminder_hour")
            UserDefaults.standard.set(comps.minute ?? 30, forKey: "study_reminder_minute")
        }
    }
    @Published var permissionDenied: Bool = false
    @Published var statusMessage: String = ""
    @Published var logs: [NotificationLogItem] = []
    @Published var authStatusText: String = "Đang kiểm tra..."
    @Published var pendingSummary: String = "Đang kiểm tra..."
    @Published var deliveredCount: Int = 0
    @Published var hasUnreadError: Bool = false

    private let notificationID = "lexinote.daily.study.reminder"
    private let logsKey = "lexinote_reminder_logs_v1"

    init() {
        self.isEnabled = UserDefaults.standard.bool(forKey: "study_reminder_enabled")
        let hour = UserDefaults.standard.object(forKey: "study_reminder_hour") as? Int ?? 20
        let minute = UserDefaults.standard.object(forKey: "study_reminder_minute") as? Int ?? 30
        var comps = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        comps.hour = hour
        comps.minute = minute
        self.reminderTime = Calendar.current.date(from: comps) ?? Date()
        loadLogs()
        refreshDiagnostics()
    }

    private func loadLogs() {
        guard let data = UserDefaults.standard.data(forKey: logsKey),
              let decoded = try? JSONDecoder().decode([NotificationLogItem].self, from: data) else {
            return
        }
        self.logs = decoded
    }

    var unreadCount: Int {
        logs.filter { $0.isUnread }.count
    }

    private func saveLogs() {
        if let data = try? JSONEncoder().encode(logs) {
            UserDefaults.standard.set(data, forKey: logsKey)
        }
    }

    private func appendLog(kind: String, title: String, detail: String) {
        let item = NotificationLogItem(id: UUID(), date: Date(), kind: kind, title: title, detail: detail, isRead: false)
        logs.insert(item, at: 0)
        if logs.count > 40 {
            logs = Array(logs.prefix(40))
        }
        if kind == "Lỗi" {
            hasUnreadError = true
        }
        saveLogs()
    }

    func markAsRead(_ id: UUID) {
        if let idx = logs.firstIndex(where: { $0.id == id }) {
            logs[idx].isRead = true
            saveLogs()
        }
    }

    func markAllAsRead() {
        for idx in logs.indices {
            logs[idx].isRead = true
        }
        hasUnreadError = false
        saveLogs()
    }

    func clearLogs() {
        logs = []
        hasUnreadError = false
        UserDefaults.standard.removeObject(forKey: logsKey)
    }

    func markViewed() {
        hasUnreadError = false
    }

    func refreshDiagnostics() {
        let center = UNUserNotificationCenter.current()
        center.getNotificationSettings { settings in
            DispatchQueue.main.async {
                switch settings.authorizationStatus {
                case .authorized:
                    self.authStatusText = "Đã cấp quyền"
                    self.permissionDenied = false
                case .provisional:
                    self.authStatusText = "Tạm thời (Provisional)"
                    self.permissionDenied = false
                case .denied:
                    self.authStatusText = "Bị từ chối (Tắt trong Cài đặt iPhone)"
                    self.permissionDenied = true
                case .notDetermined:
                    self.authStatusText = "Chưa hỏi quyền"
                default:
                    self.authStatusText = "Không xác định"
                }
            }
        }
        center.getPendingNotificationRequests { reqs in
            DispatchQueue.main.async {
                if let daily = reqs.first(where: { $0.identifier == self.notificationID }),
                   let cal = daily.trigger as? UNCalendarNotificationTrigger,
                   let next = cal.nextTriggerDate() {
                    let df = DateFormatter()
                    df.dateFormat = "HH:mm dd/MM"
                    self.pendingSummary = "Đang chờ nhắc lúc \(df.string(from: next)) (tổng \(reqs.count) lịch)"
                } else if !reqs.isEmpty {
                    self.pendingSummary = "Có \(reqs.count) lịch chờ (không có lịch hằng ngày)"
                } else {
                    self.pendingSummary = "Không có lịch nhắc nào đang chờ"
                }
            }
        }
        center.getDeliveredNotifications { delivered in
            DispatchQueue.main.async {
                self.deliveredCount = delivered.count
                for notif in delivered {
                    let req = notif.request
                    let d = notif.date
                    let exists = self.logs.contains { $0.kind == "Đã nhận" && abs($0.date.timeIntervalSince(d)) < 2 && $0.title == req.content.title }
                    if !exists {
                        self.appendLog(kind: "Đã nhận", title: req.content.title, detail: req.content.body)
                    }
                }
            }
        }
    }

    func exportDiagnosticsText() -> String {
        let df = DateFormatter()
        df.dateFormat = "dd/MM HH:mm:ss"
        var lines = [
            "=== LexiNote Notification Diagnostics ===",
            "Bật nhắc học: \(isEnabled ? "BẬT" : "TẮT")",
            "Quyền iOS: \(authStatusText)",
            "Lịch đang chờ: \(pendingSummary)",
            "Đã hiển thị trên iPhone: \(deliveredCount)",
            "Thông báo trạng thái: \(statusMessage.isEmpty ? "Không có" : statusMessage)",
            "--- Nhật ký (\(logs.count) mục) ---"
        ]
        for log in logs.prefix(20) {
            lines.append("[\(df.string(from: log.date))] [\(log.kind)] \(log.title) — \(log.detail)")
        }
        return lines.joined(separator: "\n")
    }

    func setEnabled(_ enabled: Bool, plan: DailyStudyPlan) {
        isEnabled = enabled
        statusMessage = ""
        if enabled {
            requestAndSchedule(plan: plan)
        } else {
            UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [notificationID])
            permissionDenied = false
            appendLog(kind: "Đã tắt", title: "Tắt nhắc học hằng ngày", detail: "Đã hủy lịch thông báo đang chờ.")
            refreshDiagnostics()
        }
    }

    func requestAndSchedule(plan: DailyStudyPlan) {
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, err in
            DispatchQueue.main.async {
                if let err = err {
                    self.appendLog(kind: "Lỗi", title: "Lỗi xin quyền thông báo", detail: err.localizedDescription)
                }
                if granted {
                    self.permissionDenied = false
                    self.scheduleDaily(plan: plan)
                } else {
                    self.permissionDenied = true
                    self.isEnabled = false
                    self.statusMessage = "iPhone đang tắt quyền thông báo cho LexiNote."
                    self.appendLog(kind: "Lỗi", title: "Chưa có quyền thông báo", detail: "Người dùng từ chối hoặc iPhone đang tắt quyền thông báo.")
                    self.refreshDiagnostics()
                }
            }
        }
    }

    func refreshScheduleIfNeeded(plan: DailyStudyPlan) {
        guard isEnabled else {
            refreshDiagnostics()
            return
        }
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            DispatchQueue.main.async {
                if settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional {
                    self.permissionDenied = false
                    self.scheduleDaily(plan: plan)
                } else {
                    self.permissionDenied = true
                    self.appendLog(kind: "Lỗi", title: "Mất quyền thông báo", detail: "Trạng thái quyền hiện tại: \(settings.authorizationStatus.rawValue)")
                    self.refreshDiagnostics()
                }
            }
        }
    }

    private func scheduleDaily(plan: DailyStudyPlan) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [notificationID])

        let content = UNMutableNotificationContent()
        content.title = "LexiNote • Đến giờ học tiếng Anh!"
        content.body = plan.notificationBody
        content.sound = .default

        let comps = Calendar.current.dateComponents([.hour, .minute], from: reminderTime)
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: true)
        let request = UNNotificationRequest(identifier: notificationID, content: content, trigger: trigger)
        center.add(request) { err in
            DispatchQueue.main.async {
                if let err = err {
                    self.statusMessage = "Không đặt được lịch: \(err.localizedDescription)"
                    self.appendLog(kind: "Lỗi", title: "Đặt lịch nhắc thất bại", detail: err.localizedDescription)
                } else {
                    let h = comps.hour ?? 20
                    let m = comps.minute ?? 30
                    let msg = String(format: "Đã hẹn nhắc lúc %02d:%02d hằng ngày.", h, m)
                    self.statusMessage = msg
                    self.appendLog(kind: "Đã lên lịch", title: content.title, detail: "\(msg) Nội dung: \(plan.notificationBody)")
                }
                self.refreshDiagnostics()
            }
        }
    }

    func sendTestNotification(plan: DailyStudyPlan) {
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
            DispatchQueue.main.async {
                guard granted else {
                    self.permissionDenied = true
                    self.statusMessage = "Cần cấp quyền thông báo trong Cài đặt iPhone."
                    self.appendLog(kind: "Lỗi", title: "Gửi thử thất bại", detail: "iPhone chưa cấp quyền thông báo cho LexiNote.")
                    self.refreshDiagnostics()
                    return
                }
                self.permissionDenied = false
                let content = UNMutableNotificationContent()
                content.title = "LexiNote • Gợi ý học hôm nay"
                content.body = plan.notificationBody
                content.sound = .default
                let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 5, repeats: false)
                let req = UNNotificationRequest(identifier: "lexinote.test.reminder", content: content, trigger: trigger)
                center.add(req) { err in
                    DispatchQueue.main.async {
                        if let err = err {
                            self.statusMessage = "Lỗi gửi thử: \(err.localizedDescription)"
                            self.appendLog(kind: "Lỗi", title: "Lỗi gửi thông báo thử", detail: err.localizedDescription)
                        } else {
                            self.statusMessage = "Đã gửi thông báo thử — sẽ hiện sau 5 giây (hãy thoát ra màn hình chính để xem)."
                            self.appendLog(kind: "Đã gửi thử", title: content.title, detail: plan.notificationBody)
                        }
                        self.refreshDiagnostics()
                    }
                }
            }
        }
    }
}

struct LiveWaveformView: View {
    let levels: [Float]
    let color: Color

    var body: some View {
        HStack(spacing: 3) {
            ForEach(Array(levels.enumerated()), id: \.offset) { _, lvl in
                RoundedRectangle(cornerRadius: 2)
                    .fill(color)
                    .frame(width: 4, height: max(4, CGFloat(lvl) * 26))
            }
        }
        .frame(height: 28)
        .animation(.easeOut(duration: 0.08), value: levels)
    }
}

struct PronunciationResultDetailsView: View {
    @ObservedObject var checker: PronunciationChecker
    let target: String
    let pal: ThemePalette

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if checker.isAnalyzingAI {
                HStack(spacing: 6) {
                    ProgressView()
                        .scaleEffect(0.75)
                    Text("AI đang nghe kỹ từng âm & âm cuối...")
                        .font(.caption)
                        .foregroundColor(pal.accent)
                }
            }

            if checker.aiJudged {
                HStack(spacing: 6) {
                    Label(checker.engineBadge ?? "AI Chấm Khắt Khe", systemImage: "waveform.badge.magnifyingglass")
                        .font(.caption2.bold())
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(pal.accent.opacity(0.14))
                        .foregroundColor(pal.accent)
                        .cornerRadius(6)
                    if let heard = checker.aiPhoneticHeard, !heard.isEmpty {
                        Text("Nghe thực tế: \(heard)")
                            .font(.caption2)
                            .foregroundColor(pal.muted)
                            .lineLimit(2)
                    }
                }
            }

            if let wrong = checker.wrongSoundsSummary, !wrong.isEmpty {
                Text("Âm cần sửa: \(wrong)")
                    .font(.caption.bold())
                    .foregroundColor(.red)
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.red.opacity(0.08))
                    .cornerRadius(8)
            }

            if let tip = checker.aiTipVi, !tip.isEmpty {
                Text("Khẩu hình miệng & lưỡi: \(tip)")
                    .font(.caption)
                    .foregroundColor(pal.ink)
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(pal.accent.opacity(0.08))
                    .cornerRadius(8)
            }

            if !checker.wordScores.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 5) {
                        ForEach(checker.wordScores) { ws in
                            Text("\(ws.word) · \(ws.score)%")
                                .font(.caption2.bold())
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(phonemeColor(ws.score).opacity(0.14))
                                .foregroundColor(phonemeColor(ws.score))
                                .cornerRadius(6)
                        }
                    }
                }
            }

            if !checker.phonemeScores.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 5) {
                        ForEach(checker.phonemeScores) { item in
                            Text("/\(item.phoneme)/ · \(item.statusLabel)")
                                .font(.caption2.bold())
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(phonemeStatusColor(item.status).opacity(0.14))
                                .foregroundColor(phonemeStatusColor(item.status))
                                .cornerRadius(6)
                        }
                    }
                }
            }

            if let missing = checker.missingEnding, !missing.isEmpty, (checker.matchScore ?? 0) >= 0.20 {
                let trimmed = target.trimmingCharacters(in: .whitespacesAndNewlines)
                if trimmed.lowercased().hasSuffix(missing.lowercased()) {
                    let stem = String(trimmed.dropLast(missing.count))
                    HStack(spacing: 0) {
                        Text(stem)
                            .foregroundColor(pal.green)
                        Text(missing)
                            .foregroundColor(.red)
                            .underline()
                    }
                    .font(.subheadline.bold())
                } else {
                    HStack(spacing: 4) {
                        Text(trimmed)
                            .foregroundColor(pal.green)
                        Text("(thiếu âm /\(missing)/)")
                            .foregroundColor(.red)
                    }
                    .font(.subheadline.bold())
                }
            }

            if !checker.wordDiffs.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 5) {
                        ForEach(checker.wordDiffs) { diff in
                            Text(diff.word)
                                .font(.caption2.bold())
                                .padding(.horizontal, 6)
                                .padding(.vertical, 3)
                                .background((diff.matched ? pal.green : Color.red).opacity(0.15))
                                .foregroundColor(diff.matched ? pal.green : .red)
                                .cornerRadius(6)
                        }
                    }
                }
            }

            if checker.hasRecordedAudio {
                Button {
                    checker.playLastRecording()
                } label: {
                    Label(
                        checker.isPlayingRecording ? "Đang phát giọng bạn..." : "Nghe lại giọng mình",
                        systemImage: checker.isPlayingRecording ? "stop.circle.fill" : "play.circle.fill"
                    )
                    .font(.caption.bold())
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(pal.accent.opacity(0.14))
                    .foregroundColor(pal.accent)
                    .cornerRadius(8)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func phonemeColor(_ score: Int) -> Color {
        if score >= 80 { return pal.green }
        if score >= 60 { return .orange }
        return .red
    }

    private func phonemeStatusColor(_ status: String) -> Color {
        switch status {
        case "ok": return pal.green
        case "blur": return .orange
        default: return .red
        }
    }
}

struct ContentView: View {
    @StateObject private var store = WordStore()
    @StateObject private var reminderManager = StudyReminderManager()
    @Environment(\.scenePhase) private var scenePhase
    @State private var selectedTab: Int = 0
    @State private var studyMode: StudyMode = .lesson
    @State private var showSettings: Bool = false

    var body: some View {
        let pal = store.palette
        TabView(selection: $selectedTab) {
            StudyTabView(studyMode: $studyMode, selectedTab: $selectedTab, showSettings: $showSettings, reminderManager: reminderManager)
                .tabItem { Label("Học tập", systemImage: "book.fill") }
                .tag(0)

            PhrasebookView(showSettings: $showSettings)
                .tabItem { Label("Mẫu câu", systemImage: "text.bubble.fill") }
                .tag(1)

            AIChatCoachView(showSettings: $showSettings)
                .tabItem { Label("Gia sư", systemImage: "sparkles") }
                .tag(2)

            PracticeTabView(selectedTab: $selectedTab, showSettings: $showSettings)
                .tabItem { Label("Luyện tập", systemImage: "target") }
                .tag(3)

            GrammarAndPhonicsTabView(showSettings: $showSettings)
                .tabItem { Label("Ngữ pháp", systemImage: "text.book.closed.fill") }
                .tag(4)
        }
        .environmentObject(store)
        .tint(pal.accent)
        .preferredColorScheme(store.selectedTheme.colorScheme)
        .sheet(isPresented: $showSettings) {
            SettingsView(reminderManager: reminderManager)
                .environmentObject(store)
                .preferredColorScheme(store.selectedTheme.colorScheme)
        }
        .onAppear {
            reminderManager.refreshScheduleIfNeeded(plan: store.dailyStudyPlan())
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                reminderManager.refreshScheduleIfNeeded(plan: store.dailyStudyPlan())
            }
        }
        .onChange(of: store.dailyReviewCount) { _, _ in
            reminderManager.refreshScheduleIfNeeded(plan: store.dailyStudyPlan())
        }
        .onChange(of: store.masteredIDs.count) { _, _ in
            reminderManager.refreshScheduleIfNeeded(plan: store.dailyStudyPlan())
        }
        .onOpenURL { url in
            if url.scheme == "tuvung1000",
               url.host == "speak",
               let comps = URLComponents(url: url, resolvingAgainstBaseURL: false),
               let idStr = comps.queryItems?.first(where: { $0.name == "id" })?.value,
               let id = Int(idStr) {
                studyMode = .lesson
                store.selectWord(id: id)
                selectedTab = 0
                SpeechSpeaker.shared.speak(store.currentWord.word, rate: SpeechSpeaker.normalRate)
            }
        }
    }
}

enum StudyMode: String, CaseIterable {
    case lesson = "Theo bài"
    case srs = "Ôn SRS"
    case random = "Ngẫu nhiên"
}

struct StudyTabView: View {
    @EnvironmentObject var store: WordStore
    @StateObject private var speaker = SpeechSpeaker.shared
    @StateObject private var checker = PronunciationChecker()
    @Binding var studyMode: StudyMode
    @Binding var selectedTab: Int
    @Binding var showSettings: Bool
    @ObservedObject var reminderManager: StudyReminderManager
    @State private var showDailyPlanCard: Bool = false
    @State private var showLessonPicker = false
    @State private var showNotificationCenter = false
    @State private var showMouthTips = false
    @State private var hideMeaningMode = false
    @State private var isRevealed = false

    private var pal: ThemePalette { store.palette }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 10) {
                    compactLessonAndGoalStrip

                    HStack(spacing: 8) {
                        Picker("Chế độ", selection: $studyMode) {
                            Text("Theo bài").tag(StudyMode.lesson)
                            Text("Ôn SRS (\(store.dueReviewWords.count))").tag(StudyMode.srs)
                            Text("Ngẫu nhiên").tag(StudyMode.random)
                        }
                        .pickerStyle(.segmented)

                        Button {
                            hideMeaningMode.toggle()
                            isRevealed = false
                        } label: {
                            Image(systemName: hideMeaningMode ? "eye.slash.fill" : "eye.fill")
                                .font(.subheadline.bold())
                                .foregroundColor(hideMeaningMode ? .white : pal.accent)
                                .padding(8)
                                .background(hideMeaningMode ? pal.accent : pal.card)
                                .overlay(RoundedRectangle(cornerRadius: 9).stroke(pal.border, lineWidth: 1))
                                .cornerRadius(9)
                        }
                        .accessibilityLabel("Ẩn hoặc hiện nghĩa")
                    }
                    .onChange(of: studyMode) { _, newMode in
                        checker.feedbackMessage = ""
                        checker.matchScore = nil
                        isRevealed = false
                        if newMode == .lesson, let first = store.currentLesson?.words.first {
                            store.lessonWordCursor = 0
                            store.currentWord = first
                        } else if newMode == .srs {
                            store.nextDueReviewWord()
                        } else if newMode == .random {
                            store.nextRandomWord()
                        }
                    }

                    if studyMode == .lesson, let lesson = store.currentLesson, store.lessonWordCursor == lesson.words.count - 1 {
                        let hasNext = store.currentLessonIndex + 1 < store.lessons.count
                        HStack {
                            Text("Đã tới từ cuối Bài \(lesson.id)!")
                                .font(.caption.bold())
                                .foregroundColor(pal.green)
                            Spacer()
                            if hasNext {
                                Button("Sang Bài \(lesson.id + 1) →") {
                                    checker.feedbackMessage = ""
                                    checker.matchScore = nil
                                    isRevealed = false
                                    store.selectLesson(at: store.currentLessonIndex + 1)
                                }
                                .font(.caption.bold())
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(pal.green)
                                .foregroundColor(.white)
                                .cornerRadius(8)
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(pal.green.opacity(0.14))
                        .cornerRadius(10)
                    }

                    dailyPlanBanner
                    wordCard
                    audioButtons
                    micButton

                    if !checker.feedbackMessage.isEmpty {
                        feedbackBanner
                    }

                    srsActionButtons
                }
                .padding(.horizontal)
                .padding(.vertical, 8)
            }
            .background(pal.bg.ignoresSafeArea())
            .onDisappear {
                checker.stopPlayback()
                if checker.isRecording {
                    checker.stopAndEvaluate()
                }
            }
            .navigationTitle("LexiNote")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(pal.bg, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        showSettings = true
                    } label: {
                        Image(systemName: "gearshape.fill")
                            .foregroundColor(pal.accent)
                    }
                    .accessibilityLabel("Cài đặt")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    HStack(spacing: 10) {
                        Button {
                            reminderManager.markViewed()
                            reminderManager.refreshDiagnostics()
                            showNotificationCenter = true
                        } label: {
                            let hasUnread = reminderManager.unreadCount > 0
                            Image(systemName: (reminderManager.hasUnreadError || hasUnread) ? "bell.badge.fill" : (reminderManager.isEnabled ? "bell.fill" : "bell"))
                                .foregroundColor(reminderManager.hasUnreadError ? .red : (hasUnread || reminderManager.isEnabled ? pal.accent : pal.muted))
                        }
                        .accessibilityLabel("Nhật ký thông báo")

                        HStack(spacing: 4) {
                            Image(systemName: "flame.fill").foregroundColor(.orange)
                            Text("\(store.streakCount) ngày").font(.caption.bold()).foregroundColor(pal.ink)
                        }
                    }
                }
            }
            .onDisappear {
                if checker.isRecording {
                    checker.stopAndEvaluate()
                }
                speaker.stop()
            }
            .sheet(isPresented: $showNotificationCenter) {
                NotificationCenterSheet(reminderManager: reminderManager) {
                    showNotificationCenter = false
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                        showSettings = true
                    }
                }
                .environmentObject(store)
                .preferredColorScheme(store.selectedTheme.colorScheme)
            }
            .sheet(isPresented: $showLessonPicker) {
                LessonPickerSheet(selectedMode: $studyMode)
                    .environmentObject(store)
                    .preferredColorScheme(store.selectedTheme.colorScheme)
            }
        }
    }

    private var compactLessonAndGoalStrip: some View {
        let totalToday = store.dailyNewCount + store.dailyReviewCount
        let progress = min(1.0, Double(totalToday) / Double(store.dailyTarget))
        let lessonTitle = store.currentLesson?.title ?? "Bài 1"
        let lessonCount = store.currentLesson?.words.count ?? 10

        return HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                Text(studyMode == .lesson ? "\(lessonTitle) (\(store.lessonWordCursor + 1)/\(lessonCount))" : studyMode.rawValue)
                    .font(.caption.bold())
                    .foregroundColor(pal.ink)
                    .lineLimit(1)
                HStack(spacing: 8) {
                    ProgressView(value: progress)
                        .tint(totalToday >= store.dailyTarget ? pal.green : pal.accent)
                        .frame(width: 90)
                    Text("Hôm nay \(totalToday)/\(store.dailyTarget)")
                        .font(.caption2.bold())
                        .foregroundColor(pal.muted)
                }
            }
            Spacer()
            Button {
                showLessonPicker = true
            } label: {
                Text("Chọn bài")
                    .font(.caption.bold())
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(pal.accent.opacity(0.14))
                    .foregroundColor(pal.accent)
                    .cornerRadius(9)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(pal.card)
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(pal.border, lineWidth: 1))
        .cornerRadius(12)
    }

    private var wordCard: some View {
        let item = store.currentWord
        let isMastered = store.masteredIDs.contains(item.id)
        let shouldMask = hideMeaningMode && !isRevealed

        return VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 6) {
                Text("#\(item.id)")
                    .font(.caption.bold())
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(pal.cardSub)
                    .foregroundColor(pal.muted)
                    .cornerRadius(6)

                Text(item.grammarTag)
                    .font(.caption.bold())
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(pal.accent.opacity(0.14))
                    .foregroundColor(pal.accent)
                    .cornerRadius(6)

                Spacer()

                Button {
                    store.toggleMastered(item.id)
                } label: {
                    Label(isMastered ? "Đã thuộc" : "Đánh dấu thuộc", systemImage: isMastered ? "checkmark.circle.fill" : "circle")
                        .font(.caption.bold())
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(isMastered ? pal.green.opacity(0.15) : pal.cardSub)
                        .foregroundColor(isMastered ? pal.green : pal.muted)
                        .cornerRadius(20)
                }
            }

            Text(item.word)
                .font(.system(size: 34, weight: .bold))
                .foregroundColor(pal.ink)

            if shouldMask {
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        isRevealed = true
                    }
                } label: {
                    VStack(spacing: 6) {
                        Image(systemName: "hand.tap.fill")
                            .font(.title3)
                        Text("Chạm để lật xem IPA, Đọc bồi & Nghĩa")
                            .font(.subheadline.bold())
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
                    .background(pal.cardSub)
                    .foregroundColor(pal.accent)
                    .cornerRadius(12)
                }
            } else {
                HStack(alignment: .center, spacing: 8) {
                    Text(item.ipa)
                        .font(.title3.monospaced())
                        .foregroundColor(pal.accent)
                    Spacer()
                    Text("Đọc bồi: \(item.vietnamesePhonetic)")
                        .font(.caption.bold())
                        .foregroundColor(pal.ink)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(pal.cardSub)
                        .cornerRadius(8)
                }

                Text(item.vi)
                    .font(.title3.bold())
                    .foregroundColor(pal.green)

                VStack(alignment: .leading, spacing: 3) {
                    Text(item.ex)
                        .font(.subheadline)
                        .italic()
                        .foregroundColor(pal.ink)
                    if let exVi = item.exVi, !exVi.isEmpty {
                        Text(exVi)
                            .font(.caption)
                            .foregroundColor(pal.muted)
                    }
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(pal.cardSub)
                .cornerRadius(10)

                if let endingTip = item.endingSoundTip {
                    HStack(spacing: 6) {
                        Image(systemName: "speaker.wave.2.circle.fill")
                            .font(.caption)
                            .foregroundColor(pal.accent)
                        Text(endingTip)
                            .font(.caption.bold())
                            .foregroundColor(pal.ink)
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(pal.cardSub)
                    .cornerRadius(8)
                }

                DisclosureGroup("Mẹo khẩu hình IPA", isExpanded: $showMouthTips) {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(item.mouthShapeTips, id: \.self) { tip in
                            Text(tip)
                                .font(.caption)
                                .foregroundColor(pal.muted)
                        }
                    }
                    .padding(.top, 4)
                }
                .font(.caption.bold())
                .foregroundColor(pal.accent)
            }

            if let rev = store.reviewState(for: item.id) {
                HStack(spacing: 4) {
                    Image(systemName: "clock.arrow.circlepath")
                    Text("Chu kỳ ôn: \(rev.statusLabel)")
                }
                .font(.caption2.bold())
                .foregroundColor(pal.muted)
            }
        }
        .padding(15)
        .background(pal.card)
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(pal.border, lineWidth: 1))
        .cornerRadius(16)
    }

    private var audioButtons: some View {
        HStack(spacing: 8) {
            Button {
                speaker.speak(store.currentWord.word, rate: SpeechSpeaker.slowRate)
            } label: {
                Label("Chậm", systemImage: "tortoise.fill")
                    .font(.footnote.bold())
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .background(pal.card)
                    .foregroundColor(pal.ink)
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(pal.border, lineWidth: 1))
                    .cornerRadius(12)
            }

            Button {
                speaker.speak(store.currentWord.word, rate: SpeechSpeaker.normalRate)
            } label: {
                Label("Nghe từ", systemImage: "speaker.wave.2.fill")
                    .font(.footnote.bold())
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .background(pal.accent.opacity(0.15))
                    .foregroundColor(pal.accent)
                    .cornerRadius(12)
            }

            Button {
                speaker.speak(store.currentWord.ex, rate: SpeechSpeaker.normalRate)
            } label: {
                Label("Ví dụ", systemImage: "text.bubble.fill")
                    .font(.footnote.bold())
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .background(pal.card)
                    .foregroundColor(pal.ink)
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(pal.border, lineWidth: 1))
                    .cornerRadius(12)
            }
        }
    }

    private var micButton: some View {
        VStack(spacing: 8) {
            Button {
                checker.startRecording(targetWord: store.currentWord.word)
            } label: {
                Label(
                    checker.isRecording ? "Đang nghe... (Chạm để chấm)" : "Luyện đọc từ này",
                    systemImage: checker.isRecording ? "stop.circle.fill" : "mic.fill"
                )
                .font(.subheadline.bold())
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(checker.isRecording ? Color.red.opacity(0.16) : pal.green.opacity(0.15))
                .foregroundColor(checker.isRecording ? .red : pal.green)
                .cornerRadius(12)
            }

            if checker.isRecording {
                LiveWaveformView(levels: checker.audioLevels, color: .red)
            }
        }
    }

    private var feedbackBanner: some View {
        let analyzing = checker.isAnalyzingAI
        let score = checker.matchScore ?? 0
        let pct = Int(score * 100)
        let color: Color = analyzing ? pal.accent : (score >= 0.85 ? pal.green : (score >= 0.55 ? .orange : .red))
        let title = analyzing ? "ĐANG PHÂN TÍCH..." : (score >= 0.85 ? "TUYỆT VỜI (\(pct)%)" : (score >= 0.55 ? "GẦN ĐÚNG (\(pct)%)" : "THỬ LẠI (\(pct)%)"))
        return VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption.bold())
                .foregroundColor(color)
            Text(checker.feedbackMessage)
                .font(.subheadline)
                .foregroundColor(pal.ink)
            PronunciationResultDetailsView(checker: checker, target: store.currentWord.word, pal: pal)
        }
        .padding(11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(color.opacity(0.12))
        .cornerRadius(12)
    }

    private var srsActionButtons: some View {
        HStack(spacing: 10) {
            Button {
                store.recordReview(wordID: store.currentWord.id, remembered: false)
                advanceWord()
            } label: {
                Label("Quên / Ôn sớm", systemImage: "arrow.counterclockwise")
                    .font(.subheadline.bold())
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(pal.card)
                    .foregroundColor(pal.accent)
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(pal.border, lineWidth: 1))
                    .cornerRadius(12)
            }

            Button {
                store.recordReview(wordID: store.currentWord.id, remembered: true)
                advanceWord()
            } label: {
                Label("Đã nhớ → Tiếp", systemImage: "checkmark.circle.fill")
                    .font(.subheadline.bold())
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(pal.accent)
                    .foregroundColor(.white)
                    .cornerRadius(12)
            }
        }
    }

    private var dailyPlanBanner: some View {
        let pal = store.palette
        let plan = store.dailyStudyPlan()
        return VStack(alignment: .leading, spacing: 6) {
            Button {
                withAnimation(.easeInOut(duration: 0.2)) {
                    showDailyPlanCard.toggle()
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "sparkles")
                        .font(.caption.bold())
                        .foregroundColor(pal.accent)
                    Text("Gợi ý hôm nay: \(plan.headline)")
                        .font(.caption.bold())
                        .foregroundColor(pal.ink)
                        .lineLimit(1)
                    Spacer()
                    Image(systemName: showDailyPlanCard ? "chevron.up" : "chevron.down")
                        .font(.caption2.bold())
                        .foregroundColor(pal.muted)
                }
            }
            .buttonStyle(.plain)

            if showDailyPlanCard {
                VStack(alignment: .leading, spacing: 5) {
                    Text("1. Từ vựng: \(plan.vocabTask)")
                    Text("2. Ngữ pháp/Âm: \(plan.grammarTask)")
                    Text("3. Giao tiếp: \(plan.speakingTask)")
                    HStack(spacing: 8) {
                        Button("Mở Ngữ pháp") {
                            selectedTab = 4
                        }
                        .font(.caption2.bold())
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(pal.cardSub)
                        .foregroundColor(pal.ink)
                        .cornerRadius(7)

                        Button("Hỏi Gia sư AI") {
                            selectedTab = 2
                        }
                        .font(.caption2.bold())
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(pal.accent.opacity(0.15))
                        .foregroundColor(pal.accent)
                        .cornerRadius(7)
                    }
                    .padding(.top, 2)
                }
                .font(.caption2)
                .foregroundColor(pal.muted)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(pal.card)
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(pal.border, lineWidth: 1))
        .cornerRadius(12)
    }

    private func advanceWord() {
        if checker.isRecording {
            checker.stopAndEvaluate()
        }
        checker.feedbackMessage = ""
        checker.matchScore = nil
        isRevealed = false
        showMouthTips = false
        switch studyMode {
        case .lesson:
            store.nextWordInLesson()
        case .srs:
            store.nextDueReviewWord()
        case .random:
            store.nextRandomWord()
        }
    }
}

struct LessonPickerSheet: View {
    @EnvironmentObject var store: WordStore
    @Environment(\.dismiss) var dismiss
    @Binding var selectedMode: StudyMode

    var body: some View {
        let pal = store.palette
        NavigationStack {
            List {
                ForEach(Array(store.lessons.enumerated()), id: \.element.id) { index, lesson in
                    let masteredCount = lesson.words.filter { store.masteredIDs.contains($0.id) }.count
                    Button {
                        selectedMode = .lesson
                        store.selectLesson(at: index)
                        dismiss()
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(lesson.title)
                                    .font(.subheadline.bold())
                                    .foregroundColor(pal.ink)
                                Text(lesson.subtitle)
                                    .font(.caption)
                                    .foregroundColor(pal.muted)
                            }
                            Spacer()
                            Text("\(masteredCount)/\(lesson.words.count)")
                                .font(.caption.bold())
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(masteredCount == lesson.words.count ? pal.green.opacity(0.15) : pal.cardSub)
                                .foregroundColor(masteredCount == lesson.words.count ? pal.green : pal.muted)
                                .cornerRadius(8)
                        }
                    }
                    .listRowBackground(pal.card)
                }
            }
            .scrollContentBackground(.hidden)
            .background(pal.bg)
            .navigationTitle("Chọn bài học (10 từ/bài)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Đóng") { dismiss() }
                }
            }
        }
    }
}

struct IrregularVerbItem: Identifiable {
    let id = UUID()
    let v1: String
    let v2: String
    let v3: String
    let vi: String
    let example: String
    let note: String
}

struct GrammarAndPhonicsTabView: View {
    @EnvironmentObject var store: WordStore
    @Binding var showSettings: Bool
    @StateObject private var speaker = SpeechSpeaker.shared
    @StateObject private var checker = PronunciationChecker()
    @State private var tab: Int = 0
    @State private var activePairKey: String? = nil
    @State private var activeVerbKey: String? = nil
    @State private var verbQuery: String = ""
    @FocusState private var isVerbSearchFocused: Bool
    @State private var showVerbQuiz: Bool = false
    @State private var verbQuizIndex: Int = 0
    @State private var verbQuizScore: Int = 0
    @State private var verbQuizSelected: String? = nil

    private struct VerbQuizQ {
        let prompt: String
        let options: [String]
        let answer: String
        let explain: String
    }

    private let verbQuizQuestions: [VerbQuizQ] = [
        VerbQuizQ(prompt: "Quá khứ (V2) của 'send' (gửi) là gì?", options: ["sended", "sent", "send"], answer: "sent", explain: "send – sent – sent (đổi d → t)."),
        VerbQuizQ(prompt: "Dạng V3 (Hoàn thành) của 'see' là gì?", options: ["saw", "seen", "seed"], answer: "seen", explain: "see – saw – seen. VD: Have you seen it?"),
        VerbQuizQ(prompt: "Quá khứ (V2) của 'buy' (mua) là gì?", options: ["bought", "buyed", "brought"], answer: "bought", explain: "buy – bought – bought (đọc /bɔːt/, câm gh)."),
        VerbQuizQ(prompt: "Đuôi '-ed' trong 'checked' đọc là âm gì?", options: ["/ɪd/", "/t/", "/d/"], answer: "/t/", explain: "check kết thúc bằng âm vô thanh /k/ nên đọc là /t/."),
        VerbQuizQ(prompt: "Đuôi '-ed' trong 'wanted' đọc là âm gì?", options: ["/ɪd/", "/t/", "/d/"], answer: "/ɪd/", explain: "Từ tận cùng bằng t hoặc d luôn đọc thêm âm tiết /ɪd/.")
    ]

    let pastTenseRules: [(String, String, String)] = [
        ("Quá khứ đơn (S + V2 / -ed)", "I sent the email yesterday. Did you check?", "Dùng cho việc đã xảy ra & kết thúc hẳn (yesterday, last week). Câu hỏi/phủ định mượn Did / Didn't + V1."),
        ("Hiện tại hoàn thành (S + have/has + V3)", "I have sent the quote. Have you checked yet?", "Dùng V3 để nói việc đã làm xong tới hiện tại (already, yet, just)."),
        ("Đuôi -ed đọc là /ɪd/ (tận cùng t, d)", "wanted, needed, updated", "Từ kết thúc bằng âm /t/ hoặc /d/ thì thêm âm tiết /ɪd/ ở cuối."),
        ("Đuôi -ed đọc là /t/ (âm vô thanh)", "checked, shipped, worked", "Từ kết thúc bằng p, k, f, s, sh, ch đọc nhẹ thành /t/ ở cuối."),
        ("Đuôi -ed đọc là /d/ (âm còn lại)", "ordered, confirmed, called", "Các âm hữu thanh còn lại đọc rung nhẹ thành /d/ ở cuối.")
    ]

    let irregularVerbs: [IrregularVerbItem] = [
        IrregularVerbItem(v1: "be (am/is/are)", v2: "was / were", v3: "been", vi: "thì, là, ở", example: "I was busy yesterday.", note: "I/He/She/It dùng was; You/We/They dùng were"),
        IrregularVerbItem(v1: "begin", v2: "began", v3: "begun", vi: "bắt đầu", example: "The meeting began at 9 AM.", note: "Đổi nguyên âm i → a → u"),
        IrregularVerbItem(v1: "break", v2: "broke", v3: "broken", vi: "làm vỡ, hỏng", example: "The screen was broken.", note: "V3 hay dùng như tính từ: bị hỏng"),
        IrregularVerbItem(v1: "bring", v2: "brought", v3: "brought", vi: "mang theo", example: "He brought the sample.", note: "Đọc /brɔːt/ (câm gh)"),
        IrregularVerbItem(v1: "build", v2: "built", v3: "built", vi: "xây dựng", example: "We built a new plan.", note: "Đổi d → t ở V2, V3"),
        IrregularVerbItem(v1: "buy", v2: "bought", v3: "bought", vi: "mua", example: "I bought two items.", note: "Đọc /bɔːt/ (câm gh)"),
        IrregularVerbItem(v1: "choose", v2: "chose", v3: "chosen", vi: "chọn", example: "She chose the blue one.", note: "V2 /tʃoʊz/, V3 /ˈtʃoʊzən/"),
        IrregularVerbItem(v1: "come", v2: "came", v3: "come", vi: "đến", example: "They came here early.", note: "V1 và V3 giống nhau"),
        IrregularVerbItem(v1: "cost", v2: "cost", v3: "cost", vi: "có giá", example: "It cost 10 dollars.", note: "Cả 3 dạng giống hệt nhau"),
        IrregularVerbItem(v1: "cut", v2: "cut", v3: "cut", vi: "cắt, cắt giảm", example: "We cut the cost.", note: "Cả 3 dạng giống hệt nhau"),
        IrregularVerbItem(v1: "do", v2: "did", v3: "done", vi: "làm", example: "I have done my work.", note: "Did dùng làm trợ động từ quá khứ"),
        IrregularVerbItem(v1: "drink", v2: "drank", v3: "drunk", vi: "uống", example: "I drank coffee this morning.", note: "Đổi i → a → u"),
        IrregularVerbItem(v1: "eat", v2: "ate", v3: "eaten", vi: "ăn", example: "We ate lunch at 12.", note: "V2 đọc /eɪt/, V3 đọc /ˈiːtən/"),
        IrregularVerbItem(v1: "feel", v2: "felt", v3: "felt", vi: "cảm thấy", example: "I felt much better.", note: "Rút gọn ee → e + t"),
        IrregularVerbItem(v1: "find", v2: "found", v3: "found", vi: "tìm thấy", example: "I found the file.", note: "V2, V3 đọc /faʊnd/"),
        IrregularVerbItem(v1: "get", v2: "got", v3: "got / gotten", vi: "nhận, lấy", example: "Did you get my email?", note: "Mỹ hay dùng gotten cho V3"),
        IrregularVerbItem(v1: "give", v2: "gave", v3: "given", vi: "đưa, tặng", example: "He gave me a discount.", note: "V2 /ɡeɪv/, V3 /ˈɡɪvən/"),
        IrregularVerbItem(v1: "go", v2: "went", v3: "gone", vi: "đi", example: "She went to the office.", note: "V2 đổi hẳn sang went"),
        IrregularVerbItem(v1: "have", v2: "had", v3: "had", vi: "có", example: "We had a quick call.", note: "V2, V3 đều là had"),
        IrregularVerbItem(v1: "hear", v2: "heard", v3: "heard", vi: "nghe", example: "I heard the good news.", note: "V2, V3 đọc là /hɜːrd/"),
        IrregularVerbItem(v1: "hold", v2: "held", v3: "held", vi: "giữ, tổ chức", example: "They held a meeting.", note: "Đổi o → e"),
        IrregularVerbItem(v1: "keep", v2: "kept", v3: "kept", vi: "giữ", example: "Please keep the receipt.", note: "Rút gọn ee → e + t"),
        IrregularVerbItem(v1: "know", v2: "knew", v3: "known", vi: "biết", example: "I knew about this.", note: "Câm chữ k ở đầu (/nuː/)"),
        IrregularVerbItem(v1: "leave", v2: "left", v3: "left", vi: "rời đi, để lại", example: "He left at 5 PM.", note: "V2, V3 đều là left"),
        IrregularVerbItem(v1: "make", v2: "made", v3: "made", vi: "làm, tạo ra", example: "We made a decision.", note: "V2, V3 đọc /meɪd/"),
        IrregularVerbItem(v1: "meet", v2: "met", v3: "met", vi: "gặp gỡ", example: "I met the supplier.", note: "Rút gọn còn 1 chữ e"),
        IrregularVerbItem(v1: "pay", v2: "paid", v3: "paid", vi: "thanh toán", example: "We paid the invoice.", note: "Đọc /peɪd/"),
        IrregularVerbItem(v1: "put", v2: "put", v3: "put", vi: "đặt, để", example: "I put it on the desk.", note: "Cả 3 dạng giống nhau"),
        IrregularVerbItem(v1: "read", v2: "read", v3: "read", vi: "đọc", example: "I read your report.", note: "Viết giống nhau nhưng V2, V3 đọc /red/ (như màu đỏ)"),
        IrregularVerbItem(v1: "run", v2: "ran", v3: "run", vi: "chạy, vận hành", example: "She ran the campaign.", note: "V1 và V3 giống nhau"),
        IrregularVerbItem(v1: "say", v2: "said", v3: "said", vi: "nói rằng", example: "He said yes.", note: "V2, V3 đọc /sed/"),
        IrregularVerbItem(v1: "see", v2: "saw", v3: "seen", vi: "nhìn thấy", example: "Have you seen the photo?", note: "V2 đọc /sɔː/, V3 đọc /siːn/"),
        IrregularVerbItem(v1: "sell", v2: "sold", v3: "sold", vi: "bán", example: "We sold 100 units.", note: "V2, V3 đều là sold"),
        IrregularVerbItem(v1: "send", v2: "sent", v3: "sent", vi: "gửi", example: "I sent the file.", note: "Đổi d → t ở V2, V3"),
        IrregularVerbItem(v1: "show", v2: "showed", v3: "shown", vi: "cho xem", example: "She showed me the sample.", note: "V3 dùng shown"),
        IrregularVerbItem(v1: "speak", v2: "spoke", v3: "spoken", vi: "nói chuyện", example: "I spoke with him.", note: "V2 /spoʊk/, V3 /ˈspoʊkən/"),
        IrregularVerbItem(v1: "take", v2: "took", v3: "taken", vi: "cầm, lấy, mất (tg)", example: "It took 2 days.", note: "V2 /tʊk/, V3 /ˈteɪkən/"),
        IrregularVerbItem(v1: "tell", v2: "told", v3: "told", vi: "kể, bảo", example: "She told me yesterday.", note: "V2, V3 đều là told"),
        IrregularVerbItem(v1: "think", v2: "thought", v3: "thought", vi: "nghĩ", example: "I thought it was good.", note: "Đọc /θɔːt/ (câm gh)"),
        IrregularVerbItem(v1: "understand", v2: "understood", v3: "understood", vi: "hiểu", example: "Yes, I understood.", note: "Giống nhóm stand → stood"),
        IrregularVerbItem(v1: "write", v2: "wrote", v3: "written", vi: "viết", example: "I wrote an email.", note: "Câm w ở đầu, V3 đọc /ˈrɪtən/")
    ]

    private func normalizeSearch(_ s: String) -> String {
        s.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "vi_VN"))
            .replacingOccurrences(of: "đ", with: "d")
            .replacingOccurrences(of: "Đ", with: "d")
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
    }

    private var filteredVerbs: [IrregularVerbItem] {
        let q = normalizeSearch(verbQuery)
        if q.isEmpty { return irregularVerbs }
        return irregularVerbs.filter {
            normalizeSearch($0.v1).contains(q) ||
            normalizeSearch($0.v2).contains(q) ||
            normalizeSearch($0.v3).contains(q) ||
            normalizeSearch($0.vi).contains(q)
        }
    }

    let endingPairs: [(String, String, String, String)] = [
        ("/t/ vs /d/", "Wait", "Wait /wây-t/ vs Bed /be-đ/", "Bật hơi nhẹ âm /t/, rung nhẹ âm /d/ ở cuối"),
        ("/k/ vs /g/", "Check", "Check /chéc-k/ vs Bag /beg/", "Chạm cuống lưỡi bật âm /k/ ở cuối"),
        ("/p/ vs /b/", "Stop", "Stop /x-tóp/ vs Job /jóp/", "Mím hai môi bật nhẹ âm cuối"),
        ("/s/ vs /z/", "Price", "Price /p-rai-x/ vs Size /xai-z/", "Âm /s/ xì gió không rung; /z/ rung cổ họng"),
        ("/ʃ/ vs /tʃ/", "Check", "Ship /síp/ vs Check /chéc-k/", "Chu môi thổi /ʃ/ vs bật mạnh /tʃ/"),
        ("/θ/ vs /ð/", "Thank", "Thank /thanh-k/ vs This /đít/", "Đặt đầu lưỡi giữa 2 hàm răng"),
        ("/f/ vs /v/", "Safe", "Safe /xây-f/ vs Save /xây-v/", "Răng trên chạm môi dưới")
    ]

    let phonicsRules: [(String, String, String, String)] = [
        ("Chữ 'e' câm ở cuối", "Make, Time, Note", "Make, Time, Note, Price", "Nguyên âm đứng trước đọc dài thành /eɪ, aɪ, oʊ/"),
        ("Cụm '-tion'", "Quotation, Information", "Quotation, Information", "Luôn đọc là '-shờn' (/ʃən/)"),
        ("Chữ 'ph'", "Phone, Photo", "Phone, Photo", "Luôn đọc là 'phờ' (/f/)"),
        ("Chữ 'kn-' ở đầu", "Know, Knowledge", "Know, Knowledge", "Chữ 'k' bị câm, đọc bắt đầu bằng /n/"),
        ("Đuôi '-le'", "People, Table, Sample", "People, Table, Sample", "Đọc thành âm '-pồ / -bồ'"),
        ("Cụm 'qu-'", "Quick, Quality, Question", "Quick, Quality, Question", "Luôn đọc thành 'qu-' (/kw/)")
    ]

    let grammarFrames: [(String, String, String)] = [
        ("1. Khung câu cơ bản (S + V + O)", "I need two samples. We check the price.", "Chủ ngữ + Động từ + Tân ngữ. Luôn phải có Động từ."),
        ("2. Hiện tại đơn (Thói quen / Sự thật)", "I work at 8 AM. He sends the report.", "Ngôi He/She/It thêm -s/-es vào sau động từ."),
        ("3. Quá khứ đơn (Đã xảy ra)", "I sent the email yesterday. Did you check?", "Dùng động từ V2/ed hoặc mượn 'Did' khi hỏi."),
        ("4. Tương lai (Kế hoạch / Hứa hẹn)", "I will update you soon.", "Dùng 'will + động từ nguyên mẫu'."),
        ("5. Câu hỏi lịch sự (Nhờ vả)", "Could you send me the file?", "Dùng 'Could you + V...' hoặc 'Can I + V...'."),
        ("6. Giới từ Thời gian & Nơi chốn", "at 8 AM, on Monday, in July, in Hanoi", "AT (giờ) • ON (ngày/thứ) • IN (tháng/năm/thành phố).")
    ]

    var body: some View {
        let pal = store.palette
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Mục", selection: $tab) {
                    Text("Ngữ pháp").tag(0)
                    Text("V1-V2-V3").tag(1)
                    Text("Âm cuối").tag(2)
                    Text("Đánh vần").tag(3)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                .padding(.vertical, 8)
                .background(pal.bg)

                List {
                    if tab == 0 {
                        Section("6 khung ngữ pháp giao tiếp cho người mất gốc") {
                            ForEach(grammarFrames, id: \.0) { title, ex, note in
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(title)
                                        .font(.subheadline.bold())
                                        .foregroundColor(pal.accent)
                                    HStack {
                                        Text(ex)
                                            .font(.caption.bold())
                                            .foregroundColor(pal.ink)
                                        Spacer()
                                        Button {
                                            speaker.speak(ex, rate: SpeechSpeaker.normalRate)
                                        } label: {
                                            Image(systemName: "speaker.wave.2.fill")
                                                .foregroundColor(pal.accent)
                                        }
                                        .buttonStyle(.plain)
                                    }
                                    Text(note)
                                        .font(.caption2)
                                        .foregroundColor(pal.muted)
                                }
                                .padding(.vertical, 4)
                                .listRowBackground(pal.card)
                            }
                        }
                        Section("Thì Quá khứ & Cách đọc đuôi -ed") {
                            ForEach(pastTenseRules, id: \.0) { title, ex, note in
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(title)
                                        .font(.subheadline.bold())
                                        .foregroundColor(pal.green)
                                    HStack {
                                        Text(ex)
                                            .font(.caption.bold())
                                            .foregroundColor(pal.ink)
                                        Spacer()
                                        Button {
                                            speaker.speak(ex, rate: SpeechSpeaker.slowRate)
                                        } label: {
                                            Image(systemName: "speaker.wave.2.fill")
                                                .foregroundColor(pal.accent)
                                        }
                                        .buttonStyle(.plain)
                                    }
                                    Text(note)
                                        .font(.caption2)
                                        .foregroundColor(pal.muted)
                                }
                                .padding(.vertical, 4)
                                .listRowBackground(pal.card)
                            }
                        }
                    } else if tab == 1 {
                        Section {
                            HStack(spacing: 8) {
                                Image(systemName: "magnifyingglass")
                                    .foregroundColor(pal.muted)
                                TextField("Tìm động từ (VD: send, mua...)", text: $verbQuery)
                                    .focused($isVerbSearchFocused)
                                    .textInputAutocapitalization(.never)
                                    .autocorrectionDisabled()
                                    .submitLabel(.search)
                                    .onSubmit { isVerbSearchFocused = false }
                                if !verbQuery.isEmpty {
                                    Button {
                                        verbQuery = ""
                                    } label: {
                                        Image(systemName: "xmark.circle.fill")
                                            .foregroundColor(pal.muted)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .listRowBackground(pal.card)
                        }

                        Section {
                            Button {
                                withAnimation {
                                    showVerbQuiz.toggle()
                                    if showVerbQuiz {
                                        verbQuizIndex = 0
                                        verbQuizScore = 0
                                        verbQuizSelected = nil
                                    }
                                }
                            } label: {
                                HStack {
                                    Label(showVerbQuiz ? "Ẩn kiểm tra nhanh" : "Kiểm tra nhanh 5 câu V1-V2-V3 & -ed", systemImage: "bolt.circle.fill")
                                        .font(.caption.bold())
                                        .foregroundColor(pal.accent)
                                    Spacer()
                                    Image(systemName: showVerbQuiz ? "chevron.up" : "chevron.down")
                                        .font(.caption2)
                                        .foregroundColor(pal.muted)
                                }
                            }
                            .buttonStyle(.plain)
                            .listRowBackground(pal.card)

                            if showVerbQuiz {
                                let q = verbQuizQuestions[min(verbQuizIndex, verbQuizQuestions.count - 1)]
                                VStack(alignment: .leading, spacing: 8) {
                                    HStack {
                                        Text("Câu \(verbQuizIndex + 1)/\(verbQuizQuestions.count)")
                                            .font(.caption2.bold())
                                            .foregroundColor(pal.muted)
                                        Spacer()
                                        Text("Điểm: \(verbQuizScore)/\(verbQuizQuestions.count)")
                                            .font(.caption2.bold())
                                            .foregroundColor(pal.green)
                                    }
                                    Text(q.prompt)
                                        .font(.subheadline.bold())
                                        .foregroundColor(pal.ink)

                                    HStack(spacing: 8) {
                                        ForEach(q.options, id: \.self) { opt in
                                            let isPicked = verbQuizSelected == opt
                                            let isRight = opt == q.answer
                                            let bg: Color = {
                                                guard verbQuizSelected != nil else { return pal.cardSub }
                                                if isRight { return pal.green.opacity(0.2) }
                                                if isPicked { return Color.red.opacity(0.2) }
                                                return pal.cardSub
                                            }()
                                            Button {
                                                guard verbQuizSelected == nil else { return }
                                                verbQuizSelected = opt
                                                if isRight { verbQuizScore += 1 }
                                                store.incrementGrammarTurns()
                                            } label: {
                                                Text(opt)
                                                    .font(.caption.bold())
                                                    .frame(maxWidth: .infinity)
                                                    .padding(.vertical, 8)
                                                    .background(bg)
                                                    .foregroundColor(pal.ink)
                                                    .cornerRadius(8)
                                            }
                                            .buttonStyle(.plain)
                                        }
                                    }

                                    if verbQuizSelected != nil {
                                        Text(q.explain)
                                            .font(.caption2)
                                            .foregroundColor(pal.muted)
                                        Button {
                                            if verbQuizIndex + 1 < verbQuizQuestions.count {
                                                verbQuizIndex += 1
                                                verbQuizSelected = nil
                                            } else {
                                                verbQuizIndex = 0
                                                verbQuizScore = 0
                                                verbQuizSelected = nil
                                            }
                                        } label: {
                                            Text(verbQuizIndex + 1 < verbQuizQuestions.count ? "Câu tiếp theo →" : "Làm lại 5 câu")
                                                .font(.caption.bold())
                                                .frame(maxWidth: .infinity)
                                                .padding(.vertical, 7)
                                                .background(pal.accent)
                                                .foregroundColor(.white)
                                                .cornerRadius(8)
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                                .padding(.vertical, 4)
                                .listRowBackground(pal.card)
                            }
                        }

                        Section("\(filteredVerbs.count) động từ bất quy tắc V1 – V2 – V3 thông dụng") {
                            ForEach(filteredVerbs) { item in
                                let cleanV1 = item.v1.components(separatedBy: " ").first ?? item.v1
                                let cleanV2 = item.v2.components(separatedBy: " / ").first ?? item.v2
                                let cleanV3 = item.v3.components(separatedBy: " / ").first ?? item.v3
                                VStack(alignment: .leading, spacing: 6) {
                                    HStack(spacing: 6) {
                                        Text(item.vi.capitalized)
                                            .font(.caption.bold())
                                            .foregroundColor(pal.green)
                                        Spacer()
                                        Button {
                                            speaker.speak("\(cleanV1), \(cleanV2), \(cleanV3)", rate: SpeechSpeaker.slowRate)
                                        } label: {
                                            Label("Đọc 3 dạng", systemImage: "speaker.wave.2.fill")
                                                .font(.caption2.bold())
                                                .padding(.horizontal, 8)
                                                .padding(.vertical, 4)
                                                .background(pal.accent.opacity(0.14))
                                                .foregroundColor(pal.accent)
                                                .cornerRadius(6)
                                        }
                                        .buttonStyle(.plain)

                                        Button {
                                            activeVerbKey = item.v1
                                            checker.startRecording(targetWord: cleanV2)
                                        } label: {
                                            let isRec = checker.isRecording && activeVerbKey == item.v1
                                            Label(isRec ? "Chấm" : "Nói V2", systemImage: isRec ? "stop.circle.fill" : "mic.fill")
                                                .font(.caption2.bold())
                                                .padding(.horizontal, 8)
                                                .padding(.vertical, 4)
                                                .background(isRec ? Color.red.opacity(0.16) : pal.green.opacity(0.15))
                                                .foregroundColor(isRec ? .red : pal.green)
                                                .cornerRadius(6)
                                        }
                                        .buttonStyle(.plain)
                                    }
                                    if activeVerbKey == item.v1 && !checker.feedbackMessage.isEmpty {
                                        Text(checker.feedbackMessage)
                                            .font(.caption2)
                                            .foregroundColor(pal.ink)
                                            .padding(6)
                                            .frame(maxWidth: .infinity, alignment: .leading)
                                            .background(pal.cardSub)
                                            .cornerRadius(7)
                                    }

                                    HStack(spacing: 6) {
                                        verbBadge(label: "V1", value: item.v1, color: pal.ink, bg: pal.cardSub)
                                        verbBadge(label: "V2", value: item.v2, color: pal.accent, bg: pal.accent.opacity(0.12))
                                        verbBadge(label: "V3", value: item.v3, color: pal.green, bg: pal.green.opacity(0.12))
                                    }

                                    HStack {
                                        Text("VD: \(item.example)")
                                            .font(.caption)
                                            .italic()
                                            .foregroundColor(pal.ink)
                                        Spacer()
                                        Button {
                                            speaker.speak(item.example, rate: SpeechSpeaker.normalRate)
                                        } label: {
                                            Image(systemName: "play.circle.fill")
                                                .foregroundColor(pal.muted)
                                        }
                                        .buttonStyle(.plain)
                                    }

                                    Text(item.note)
                                        .font(.caption2)
                                        .foregroundColor(pal.muted)
                                }
                                .padding(.vertical, 4)
                                .listRowBackground(pal.card)
                            }
                        }
                    } else if tab == 2 {
                        Section("7 cặp âm cuối người Việt hay nuốt") {
                            ForEach(endingPairs, id: \.0) { pair, targetWord, ex, tip in
                                VStack(alignment: .leading, spacing: 6) {
                                    HStack {
                                        Text(pair).font(.subheadline.bold()).foregroundColor(pal.accent)
                                        Spacer()
                                        Button {
                                            speaker.speak(targetWord, rate: SpeechSpeaker.slowRate)
                                        } label: {
                                            Label("Chậm", systemImage: "tortoise.fill")
                                                .font(.caption2.bold())
                                                .padding(.horizontal, 8)
                                                .padding(.vertical, 4)
                                                .background(pal.cardSub)
                                                .foregroundColor(pal.ink)
                                                .cornerRadius(6)
                                        }
                                        .buttonStyle(.plain)

                                        Button {
                                            activePairKey = pair
                                            checker.startRecording(targetWord: targetWord)
                                        } label: {
                                            let isRec = checker.isRecording && activePairKey == pair
                                            Label(isRec ? "Chấm" : "Nói '\(targetWord)'", systemImage: isRec ? "stop.circle.fill" : "mic.fill")
                                                .font(.caption2.bold())
                                                .padding(.horizontal, 8)
                                                .padding(.vertical, 4)
                                                .background(isRec ? Color.red.opacity(0.16) : pal.green.opacity(0.15))
                                                .foregroundColor(isRec ? .red : pal.green)
                                                .cornerRadius(6)
                                        }
                                        .buttonStyle(.plain)
                                    }
                                    Text(ex).font(.caption.bold()).foregroundColor(pal.ink)
                                    Text(tip).font(.caption2).foregroundColor(pal.muted)

                                    if activePairKey == pair && !checker.feedbackMessage.isEmpty {
                                        Text(checker.feedbackMessage)
                                            .font(.caption2)
                                            .foregroundColor(pal.ink)
                                            .padding(7)
                                            .frame(maxWidth: .infinity, alignment: .leading)
                                            .background(pal.cardSub)
                                            .cornerRadius(7)
                                    }
                                }
                                .padding(.vertical, 4)
                                .listRowBackground(pal.card)
                            }
                        }
                    } else {
                        Section("6 quy tắc đánh vần (Phonics) cốt lõi") {
                            ForEach(phonicsRules, id: \.0) { rule, speakEx, ex, tip in
                                VStack(alignment: .leading, spacing: 5) {
                                    HStack {
                                        Text(rule).font(.subheadline.bold()).foregroundColor(pal.accent)
                                        Spacer()
                                        Button {
                                            speaker.speak(speakEx, rate: SpeechSpeaker.slowRate)
                                        } label: {
                                            Label("Nghe mẫu", systemImage: "speaker.wave.2.fill")
                                                .font(.caption2.bold())
                                                .padding(.horizontal, 8)
                                                .padding(.vertical, 4)
                                                .background(pal.accent.opacity(0.14))
                                                .foregroundColor(pal.accent)
                                                .cornerRadius(6)
                                        }
                                        .buttonStyle(.plain)
                                    }
                                    Text("Ví dụ: \(ex)").font(.caption.bold()).foregroundColor(pal.ink)
                                    Text(tip).font(.caption2).foregroundColor(pal.muted)
                                }
                                .padding(.vertical, 4)
                                .listRowBackground(pal.card)
                            }
                        }
                    }
                }
                .scrollContentBackground(.hidden)
                .background(pal.bg)
            }
            .background(pal.bg.ignoresSafeArea())
            .navigationTitle("Ngữ pháp & Phát âm")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(pal.bg, for: .navigationBar)
            .scrollDismissesKeyboard(.interactively)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        showSettings = true
                    } label: {
                        Image(systemName: "gearshape.fill")
                            .foregroundColor(pal.accent)
                    }
                    .accessibilityLabel("Cài đặt")
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button {
                        isVerbSearchFocused = false
                    } label: {
                        Label("Ẩn bàn phím", systemImage: "keyboard.chevron.compact.down")
                            .font(.caption.bold())
                    }
                }
            }
            .onDisappear {
                isVerbSearchFocused = false
                if checker.isRecording {
                    checker.stopAndEvaluate()
                }
                speaker.stop()
            }
        }
    }

    private func verbBadge(label: String, value: String, color: Color, bg: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.system(size: 9, weight: .bold))
                .foregroundColor(color.opacity(0.75))
            Text(value)
                .font(.caption.bold())
                .foregroundColor(color)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(bg)
        .cornerRadius(7)
    }
}

struct PhrasebookView: View {
    @EnvironmentObject var store: WordStore
    @Binding var showSettings: Bool
    @StateObject private var speaker = SpeechSpeaker.shared
    @StateObject private var checker = PronunciationChecker()
    @State private var selectedCategory: String = "Tất cả"
    @State private var activePhraseID: Int? = nil

    private var categories: [String] {
        var cats = ["Tất cả"]
        for p in PhraseCatalog.all where !cats.contains(p.category) {
            cats.append(p.category)
        }
        return cats
    }

    private var filteredPhrases: [PhraseItem] {
        if selectedCategory == "Tất cả" { return PhraseCatalog.all }
        return PhraseCatalog.all.filter { $0.category == selectedCategory }
    }

    var body: some View {
        let pal = store.palette
        NavigationStack {
            VStack(spacing: 0) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(categories, id: \.self) { cat in
                            Button(cat) {
                                selectedCategory = cat
                            }
                            .font(.caption.bold())
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(selectedCategory == cat ? pal.accent : pal.card)
                            .foregroundColor(selectedCategory == cat ? .white : pal.ink)
                            .overlay(RoundedRectangle(cornerRadius: 20).stroke(pal.border, lineWidth: selectedCategory == cat ? 0 : 1))
                            .cornerRadius(20)
                        }
                    }
                    .padding(.horizontal)
                    .padding(.vertical, 10)
                }
                .background(pal.bg)

                List(filteredPhrases) { phrase in
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(phrase.category)
                                .font(.caption2.bold())
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(pal.accent.opacity(0.14))
                                .foregroundColor(pal.accent)
                                .cornerRadius(5)
                            Spacer()
                            Text("#\(phrase.id)")
                                .font(.caption2)
                                .foregroundColor(pal.muted)
                        }

                        Text(phrase.en)
                            .font(.headline)
                            .foregroundColor(pal.ink)

                        Text(phrase.ipa)
                            .font(.caption.monospaced())
                            .foregroundColor(pal.accent)

                        Text("Đọc bồi: \(phrase.phonetic)")
                            .font(.caption.bold())
                            .foregroundColor(pal.ink)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(pal.cardSub)
                            .cornerRadius(6)

                        Text(phrase.vi)
                            .font(.subheadline.bold())
                            .foregroundColor(pal.green)

                        if !phrase.alternatives.isEmpty {
                            Text("Thay thế nhanh: " + phrase.alternatives.joined(separator: " • "))
                                .font(.caption2)
                                .foregroundColor(pal.muted)
                        }

                        HStack(spacing: 8) {
                            Button {
                                speaker.speak(phrase.en, rate: SpeechSpeaker.slowRate)
                            } label: {
                                Label("Chậm", systemImage: "tortoise.fill")
                                    .font(.caption.bold())
                                    .foregroundColor(pal.ink)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 7)
                                    .background(pal.cardSub)
                                    .cornerRadius(8)
                            }
                            .buttonStyle(.plain)

                            Button {
                                speaker.speak(phrase.en, rate: SpeechSpeaker.normalRate)
                            } label: {
                                Label("Nghe câu", systemImage: "speaker.wave.2.fill")
                                    .font(.caption.bold())
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 7)
                                    .background(pal.accent.opacity(0.15))
                                    .foregroundColor(pal.accent)
                                    .cornerRadius(8)
                            }
                            .buttonStyle(.plain)

                            Button {
                                activePhraseID = phrase.id
                                checker.startRecording(targetWord: phrase.en)
                            } label: {
                                let recordingThis = checker.isRecording && activePhraseID == phrase.id
                                Label(recordingThis ? "Chấm điểm" : "Nói thử", systemImage: recordingThis ? "stop.circle.fill" : "mic.fill")
                                    .font(.caption.bold())
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 7)
                                    .background(recordingThis ? Color.red.opacity(0.16) : pal.green.opacity(0.15))
                                    .foregroundColor(recordingThis ? .red : pal.green)
                                    .cornerRadius(8)
                            }
                            .buttonStyle(.plain)
                        }

                        if activePhraseID == phrase.id && !checker.feedbackMessage.isEmpty {
                            Text(checker.feedbackMessage)
                                .font(.caption)
                                .foregroundColor(pal.ink)
                                .padding(8)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(pal.cardSub)
                                .cornerRadius(8)
                        }
                    }
                    .padding(.vertical, 6)
                    .listRowBackground(pal.card)
                }
                .scrollContentBackground(.hidden)
                .listStyle(.insetGrouped)
                .background(pal.bg)
            }
            .background(pal.bg.ignoresSafeArea())
            .navigationTitle("44 Mẫu câu Giao tiếp")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(pal.bg, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { showSettings = true } label: {
                        Image(systemName: "gearshape.fill").foregroundColor(pal.accent)
                    }
                }
            }
            .onDisappear {
                if checker.isRecording {
                    checker.stopAndEvaluate()
                }
                speaker.stop()
            }
        }
    }
}

struct ChatMessage: Identifiable {
    let id: UUID
    let isUser: Bool
    let text: String
    let viTranslation: String?
    let suggestion: String?
    let correctedEn: String?
    let naturalEn: String?
    let explainVi: String?
    let saveWordEn: String?
    let saveWordVi: String?

    init(
        id: UUID = UUID(),
        isUser: Bool,
        text: String,
        viTranslation: String?,
        suggestion: String?,
        correctedEn: String? = nil,
        naturalEn: String? = nil,
        explainVi: String? = nil,
        saveWordEn: String? = nil,
        saveWordVi: String? = nil
    ) {
        self.id = id
        self.isUser = isUser
        self.text = text
        self.viTranslation = viTranslation
        self.suggestion = suggestion
        self.correctedEn = correctedEn
        self.naturalEn = naturalEn
        self.explainVi = explainVi
        self.saveWordEn = saveWordEn
        self.saveWordVi = saveWordVi
    }
}

struct GeminiTutorPayload: Decodable {
    let reply_en: String
    let reply_vi: String
    let next_hint_en: String
    let corrected_en: String?
    let natural_en: String?
    let explain_vi: String?
    let save_word_en: String?
    let save_word_vi: String?
    let mistake_note_vi: String?
    let mistake_code: String?
    let memory_note_vi: String?
}

struct AIChatCoachView: View {
    @EnvironmentObject var store: WordStore
    @Binding var showSettings: Bool
    @StateObject private var speaker = SpeechSpeaker.shared
    @StateObject private var voice = VoiceInputManager()
    @StateObject private var coachChecker = PronunciationChecker()
    @State private var activeCorrectionMsgID: UUID? = nil
    @State private var hasLoadedHistory: Bool = false

    @State private var messages: [ChatMessage] = []
    @State private var inputText: String = ""
    @State private var scenario: String = "Giao tiếp hằng ngày"
    @State private var beginnerMode: Bool = true
    @State private var isLoading: Bool = false
    @State private var errorNotice: String? = nil
    @State private var lastPromptText: String? = nil
    @State private var activeTask: URLSessionDataTask? = nil
    @State private var activeSessionID: UUID = UUID()
    @State private var showProfileSheet: Bool = false
    @State private var showDrillSheet: Bool = false
    @State private var showReportSheet: Bool = false
    @State private var showTranslateSheet: Bool = false
    @State private var showPronounceSheet: Bool = false
    @State private var showTopicSheet: Bool = false
    @State private var showEmailSheet: Bool = false
    @State private var activeRoleHint: String? = nil
    @State private var handsFreeMode: Bool = false
    @State private var expandedExplainIDs: Set<UUID> = []
    @FocusState private var isInputFocused: Bool

    private let scenarios = [
        "Giao tiếp hằng ngày",
        "Đàm phán giá với NCC",
        "Hỏi mẫu & MOQ phụ kiện",
        "Phỏng vấn Thu mua"
    ]

    private var scenarioOptions: [String] {
        scenarios.contains(scenario) ? scenarios : ([scenario] + scenarios)
    }

    var body: some View {
        let pal = store.palette
        NavigationStack {
            VStack(spacing: 0) {
                VStack(spacing: 8) {
                    // Tầng 1: Trình độ, Dễ, Rảnh tay, Tổng kết
                    HStack(spacing: 6) {
                        let lvl = store.effectiveLearnerLevel()
                        Button {
                            showProfileSheet = true
                        } label: {
                            Label(lvl.level.shortLabel, systemImage: "person.crop.circle.badge.checkmark")
                                .font(.caption2.bold())
                                .lineLimit(1)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 5)
                                .background(pal.cardSub)
                                .foregroundColor(pal.ink)
                                .cornerRadius(8)
                        }
                        .buttonStyle(.plain)

                        Button {
                            beginnerMode.toggle()
                        } label: {
                            Label(beginnerMode ? "Dễ: BẬT" : "Dễ", systemImage: beginnerMode ? "checkmark.circle.fill" : "circle")
                                .font(.caption2.bold())
                                .lineLimit(1)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 5)
                                .background(beginnerMode ? pal.green.opacity(0.16) : pal.cardSub)
                                .foregroundColor(beginnerMode ? pal.green : pal.muted)
                                .cornerRadius(8)
                        }
                        .buttonStyle(.plain)

                        Spacer()

                        Button {
                            handsFreeMode.toggle()
                            if !handsFreeMode && voice.isRecording {
                                voice.stopAndCommit()
                            } else if handsFreeMode && !speaker.isSpeaking && !isLoading && !voice.isRecording {
                                voice.start { spoken in
                                    sendMessage(spoken, usedMic: true)
                                }
                            }
                        } label: {
                            Label(handsFreeMode ? "Rảnh tay" : "Rảnh tay", systemImage: "waveform.circle.fill")
                                .font(.caption2.bold())
                                .lineLimit(1)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 5)
                                .background(handsFreeMode ? Color.red.opacity(0.16) : pal.cardSub)
                                .foregroundColor(handsFreeMode ? .red : pal.ink)
                                .cornerRadius(8)
                        }
                        .buttonStyle(.plain)

                        Button {
                            consolidateSessionMemory()
                        } label: {
                            Label("Tổng kết", systemImage: "brain.head.profile")
                                .font(.caption2.bold())
                                .lineLimit(1)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 5)
                                .background(pal.cardSub)
                                .foregroundColor((isLoading || messages.count < 2) ? pal.muted : pal.ink)
                                .cornerRadius(8)
                        }
                        .buttonStyle(.plain)
                        .disabled(isLoading || messages.count < 2)
                    }

                    // Tầng 2: 3 nút chính + Menu Công cụ (vừa khít 1 màn hình, không cuộn ngang)
                    HStack(spacing: 6) {
                        Button {
                            requestDailyCoaching()
                        } label: {
                            Label("Hôm nay học gì?", systemImage: "sparkles")
                                .font(.caption2.bold())
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 7)
                                .frame(maxWidth: .infinity)
                                .background(pal.accent.opacity(0.16))
                                .foregroundColor(pal.accent)
                                .cornerRadius(8)
                        }
                        .buttonStyle(.plain)
                        .disabled(isLoading)

                        Button {
                            showDrillSheet = true
                        } label: {
                            Label("Lỗi sai", systemImage: "bolt.fill")
                                .font(.caption2.bold())
                                .lineLimit(1)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 7)
                                .background(pal.green.opacity(0.15))
                                .foregroundColor(pal.green)
                                .cornerRadius(8)
                        }
                        .buttonStyle(.plain)

                        Button {
                            showEmailSheet = true
                        } label: {
                            Label("Email", systemImage: "envelope.badge.fill")
                                .font(.caption2.bold())
                                .lineLimit(1)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 7)
                                .background(Color.indigo.opacity(0.14))
                                .foregroundColor(.indigo)
                                .cornerRadius(8)
                        }
                        .buttonStyle(.plain)

                        Menu {
                            Button {
                                showTranslateSheet = true
                            } label: {
                                Label("Dịch & Nói chuẩn", systemImage: "text.bubble.fill")
                            }
                            Button {
                                showPronounceSheet = true
                            } label: {
                                Label("Luyện phát âm", systemImage: "waveform.and.mic")
                            }
                            Button {
                                startQuickChallenge()
                            } label: {
                                Label("Thử thách 60s", systemImage: "flame.fill")
                            }
                            .disabled(isLoading)
                            Button {
                                showReportSheet = true
                            } label: {
                                Label("Báo cáo ngày", systemImage: "chart.bar.fill")
                            }
                            Button {
                                showTopicSheet = true
                            } label: {
                                Label("Chủ đề mới", systemImage: "sparkles.rectangle.stack.fill")
                            }
                            Divider()
                            Menu("Giọng vùng: \(speaker.regionShortLabel)") {
                                Button {
                                    speaker.englishVoiceIdentifier = ""
                                    speaker.preferredEnglishRegion = "en-US"
                                } label: {
                                    Label("Mỹ (US)", systemImage: speaker.preferredEnglishRegion == "en-US" ? "checkmark" : "globe.americas")
                                }
                                Button {
                                    speaker.englishVoiceIdentifier = ""
                                    speaker.preferredEnglishRegion = "en-GB"
                                } label: {
                                    Label("Anh (UK)", systemImage: speaker.preferredEnglishRegion == "en-GB" ? "checkmark" : "globe.europe.africa")
                                }
                                Button {
                                    speaker.englishVoiceIdentifier = ""
                                    speaker.preferredEnglishRegion = "en-AU"
                                } label: {
                                    Label("Úc (AU)", systemImage: speaker.preferredEnglishRegion == "en-AU" ? "checkmark" : "globe.asia.australia")
                                }
                            }
                        } label: {
                            HStack(spacing: 3) {
                                Image(systemName: "square.grid.2x2.fill")
                                Text("Công cụ")
                                Image(systemName: "chevron.down")
                                    .font(.system(size: 8, weight: .bold))
                            }
                            .font(.caption2.bold())
                            .lineLimit(1)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 7)
                            .background(pal.cardSub)
                            .foregroundColor(pal.ink)
                            .cornerRadius(8)
                        }
                    }
                }
                .padding(.horizontal)
                .padding(.vertical, 6)
                .background(pal.bg)

                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 10) {
                            ForEach(messages) { msg in
                                chatBubble(msg)
                                    .id(msg.id)
                            }
                            if isLoading {
                                HStack {
                                    ProgressView()
                                    Text("Gia sư đang trả lời...")
                                        .font(.caption)
                                        .foregroundColor(pal.muted)
                                    Spacer()
                                }
                                .padding(.horizontal)
                            }
                        }
                        .padding()
                    }
                    .scrollDismissesKeyboard(.interactively)
                    .simultaneousGesture(
                        TapGesture().onEnded {
                            if isInputFocused {
                                isInputFocused = false
                            }
                        }
                    )
                    .background(pal.bg)
                    .onChange(of: messages.count) { _, _ in
                        if let last = messages.last {
                            withAnimation { proxy.scrollTo(last.id, anchor: .bottom) }
                        }
                    }
                }

                if let err = errorNotice ?? voice.errorMessage {
                    HStack(spacing: 8) {
                        Text(err)
                            .font(.caption)
                            .foregroundColor(.red)
                        Spacer()
                        if let retryText = lastPromptText, !isLoading {
                            Button("Thử lại") {
                                sendMessage(retryText, appendUserBubble: false)
                            }
                            .font(.caption.bold())
                            .foregroundColor(pal.accent)
                        }
                    }
                    .padding(.horizontal)
                    .padding(.vertical, 4)
                    .background(pal.bg)
                }

                if voice.isRecording {
                    HStack {
                        Text(voice.transcript.isEmpty ? (voice.inputLanguage == "vi-VN" ? "Đang nghe tiếng Việt..." : "Đang nghe tiếng Anh...") : voice.transcript)
                            .font(.caption)
                            .foregroundColor(pal.ink)
                        Spacer()
                        Button("Gửi ngay") {
                            voice.stopAndCommit()
                        }
                        .font(.caption.bold())
                        .foregroundColor(pal.green)
                    }
                    .padding(.horizontal)
                    .padding(.vertical, 6)
                    .background(Color.red.opacity(0.12))
                }

                HStack(spacing: 8) {
                    Button {
                        voice.toggleLanguage()
                    } label: {
                        Text(voice.inputLanguage == "vi-VN" ? "VI" : "EN")
                            .font(.caption2.bold())
                            .padding(.horizontal, 7)
                            .padding(.vertical, 6)
                            .background(voice.inputLanguage == "vi-VN" ? pal.accent.opacity(0.18) : pal.cardSub)
                            .foregroundColor(voice.inputLanguage == "vi-VN" ? pal.accent : pal.ink)
                            .cornerRadius(8)
                    }
                    .buttonStyle(.plain)
                    .disabled(voice.isRecording)

                    Button {
                        isInputFocused = false
                        voice.start { spoken in
                            inputText = spoken
                            sendMessage(spoken, usedMic: true)
                        }
                    } label: {
                        Image(systemName: voice.isRecording ? "stop.circle.fill" : "mic.fill")
                            .font(.title3)
                            .foregroundColor(voice.isRecording ? .red : pal.green)
                            .padding(6)
                    }

                    TextField(voice.inputLanguage == "vi-VN" ? "Nói hoặc nhập tiếng Việt..." : "Nhập tiếng Anh hoặc tiếng Việt...", text: $inputText)
                        .focused($isInputFocused)
                        .submitLabel(.send)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .background(pal.cardSub)
                        .foregroundColor(pal.ink)
                        .cornerRadius(10)
                        .onSubmit {
                            isInputFocused = false
                            sendMessage(inputText)
                        }

                    Button {
                        isInputFocused = false
                        sendMessage(inputText)
                    } label: {
                        Image(systemName: "paperplane.fill")
                            .foregroundColor(.white)
                            .padding(10)
                            .background(inputText.trimmingCharacters(in: .whitespaces).isEmpty ? pal.muted : pal.accent)
                            .cornerRadius(10)
                    }
                    .disabled(inputText.trimmingCharacters(in: .whitespaces).isEmpty || isLoading)
                }
                .padding(.horizontal)
                .padding(.vertical, 8)
                .background(pal.card)
            }
            .background(pal.bg.ignoresSafeArea())
            .navigationTitle("Gia sư AI")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(pal.bg, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { showSettings = true } label: {
                        Image(systemName: "gearshape.fill").foregroundColor(pal.accent)
                    }
                }
                ToolbarItem(placement: .principal) {
                    Menu {
                        ForEach(scenarioOptions, id: \.self) { option in
                            Button {
                                scenario = option
                            } label: {
                                if option == scenario {
                                    Label(option, systemImage: "checkmark")
                                } else {
                                    Text(option)
                                }
                            }
                        }
                        Divider()
                        Button {
                            showTopicSheet = true
                        } label: {
                            Label("Chủ đề mới...", systemImage: "plus.circle")
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Text(scenario)
                                .font(.subheadline.bold())
                                .lineLimit(1)
                            Image(systemName: "chevron.down")
                                .font(.caption2.bold())
                        }
                        .foregroundColor(pal.ink)
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    HStack(spacing: 8) {
                        if speaker.isSpeaking {
                            Button {
                                speaker.stop()
                            } label: {
                                Image(systemName: "stop.circle.fill")
                                    .foregroundColor(.red)
                            }
                            .accessibilityLabel("Dừng đọc")
                        }
                        Button {
                            resetConversation()
                        } label: {
                            Image(systemName: "arrow.counterclockwise")
                                .foregroundColor(pal.accent)
                        }
                        .accessibilityLabel("Làm mới")
                    }
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button {
                        isInputFocused = false
                    } label: {
                        Label("Ẩn bàn phím", systemImage: "keyboard.chevron.compact.down")
                            .font(.caption.bold())
                    }
                }
            }
            .onAppear {
                syncSpeakerLevelOffset()
                loadAndAutoGreetIfNeeded()
            }
            .onChange(of: messages.count) { _, _ in
                let saved = messages.map {
                    SavedChatMessage(
                        id: $0.id,
                        isUser: $0.isUser,
                        text: $0.text,
                        viTranslation: $0.viTranslation,
                        suggestion: $0.suggestion,
                        correctedEn: $0.correctedEn,
                        naturalEn: $0.naturalEn,
                        explainVi: $0.explainVi,
                        saveWordEn: $0.saveWordEn,
                        saveWordVi: $0.saveWordVi
                    )
                }
                store.saveAIChatMessages(saved)
            }
            .onChange(of: speaker.isSpeaking) { _, speaking in
                if handsFreeMode && !speaking && !isLoading && !voice.isRecording && !coachChecker.isRecording {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                        if handsFreeMode && !speaker.isSpeaking && !isLoading && !voice.isRecording {
                            voice.start { spoken in
                                sendMessage(spoken, usedMic: true)
                            }
                        }
                    }
                }
            }
            .onDisappear {
                handsFreeMode = false
                isInputFocused = false
                activeTask?.cancel()
                activeTask = nil
                isLoading = false
                speaker.stop()
                if voice.isRecording {
                    voice.stopAndCommit()
                }
                if coachChecker.isRecording {
                    coachChecker.stopAndEvaluate()
                }
            }
            .sheet(isPresented: $showProfileSheet) {
                LearnerProfileSheet()
                    .environmentObject(store)
                    .preferredColorScheme(store.selectedTheme.colorScheme)
            }
            .sheet(isPresented: $showDrillSheet) {
                ErrorDrillSheet()
                    .environmentObject(store)
                    .preferredColorScheme(store.selectedTheme.colorScheme)
            }
            .sheet(isPresented: $showReportSheet) {
                DailyReportSheet()
                    .environmentObject(store)
                    .preferredColorScheme(store.selectedTheme.colorScheme)
            }
            .sheet(isPresented: $showTranslateSheet) {
                CoachTranslateSheet()
                    .environmentObject(store)
                    .preferredColorScheme(store.selectedTheme.colorScheme)
            }
            .sheet(isPresented: $showPronounceSheet) {
                CoachPronunciationSheet()
                    .environmentObject(store)
                    .preferredColorScheme(store.selectedTheme.colorScheme)
            }
            .sheet(isPresented: $showTopicSheet) {
                CoachTopicPickerSheet { topic in
                    applySelectedTopic(topic)
                }
                .environmentObject(store)
                .preferredColorScheme(store.selectedTheme.colorScheme)
            }
            .sheet(isPresented: $showEmailSheet) {
                CoachEmailWriterSheet()
                    .environmentObject(store)
                    .preferredColorScheme(store.selectedTheme.colorScheme)
            }
        }
    }

    private func chatBubble(_ msg: ChatMessage) -> some View {
        let pal = store.palette
        return HStack {
            if msg.isUser { Spacer() }
            VStack(alignment: .leading, spacing: 6) {
                Text(msg.text)
                    .font(.subheadline)
                    .foregroundColor(msg.isUser ? .white : pal.ink)

                if let vi = msg.viTranslation, !vi.isEmpty {
                    Text(vi)
                        .font(.caption)
                        .foregroundColor(msg.isUser ? .white.opacity(0.85) : pal.muted)
                }

                if !msg.isUser, let corrected = msg.correctedEn, !corrected.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            Text("Sửa chuẩn:")
                                .font(.caption2.bold())
                                .foregroundColor(pal.green)
                            Spacer()
                            Button {
                                speaker.speak(corrected, rate: SpeechSpeaker.slowRate)
                            } label: {
                                Image(systemName: "speaker.wave.2.fill")
                                    .font(.caption2)
                                    .foregroundColor(pal.accent)
                            }
                            Button {
                                activeCorrectionMsgID = msg.id
                                coachChecker.startRecording(targetWord: corrected)
                            } label: {
                                let isRec = coachChecker.isRecording && activeCorrectionMsgID == msg.id
                                Label(isRec ? "Chấm" : "Nói lại", systemImage: isRec ? "stop.circle.fill" : "mic.fill")
                                    .font(.caption2.bold())
                                    .foregroundColor(isRec ? .red : pal.green)
                            }
                            Button {
                                activeCorrectionMsgID = msg.id
                                speaker.speak(corrected, rate: SpeechSpeaker.normalRate, language: "en-US") {
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                                        coachChecker.startRecording(targetWord: corrected)
                                    }
                                }
                            } label: {
                                Label("Shadowing", systemImage: "repeat.circle.fill")
                                    .font(.caption2.bold())
                                    .foregroundColor(pal.accent)
                            }
                        }
                        Text(corrected)
                            .font(.caption.bold())
                            .foregroundColor(pal.ink)

                        if let natural = msg.naturalEn, !natural.isEmpty {
                            HStack(spacing: 6) {
                                Text("Tự nhiên hơn: \(natural)")
                                    .font(.caption2)
                                    .foregroundColor(pal.muted)
                                Spacer()
                                Button {
                                    speaker.speak(natural, rate: SpeechSpeaker.normalRate)
                                } label: {
                                    Image(systemName: "speaker.wave.2")
                                        .font(.caption2)
                                        .foregroundColor(pal.accent)
                                }
                            }
                        }

                        if let explain = msg.explainVi, !explain.isEmpty {
                            Button {
                                withAnimation {
                                    if expandedExplainIDs.contains(msg.id) {
                                        expandedExplainIDs.remove(msg.id)
                                    } else {
                                        expandedExplainIDs.insert(msg.id)
                                    }
                                }
                            } label: {
                                Label(expandedExplainIDs.contains(msg.id) ? "Ẩn giải thích" : "Tại sao sai?", systemImage: "questionmark.circle.fill")
                                    .font(.caption2.bold())
                                    .foregroundColor(pal.accent)
                            }
                            .buttonStyle(.plain)

                            if expandedExplainIDs.contains(msg.id) {
                                Text(explain)
                                    .font(.caption2)
                                    .foregroundColor(pal.ink)
                                    .padding(6)
                                    .background(pal.card)
                                    .cornerRadius(6)
                            }
                        }

                        if activeCorrectionMsgID == msg.id && !coachChecker.feedbackMessage.isEmpty {
                            Text(coachChecker.feedbackMessage)
                                .font(.caption2)
                                .foregroundColor(pal.ink)
                        }
                    }
                    .padding(8)
                    .background(pal.cardSub)
                    .cornerRadius(8)
                }

                if !msg.isUser, let wEn = msg.saveWordEn, !wEn.isEmpty, let wVi = msg.saveWordVi, !wVi.isEmpty {
                    let alreadySaved = store.wordExists(wEn)
                    Button {
                        if !alreadySaved {
                            store.addCustomWord(word: wEn, ipa: "", vi: wVi, ex: msg.text, pos: "Cụm từ AI")
                        }
                    } label: {
                        Label(alreadySaved ? "Đã lưu '\(wEn)' vào SRS" : "+ Lưu '\(wEn)' vào SRS", systemImage: alreadySaved ? "checkmark.circle.fill" : "plus.circle.fill")
                            .font(.caption2.bold())
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background((alreadySaved ? pal.green : pal.accent).opacity(0.14))
                            .foregroundColor(alreadySaved ? pal.green : pal.accent)
                            .cornerRadius(8)
                    }
                    .buttonStyle(.plain)
                    .disabled(alreadySaved)
                }

                if !msg.isUser {
                    HStack(spacing: 12) {
                        Button {
                            let lang = isLikelyVietnamese(msg.text) ? "vi-VN" : "en-US"
                            speaker.speak(msg.text, rate: SpeechSpeaker.normalRate, language: lang)
                        } label: {
                            Label("Nghe", systemImage: "speaker.wave.2.fill")
                                .font(.caption2.bold())
                        }
                        if !isLikelyVietnamese(msg.text) {
                            Button {
                                speaker.speak(msg.text, rate: SpeechSpeaker.slowRate, language: "en-US")
                            } label: {
                                Label("Chậm", systemImage: "tortoise.fill")
                                    .font(.caption2.bold())
                            }
                        }
                        if let hint = msg.suggestion, !hint.isEmpty {
                            Button {
                                inputText = hint
                            } label: {
                                Label("Gợi ý trả lời", systemImage: "lightbulb.fill")
                                    .font(.caption2.bold())
                            }
                        }
                    }
                    .foregroundColor(pal.accent)
                }
            }
            .padding(12)
            .background(msg.isUser ? pal.accent : pal.card)
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(msg.isUser ? Color.clear : pal.border, lineWidth: 1))
            .cornerRadius(14)
            if !msg.isUser { Spacer() }
        }
    }

    private func loadAndAutoGreetIfNeeded() {
        if !hasLoadedHistory {
            hasLoadedHistory = true
            if !store.savedAIChat.isEmpty {
                messages = store.savedAIChat.map {
                    ChatMessage(
                        id: $0.id,
                        isUser: $0.isUser,
                        text: $0.text,
                        viTranslation: $0.viTranslation,
                        suggestion: $0.suggestion,
                        correctedEn: $0.correctedEn,
                        naturalEn: $0.naturalEn,
                        explainVi: $0.explainVi,
                        saveWordEn: $0.saveWordEn,
                        saveWordVi: $0.saveWordVi
                    )
                }
            }
        }

        if store.shouldAutoGreetAIToday() || messages.isEmpty {
            store.markAIGreetedToday()
            let plan = store.dailyStudyPlan()
            if let firstWeak = plan.weakWords.first {
                let weakNames = plan.weakWords.prefix(3).map { "\($0.word) (\($0.vi))" }.joined(separator: ", ")
                let msg = ChatMessage(
                    isUser: false,
                    text: "Welcome back! Can you make a short sentence with '\(firstWeak.word)'?",
                    viTranslation: "Chào ngày mới! Bạn đang có từ hay quên: \(weakNames). Hôm nay thử đặt 1 câu ngắn với '\(firstWeak.word)' xem sao nhé!",
                    suggestion: "We need \(firstWeak.word.lowercased()) today."
                )
                messages.append(msg)
            } else {
                let firstNote = (store.learnerProfile.companionNotes ?? []).first
                let noteLine = firstNote != nil ? " Mình vẫn nhớ mục tiêu của bạn: \(firstNote!)." : ""
                let msg = ChatMessage(
                    isUser: false,
                    text: "Hey there! Ready for a quick English step today?",
                    viTranslation: "Chào bạn đồng hành! Chuỗi hiện tại: \(store.streakCount) ngày.\(noteLine) Hôm nay gợi ý: \(plan.headline). Bạn muốn trò chuyện tự do hay bấm 'Hôm nay học gì?'?",
                    suggestion: "I am ready to practice English today."
                )
                messages.append(msg)
            }
        }
    }

    private func requestDailyCoaching() {
        isInputFocused = false
        errorNotice = nil
        let plan = store.dailyStudyPlan()
        messages.append(ChatMessage(
            isUser: true,
            text: "Hôm nay tôi nên học gì?",
            viTranslation: nil,
            suggestion: nil
        ))

        let apiKey = store.geminiAPIKey
        guard !apiKey.isEmpty else {
            let offlineMsg = ChatMessage(
                isUser: false,
                text: "Today, let's review your words and practice one short sentence!",
                viTranslation: "Lộ trình gợi ý hôm nay cho bạn:\n1. \(plan.vocabTask)\n2. \(plan.grammarTask)\n3. \(plan.speakingTask)\n\n(Mẹo: Nhập Gemini API Key trong ⚙️ Cài đặt để AI hỏi đáp theo từng từ bạn đang học.)",
                suggestion: "I am ready to review my words today."
            )
            messages.append(offlineMsg)
            speaker.speak(offlineMsg.text, rate: SpeechSpeaker.normalRate)
            return
        }

        activeTask?.cancel()
        let reqSession = activeSessionID
        isLoading = true
        let prompt = """
        You are a warm, practical English tutor for a Vietnamese learner. \(store.effectiveLearnerLevel().level.teachingRule)
        \(plan.aiContextPrompt)
        Task:
        1. In reply_vi: Give a clear, encouraging 3-bullet Vietnamese study plan for TODAY using their exact lesson/SRS numbers and today's grammar focus.
        2. In reply_en: Ask 1 very simple, friendly warm-up English question (5-8 words) using one of their sample words today.
        3. In next_hint_en: Provide 1 simple sample English answer (5-8 words) the learner can say back.
        Respond in JSON matching the schema.
        """

        guard let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/gemini-3.5-flash-lite:generateContent") else {
            isLoading = false
            return
        }

        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 20
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(apiKey, forHTTPHeaderField: "x-goog-api-key")

        let body: [String: Any] = [
            "contents": [["parts": [["text": prompt]]]],
            "generationConfig": [
                "maxOutputTokens": 480,
                "responseMimeType": "application/json",
                "responseSchema": [
                    "type": "OBJECT",
                    "properties": [
                        "reply_en": ["type": "STRING"],
                        "reply_vi": ["type": "STRING"],
                        "next_hint_en": ["type": "STRING"],
                        "corrected_en": ["type": "STRING"],
                        "natural_en": ["type": "STRING"],
                        "mistake_note_vi": ["type": "STRING"]
                    ],
                    "required": ["reply_en", "reply_vi", "next_hint_en"]
                ]
            ]
        ]
        req.httpBody = try? JSONSerialization.data(withJSONObject: body)

        let task = URLSession.shared.dataTask(with: req) { data, _, error in
            DispatchQueue.main.async {
                guard reqSession == self.activeSessionID else { return }
                if let error = error, (error as NSError).code == NSURLErrorCancelled { return }
                self.isLoading = false
                self.activeTask = nil
                if let error = error {
                    self.errorNotice = "Lỗi kết nối: \(error.localizedDescription)"
                    return
                }
                guard let data = data,
                      let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let candidates = root["candidates"] as? [[String: Any]],
                      let content = candidates.first?["content"] as? [String: Any],
                      let parts = content["parts"] as? [[String: Any]],
                      let text = parts.first?["text"] as? String,
                      let jsonData = text.data(using: .utf8),
                      let payload = try? JSONDecoder().decode(GeminiTutorPayload.self, from: jsonData) else {
                    self.errorNotice = "AI không phản hồi đúng định dạng. Vui lòng thử lại."
                    return
                }
                self.messages.append(ChatMessage(
                    isUser: false,
                    text: payload.reply_en,
                    viTranslation: payload.reply_vi,
                    suggestion: payload.next_hint_en,
                    correctedEn: payload.corrected_en,
                    naturalEn: payload.natural_en
                ))
                self.speaker.speak(payload.reply_en, rate: SpeechSpeaker.normalRate)
            }
        }
        activeTask = task
        task.resume()
    }

    private func consolidateSessionMemory() {
        let recent = messages.suffix(8).map { ($0.isUser ? "User: " : "AI: ") + $0.text }.joined(separator: " | ")
        let weak = store.weakWords(limit: 2).map(\.word).joined(separator: ", ")
        let fallbackSummary = weak.isEmpty
            ? "Đã luyện \(scenario) (\(store.dailyNewCount + store.dailyReviewCount) từ hôm nay)."
            : "Đã luyện \(scenario); cần chú ý thêm từ: \(weak)."

        let apiKey = store.geminiAPIKey
        guard !apiKey.isEmpty else {
            store.recordCompanionNote(fallbackSummary)
            messages.append(ChatMessage(
                isUser: false,
                text: "Session saved to memory!",
                viTranslation: "Mình đã tổng kết và ghi nhớ buổi học hôm nay: \(fallbackSummary)",
                suggestion: nil
            ))
            return
        }

        isLoading = true
        let prompt = """
        Summarize the learner's key progress or pattern from this short session into 1 concise Vietnamese memory note (under 14 words) so you remember it next time:
        \(recent)
        Return JSON: {"memory_note_vi": "..."}
        """
        guard let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/gemini-3.5-flash-lite:generateContent") else {
            isLoading = false
            return
        }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 15
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(apiKey, forHTTPHeaderField: "x-goog-api-key")
        let body: [String: Any] = [
            "contents": [["parts": [["text": prompt]]]],
            "generationConfig": [
                "maxOutputTokens": 120,
                "responseMimeType": "application/json",
                "responseSchema": [
                    "type": "OBJECT",
                    "properties": ["memory_note_vi": ["type": "STRING"]],
                    "required": ["memory_note_vi"]
                ]
            ]
        ]
        req.httpBody = try? JSONSerialization.data(withJSONObject: body)
        URLSession.shared.dataTask(with: req) { data, _, _ in
            DispatchQueue.main.async {
                self.isLoading = false
                var savedNote = fallbackSummary
                if let data = data,
                   let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let candidates = root["candidates"] as? [[String: Any]],
                   let content = candidates.first?["content"] as? [String: Any],
                   let parts = content["parts"] as? [[String: Any]],
                   let text = parts.first?["text"] as? String,
                   let jsonData = text.data(using: .utf8),
                   let obj = try? JSONSerialization.jsonObject(with: jsonData) as? [String: Any],
                   let note = obj["memory_note_vi"] as? String, !note.isEmpty {
                    savedNote = note
                }
                self.store.recordCompanionNote(savedNote)
                self.messages.append(ChatMessage(
                    isUser: false,
                    text: "I saved today's takeaway!",
                    viTranslation: "Mình đã tổng kết và ghi nhớ vào hồ sơ đồng hành: \(savedNote)",
                    suggestion: nil
                ))
            }
        }.resume()
    }

    private func applySelectedTopic(_ topic: CoachTopicItem) {
        activeTask?.cancel()
        activeTask = nil
        activeSessionID = UUID()
        isLoading = false
        isInputFocused = false
        errorNotice = nil
        speaker.stop()
        if voice.isRecording {
            voice.stopAndCommit()
        }
        scenario = topic.title
        activeRoleHint = topic.rolePrompt
        let opening = ChatMessage(
            isUser: false,
            text: topic.openingEn,
            viTranslation: topic.openingVi,
            suggestion: topic.hintEn
        )
        messages = [opening]
        speaker.speak(opening.text, rate: SpeechSpeaker.normalRate)
    }

    private func startQuickChallenge() {
        activeTask?.cancel()
        activeTask = nil
        activeSessionID = UUID()
        isLoading = false
        isInputFocused = false
        errorNotice = nil
        speaker.stop()
        if voice.isRecording {
            voice.stopAndCommit()
        }
        let lvl = store.effectiveLearnerLevel().level
        let challengeMsg: ChatMessage
        switch scenario {
        case "Đàm phán giá với NCC":
            challengeMsg = ChatMessage(
                isUser: false,
                text: "Our unit price is $3.50 for 500 pieces. Can you confirm?",
                viTranslation: "Thử thách 60s (3 lượt): Mình đang đóng vai Nhà cung cấp báo giá $3.50 cho 500 cái. Bạn hãy trả lời bằng tiếng Anh để xin giá tốt hơn hoặc hỏi giảm giá nếu đặt nhiều nhé!",
                suggestion: "Can you offer $3.00 if we order 1,000 units?"
            )
        case "Hỏi mẫu & MOQ phụ kiện":
            challengeMsg = ChatMessage(
                isUser: false,
                text: "Our MOQ is 1,000 units, and sample fee is $20. How many do you need?",
                viTranslation: "Thử thách 60s (3 lượt): Nhà cung cấp báo MOQ 1.000 cái, phí mẫu $20. Bạn hãy hỏi xin 2 mẫu thử và thời gian giao mẫu xem sao!",
                suggestion: "Could you send us 2 free samples and tell us the lead time?"
            )
        case "Phỏng vấn Thu mua":
            challengeMsg = ChatMessage(
                isUser: false,
                text: "Tell me one way you reduce purchasing cost without hurting quality.",
                viTranslation: "Thử thách 60s (3 lượt): Phỏng vấn Thu mua (cấp độ \(lvl.shortLabel)). Hãy trả lời ngắn gọn 1 câu tiếng Anh về cách bạn tối ưu giá mà vẫn giữ chất lượng!",
                suggestion: "We compare 3 suppliers and check samples carefully first."
            )
        default:
            challengeMsg = ChatMessage(
                isUser: false,
                text: "Quick challenge! Tell me what you did at work today in one sentence.",
                viTranslation: "Thử thách 60s (3 lượt): Bạn hãy nói 1 câu tiếng Anh ngắn kể về việc bạn làm hôm nay ở công ty nhé!",
                suggestion: "Today I checked supplier prices and sent an email."
            )
        }
        messages.append(challengeMsg)
        speaker.speak(challengeMsg.text, rate: SpeechSpeaker.normalRate)
    }

    private func resetConversation() {
        if scenarios.contains(scenario) { activeRoleHint = nil }
        activeTask?.cancel()
        activeTask = nil
        activeSessionID = UUID()
        isLoading = false
        lastPromptText = nil
        isInputFocused = false
        speaker.stop()
        if voice.isRecording {
            voice.stopAndCommit()
        }
        isLoading = false
        errorNotice = nil
        inputText = ""
        let opening: ChatMessage
        switch scenario {
        case "Đàm phán giá với NCC":
            opening = ChatMessage(
                isUser: false,
                text: "Hello! What target price do you need for this order?",
                viTranslation: "Xin chào! Bạn cần mức giá mục tiêu bao nhiêu cho đơn hàng này?",
                suggestion: "Can you offer a better price for 1,000 units?"
            )
        case "Hỏi mẫu & MOQ phụ kiện":
            opening = ChatMessage(
                isUser: false,
                text: "Hi! Which phone accessory sample would you like to check?",
                viTranslation: "Chào bạn! Bạn muốn xem mẫu phụ kiện điện thoại nào?",
                suggestion: "We need two magnetic phone case samples."
            )
        case "Phỏng vấn Thu mua":
            opening = ChatMessage(
                isUser: false,
                text: "Welcome! How do you check supplier quality before ordering?",
                viTranslation: "Chào mừng bạn! Bạn kiểm tra chất lượng nhà cung cấp trước khi đặt hàng thế nào?",
                suggestion: "We always check samples and delivery lead time first."
            )
        default:
            opening = ChatMessage(
                isUser: false,
                text: "Hello! I am your English partner. How are you today?",
                viTranslation: "Xin chào! Mình là bạn luyện tiếng Anh của bạn. Hôm nay bạn thế nào?",
                suggestion: "I am fine, thank you. How are you?"
            )
        }
        messages = [opening]
    }

    private func syncSpeakerLevelOffset() {
        switch store.effectiveLearnerLevel().level {
        case .beginner: speaker.levelRateOffset = -0.03
        case .elementary: speaker.levelRateOffset = -0.01
        case .intermediate: speaker.levelRateOffset = 0.0
        case .upper: speaker.levelRateOffset = 0.03
        case .advanced: speaker.levelRateOffset = 0.06
        }
    }

    private func isLikelyVietnamese(_ text: String) -> Bool {
        let viChars = CharacterSet(charactersIn: "ăâđêôơưĂÂĐÊÔƠƯàáảãạằắẳẵặầấẩẫậèéẻẽẹềếểễệìíỉĩịòóỏõọồốổỗộờớởỡợùúủũụừứửữựỳýỷỹỵÀÁẢÃẠẰẮẲẴẶẦẤẨẪẬÈÉẺẼẸỀẾỂỄỆÌÍỈĨỊÒÓỎÕỌỒỐỔỖỘỜỚỞỠỢÙÚỦŨỤỪỨỬỮỰỲÝỶỸỴ")
        if text.rangeOfCharacter(from: viChars) != nil {
            return true
        }
        let lower = " " + text.lowercased() + " "
        let keywords = [" toi ", " minh ", " ban ", " khong ", " chua ", " duoc ", " hom nay ", " ngu phap ", " thong ke ", " tieng viet ", " tai sao ", " giup ", " noi ", " hoc "]
        return keywords.contains { lower.contains($0) }
    }

    private func sendMessage(_ raw: String, appendUserBubble: Bool = true, usedMic: Bool = false) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let apiKey = store.geminiAPIKey
        guard !apiKey.isEmpty else {
            errorNotice = "Vui lòng bấm biểu tượng bánh răng ⚙️ góc trên để nhập Gemini API Key trước nhé."
            return
        }
        if appendUserBubble {
            inputText = ""
            messages.append(ChatMessage(isUser: true, text: trimmed, viTranslation: nil, suggestion: nil))
            store.incrementSpeakingTurns(usedMic: usedMic)
        }
        lastPromptText = trimmed
        errorNotice = nil

        activeTask?.cancel()
        let reqSession = activeSessionID
        isLoading = true
        let historyText = messages.suffix(12).map { ($0.isUser ? "User: " : "Companion: ") + $0.text }.joined(separator: "\n")
        let effectiveLvl = store.effectiveLearnerLevel().level
        let levelRule = beginnerMode
            ? "\(effectiveLvl.teachingRule) Keep reply extra short (5-8 simple words). Always check the user's latest English sentence: if they made any grammar/word mistake, provide corrected_en (exact fixed sentence), natural_en (concise native version), and a short Vietnamese mistake_note_vi (under 10 words); if already perfect, leave those 3 empty."
            : "\(effectiveLvl.teachingRule) Provide corrected_en, natural_en, and mistake_note_vi only if user made a mistake or could sound much more natural; otherwise leave them empty."
        let isUserVietnamese = isLikelyVietnamese(trimmed) || voice.inputLanguage == "vi-VN"
        let planContext = store.dailyStudyPlan().aiContextPrompt
        let roleInstruction: String
        if scenario == "Đàm phán giá với NCC" || scenario == "Hỏi mẫu & MOQ phụ kiện" {
            roleInstruction = "You are Lexi, the learner's warm long-term English companion ('người bạn đồng hành'). In English (reply_en), roleplay as the Supplier/Partner (Nhà cung cấp) and keep the learner as the Buyer (Người mua hàng). In Vietnamese (reply_vi & mistake_note_vi), speak like a supportive buddy."
        } else if let customRole = activeRoleHint, !customRole.isEmpty {
            roleInstruction = "You are Lexi, the learner's warm long-term English companion ('người bạn đồng hành'). In English (reply_en), \(customRole). In Vietnamese (reply_vi & mistake_note_vi), speak like a supportive buddy."
        } else {
            roleInstruction = "You are Lexi, a smart, warm, observant long-term English companion ('người bạn đồng hành') walking alongside this Vietnamese learner every day. Remember their goals, encourage their progress, and adapt naturally."
        }
        let prompt = """
        \(roleInstruction) Scenario: \(scenario).
        Learner context: \(planContext)
        Auto Skill Router (detect intent automatically):
        - If user asks to write/fix a message or email to a supplier/colleague: provide a ready-to-use polite English message in reply_en, Vietnamese summary in reply_vi, and 1 useful purchasing word in save_word_en/save_word_vi.
        - If user asks "tại sao" / grammar explanation: explain clearly in Vietnamese in reply_vi (and explain_vi if correcting a sentence).
        - Whenever you introduce or correct a useful vocabulary word or short phrase (1-3 words) worth adding to flashcards, put it in save_word_en and its short Vietnamese meaning in save_word_vi; otherwise leave them empty.
        - Whenever you populate corrected_en, also put a 1-sentence Vietnamese explanation ("Tại sao sai?") in explain_vi.
        Detected user input language: \(isUserVietnamese ? "VIETNAMESE (user is speaking/asking in Vietnamese — MUST reply primarily in Vietnamese!)" : "ENGLISH")
        Language & Coaching Rules:
        - When user input is VIETNAMESE:
          1. In reply_vi: Answer their exact Vietnamese question/request directly, warmly, and accurately in natural Vietnamese. If they ask about today's progress/stats/grammar, report the EXACT numbers from Learner context (do NOT invent or say they completed something if the count is 0).
          2. In reply_en: Give 1 short, encouraging English phrase or sample sentence that matches reply_vi (NEVER contradict reply_vi). If it is purely a Vietnamese chat/question with no English sample needed, keep reply_en empty "".
          3. In next_hint_en: Give 1 short English sentence the learner can say next to practice.
          4. Leave corrected_en, natural_en, and mistake_note_vi empty unless they asked you to translate/check a specific English sentence.
        - When user input is ENGLISH (roleplay or conversation practice):
          \(levelRule)
          Provide natural reply_en (staying in character), accurate Vietnamese translation in reply_vi, and next_hint_en.
        Conversation:
        \(historyText)
        - Mistake Code Rule: Whenever you fill mistake_note_vi, also set mistake_code to ONE canonical snake_case key (e.g. subject_verb_agreement, past_tense, missing_article, preposition_usage, plural_s, word_order, tense_mismatch, verb_form, vocabulary_choice, ending_sound) so repeated mistakes group accurately.
        - Companion Memory Rule: Only if the learner shares a new lasting goal, work context, preference, or learning habit worth remembering on future days, put a concise Vietnamese note (under 12 words) in memory_note_vi; otherwise leave memory_note_vi empty.
        Respond in JSON matching the schema.
        """

        guard let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/gemini-3.5-flash-lite:generateContent") else {
            isLoading = false
            return
        }

        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 20
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(apiKey, forHTTPHeaderField: "x-goog-api-key")

        let body: [String: Any] = [
            "contents": [["parts": [["text": prompt]]]],
            "generationConfig": [
                "maxOutputTokens": 280,
                "responseMimeType": "application/json",
                "responseSchema": [
                    "type": "OBJECT",
                    "properties": [
                        "reply_en": ["type": "STRING"],
                        "reply_vi": ["type": "STRING"],
                        "next_hint_en": ["type": "STRING"],
                        "corrected_en": ["type": "STRING"],
                        "natural_en": ["type": "STRING"],
                        "explain_vi": ["type": "STRING"],
                        "save_word_en": ["type": "STRING"],
                        "save_word_vi": ["type": "STRING"],
                        "mistake_note_vi": ["type": "STRING"],
                        "mistake_code": ["type": "STRING", "enum": ["subject_verb_agreement", "past_tense", "missing_article", "preposition_usage", "plural_s", "word_order", "tense_mismatch", "verb_form", "vocabulary_choice", "ending_sound", "other"]],
                        "memory_note_vi": ["type": "STRING"]
                    ],
                    "required": ["reply_en", "reply_vi", "next_hint_en"]
                ],
                "thinkingConfig": ["thinkingLevel": "MINIMAL"]
            ]
        ]
        req.httpBody = try? JSONSerialization.data(withJSONObject: body)

        let task = URLSession.shared.dataTask(with: req) { data, response, err in
            DispatchQueue.main.async {
                guard reqSession == self.activeSessionID else { return }
                if let err = err, (err as NSError).code == NSURLErrorCancelled { return }
                self.isLoading = false
                self.activeTask = nil
                if let err = err {
                    self.errorNotice = "Mất kết nối mạng: \(err.localizedDescription)"
                    return
                }
                let status = (response as? HTTPURLResponse)?.statusCode ?? 0
                if status == 401 || status == 403 {
                    self.errorNotice = "API Key Gemini không hợp lệ. Vui lòng kiểm tra lại ở tab Cài đặt."
                    return
                }
                if status == 429 {
                    self.errorNotice = "API Key đang hết lượt miễn phí trong phút này. Đợi vài giây rồi thử lại nhé."
                    return
                }
                guard let data = data,
                      let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let candidates = root["candidates"] as? [[String: Any]],
                      let content = candidates.first?["content"] as? [String: Any],
                      let parts = content["parts"] as? [[String: Any]],
                      let jsonText = parts.first?["text"] as? String,
                      let jsonData = jsonText.data(using: .utf8),
                      let payload = try? JSONDecoder().decode(GeminiTutorPayload.self, from: jsonData) else {
                    self.errorNotice = "Không đọc được phản hồi từ Gemini (mã \(status)). Thử lại nhé."
                    return
                }
                if let mNote = payload.mistake_note_vi, !mNote.isEmpty {
                    self.store.recordAICoachMistake(
                        mNote,
                        code: payload.mistake_code,
                        originalSample: self.lastPromptText,
                        correctedSample: payload.corrected_en
                    )
                }
                if let memNote = payload.memory_note_vi, !memNote.isEmpty {
                    self.store.recordCompanionNote(memNote)
                }
                let primaryText: String
                let secondaryText: String?
                let speakLang: String
                if isUserVietnamese {
                    primaryText = payload.reply_vi.isEmpty ? payload.reply_en : payload.reply_vi
                    let enTrim = payload.reply_en.trimmingCharacters(in: .whitespacesAndNewlines)
                    secondaryText = (!enTrim.isEmpty && enTrim != primaryText) ? "Mẫu câu tiếng Anh: \(enTrim)" : nil
                    speakLang = self.isLikelyVietnamese(primaryText) ? "vi-VN" : "en-US"
                } else {
                    primaryText = payload.reply_en.isEmpty ? payload.reply_vi : payload.reply_en
                    secondaryText = payload.reply_vi
                    speakLang = "en-US"
                }
                let bot = ChatMessage(
                    isUser: false,
                    text: primaryText,
                    viTranslation: secondaryText,
                    suggestion: payload.next_hint_en,
                    correctedEn: payload.corrected_en,
                    naturalEn: payload.natural_en,
                    explainVi: payload.explain_vi,
                    saveWordEn: payload.save_word_en,
                    saveWordVi: payload.save_word_vi
                )
                self.messages.append(bot)
                self.speaker.speak(primaryText, rate: SpeechSpeaker.normalRate, language: speakLang)
            }
        }
        activeTask = task
        task.resume()
    }
}


struct CoachEmailResult: Decodable {
    let chat_msg_en: String
    let email_subject: String
    let email_body: String
    let notes_vi: String
}

struct CoachEmailWriterSheet: View {
    @EnvironmentObject var store: WordStore
    @Environment(\.dismiss) var dismiss
    @StateObject private var speaker = SpeechSpeaker.shared
    @State private var draftInput: String = ""
    @State private var result: CoachEmailResult? = nil
    @State private var isLoading: Bool = false
    @State private var copiedTag: String? = nil
    @FocusState private var isFocused: Bool

    private let templates = [
        "Hỏi báo giá và MOQ cho 1.000 ốp lưng từ tính",
        "Giục NCC gửi hàng đúng hẹn thứ Sáu tuần này",
        "Báo có 20 sản phẩm bị trầy xước và xin đổi bù",
        "Xác nhận đã chuyển khoản cọc 30% đơn hàng"
    ]

    var body: some View {
        let pal = store.palette
        NavigationStack {
            List {
                Section("Nhập ý tiếng Việt hoặc nháp tiếng Anh") {
                    TextField("VD: Xin báo giá mới nhất và thời gian giao...", text: $draftInput, axis: .vertical)
                        .lineLimit(2...5)
                        .focused($isFocused)
                        .listRowBackground(pal.card)

                    Button {
                        generateEmail()
                    } label: {
                        HStack {
                            Spacer()
                            if isLoading { ProgressView().padding(.trailing, 6) }
                            Text(isLoading ? "Đang soạn 2 phiên bản..." : "Soạn Tin nhắn & Email NCC")
                                .font(.subheadline.bold())
                            Spacer()
                        }
                        .padding(.vertical, 6)
                        .foregroundColor(.white)
                        .background(draftInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? Color.gray : pal.accent)
                        .cornerRadius(10)
                    }
                    .buttonStyle(.plain)
                    .disabled(isLoading || draftInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .listRowBackground(pal.card)
                }

                Section("Mẫu Thu mua hay dùng") {
                    ForEach(templates, id: \.self) { tpl in
                        Button {
                            draftInput = tpl
                            generateEmail()
                        } label: {
                            HStack {
                                Text(tpl)
                                    .font(.caption)
                                    .foregroundColor(pal.ink)
                                Spacer()
                                Image(systemName: "arrow.up.left.circle.fill")
                                    .foregroundColor(pal.accent)
                            }
                        }
                        .buttonStyle(.plain)
                        .listRowBackground(pal.card)
                    }
                }

                if let res = result {
                    Section("1. Nhắn nhanh (WeChat / Zalo / WhatsApp)") {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(res.chat_msg_en)
                                .font(.subheadline)
                                .foregroundColor(pal.ink)
                            HStack(spacing: 14) {
                                Button {
                                    UIPasteboard.general.string = res.chat_msg_en
                                    copiedTag = "chat"
                                } label: {
                                    Label(copiedTag == "chat" ? "Đã chép!" : "Chép tin nhắn", systemImage: "doc.on.doc")
                                        .font(.caption.bold())
                                        .foregroundColor(pal.green)
                                }
                                .buttonStyle(.plain)

                                Button {
                                    speaker.speak(res.chat_msg_en, rate: SpeechSpeaker.normalRate)
                                } label: {
                                    Label("Nghe", systemImage: "speaker.wave.2.fill")
                                        .font(.caption.bold())
                                        .foregroundColor(pal.accent)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.vertical, 4)
                        .listRowBackground(pal.card)
                    }

                    Section("2. Email trang trọng gửi NCC") {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Subject: \(res.email_subject)")
                                .font(.caption.bold())
                                .foregroundColor(pal.accent)
                            Text(res.email_body)
                                .font(.caption)
                                .foregroundColor(pal.ink)
                            HStack(spacing: 14) {
                                Button {
                                    UIPasteboard.general.string = "Subject: \(res.email_subject)\n\n\(res.email_body)"
                                    copiedTag = "email"
                                } label: {
                                    Label(copiedTag == "email" ? "Đã chép!" : "Chép Email", systemImage: "doc.on.doc")
                                        .font(.caption.bold())
                                        .foregroundColor(pal.green)
                                }
                                .buttonStyle(.plain)

                                Button {
                                    speaker.speak(res.email_body, rate: SpeechSpeaker.normalRate)
                                } label: {
                                    Label("Nghe", systemImage: "speaker.wave.2.fill")
                                        .font(.caption.bold())
                                        .foregroundColor(pal.accent)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.vertical, 4)
                        .listRowBackground(pal.card)
                    }

                    if !res.notes_vi.isEmpty {
                        Section("3. Lưu ý từ vựng & cách viết") {
                            Text(res.notes_vi)
                                .font(.caption)
                                .foregroundColor(pal.muted)
                                .listRowBackground(pal.card)
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(pal.bg.ignoresSafeArea())
            .navigationTitle("Soạn Email & Chat NCC")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Đóng") { dismiss() }
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Ẩn bàn phím") { isFocused = false }
                }
            }
            .onDisappear { speaker.stop() }
        }
    }

    private func generateEmail() {
        let trimmed = draftInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        isFocused = false
        copiedTag = nil
        let apiKey = store.geminiAPIKey
        guard !apiKey.isEmpty else {
            result = offlineEmailFallback(trimmed)
            return
        }
        isLoading = true
        let prompt = """
        You are a Purchasing English Writing Coach. The user is a Vietnamese Buyer writing to a Supplier (NCC).
        User input (Vietnamese or draft English): "\(trimmed)"
        Return JSON:
        - chat_msg_en: short, polite WeChat/Zalo message (1-2 sentences).
        - email_subject: concise professional email subject.
        - email_body: clear, polite short email body from Buyer to Supplier.
        - notes_vi: brief Vietnamese explanation of key purchasing phrases or grammar fixes (under 25 words).
        """
        guard let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/gemini-3.5-flash-lite:generateContent") else {
            isLoading = false
            return
        }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 18
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(apiKey, forHTTPHeaderField: "x-goog-api-key")
        let body: [String: Any] = [
            "contents": [["parts": [["text": prompt]]]],
            "generationConfig": [
                "maxOutputTokens": 420,
                "responseMimeType": "application/json",
                "responseSchema": [
                    "type": "OBJECT",
                    "properties": [
                        "chat_msg_en": ["type": "STRING"],
                        "email_subject": ["type": "STRING"],
                        "email_body": ["type": "STRING"],
                        "notes_vi": ["type": "STRING"]
                    ],
                    "required": ["chat_msg_en", "email_subject", "email_body", "notes_vi"]
                ]
            ]
        ]
        req.httpBody = try? JSONSerialization.data(withJSONObject: body)
        URLSession.shared.dataTask(with: req) { data, _, _ in
            DispatchQueue.main.async {
                self.isLoading = false
                guard let data = data,
                      let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let candidates = root["candidates"] as? [[String: Any]],
                      let content = candidates.first?["content"] as? [String: Any],
                      let parts = content["parts"] as? [[String: Any]],
                      let text = parts.first?["text"] as? String,
                      let jsonData = text.data(using: .utf8),
                      let decoded = try? JSONDecoder().decode(CoachEmailResult.self, from: jsonData) else {
                    self.result = self.offlineEmailFallback(trimmed)
                    return
                }
                self.result = decoded
            }
        }.resume()
    }

    private func offlineEmailFallback(_ text: String) -> CoachEmailResult {
        let low = text.lowercased()
        if low.contains("lỗi") || low.contains("trầy") {
            return CoachEmailResult(
                chat_msg_en: "Hi, we found 20 scratched cases in the last shipment. Can you replace them in our next order?",
                email_subject: "Quality Issue & Replacement Request – Recent Shipment",
                email_body: "Dear Supplier,\n\nWe received the latest shipment, and 20 phone cases were scratched. Could you please arrange replacements in our next order?\n\nBest regards,\nBuyer Team",
                notes_vi: "Dùng 'scratched' (bị trầy) và 'arrange replacements' (sắp xếp đổi bù hàng)."
            )
        }
        return CoachEmailResult(
            chat_msg_en: "Hi! Could you send us your best price and MOQ for 1,000 units, plus the lead time?",
            email_subject: "Quotation & MOQ Inquiry – 1,000 Units",
            email_body: "Dear Supplier,\n\nCould you please share your best quotation, MOQ, and estimated lead time for 1,000 units?\n\nThank you and best regards,\nBuyer Team",
            notes_vi: "Quotation = báo giá; MOQ = số lượng đặt tối thiểu; Lead time = thời gian giao."
        )
    }
}

struct NotificationCenterSheet: View {
    @EnvironmentObject var store: WordStore
    @ObservedObject var reminderManager: StudyReminderManager
    let onOpenSettings: () -> Void
    @Environment(\.dismiss) var dismiss
    @State private var copiedLogs: Bool = false
    @State private var filterMode: Int = 0 // 0: Tất cả, 1: Chưa đọc, 2: Đã đọc

    private var timeFormatter: DateFormatter {
        let df = DateFormatter()
        df.dateFormat = "dd/MM HH:mm:ss"
        return df
    }

    private var filteredLogs: [NotificationLogItem] {
        switch filterMode {
        case 1: return reminderManager.logs.filter { $0.isUnread }
        case 2: return reminderManager.logs.filter { !$0.isUnread }
        default: return reminderManager.logs
        }
    }

    var body: some View {
        let pal = store.palette
        let totalCount = reminderManager.logs.count
        let unreadCount = reminderManager.unreadCount
        let readCount = max(0, totalCount - unreadCount)

        NavigationStack {
            List {
                Section {
                    Picker("Lọc thông báo", selection: $filterMode) {
                        Text("Tất cả (\(totalCount))").tag(0)
                        Text("Chưa đọc (\(unreadCount))").tag(1)
                        Text("Đã đọc (\(readCount))").tag(2)
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(pal.card)

                    HStack(spacing: 8) {
                        Button {
                            reminderManager.markAllAsRead()
                        } label: {
                            Label("Đọc hết", systemImage: "checkmark.circle.fill")
                                .font(.caption2.bold())
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .background(pal.green.opacity(0.15))
                                .foregroundColor(pal.green)
                                .cornerRadius(8)
                        }
                        .buttonStyle(.plain)
                        .disabled(unreadCount == 0)

                        Button {
                            reminderManager.sendTestNotification(plan: store.dailyStudyPlan())
                        } label: {
                            Label("Gửi thử (5s)", systemImage: "paperplane.fill")
                                .font(.caption2.bold())
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .background(pal.accent.opacity(0.15))
                                .foregroundColor(pal.accent)
                                .cornerRadius(8)
                        }
                        .buttonStyle(.plain)

                        Button {
                            onOpenSettings()
                        } label: {
                            Label("Giờ nhắc", systemImage: "gearshape.fill")
                                .font(.caption2.bold())
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .background(pal.cardSub)
                                .foregroundColor(pal.ink)
                                .cornerRadius(8)
                        }
                        .buttonStyle(.plain)
                    }
                    .listRowBackground(pal.card)

                    if !reminderManager.statusMessage.isEmpty {
                        Text(reminderManager.statusMessage)
                            .font(.caption)
                            .foregroundColor(reminderManager.permissionDenied ? .red : pal.accent)
                            .listRowBackground(pal.card)
                    }
                } header: {
                    Text("Bộ lọc & Thao tác")
                }

                Section("Nhật ký thông báo (\(filteredLogs.count))") {
                    if filteredLogs.isEmpty {
                        Text(filterMode == 1 ? "Không có thông báo nào chưa đọc." : (filterMode == 2 ? "Chưa có thông báo nào đã đọc." : "Chưa có nhật ký thông báo nào."))
                            .font(.caption)
                            .foregroundColor(pal.muted)
                            .listRowBackground(pal.card)
                    } else {
                        ForEach(filteredLogs) { item in
                            Button {
                                if item.isUnread {
                                    reminderManager.markAsRead(item.id)
                                }
                            } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack(spacing: 6) {
                                        if item.isUnread {
                                            Circle()
                                                .fill(pal.accent)
                                                .frame(width: 8, height: 8)
                                        }
                                        Text(item.kind)
                                            .font(.caption2.bold())
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(badgeColor(item.kind).opacity(0.16))
                                            .foregroundColor(badgeColor(item.kind))
                                            .cornerRadius(4)
                                        Text(item.isUnread ? "Chưa đọc" : "Đã đọc")
                                            .font(.caption2.bold())
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background((item.isUnread ? pal.accent : Color.gray).opacity(0.14))
                                            .foregroundColor(item.isUnread ? pal.accent : pal.muted)
                                            .cornerRadius(4)
                                        Spacer()
                                        Text(timeFormatter.string(from: item.date))
                                            .font(.caption2)
                                            .foregroundColor(pal.muted)
                                    }
                                    Text(item.title)
                                        .font(.caption.bold())
                                        .foregroundColor(pal.ink)
                                    Text(item.detail)
                                        .font(.caption2)
                                        .foregroundColor(pal.muted)
                                }
                                .padding(.vertical, 3)
                                .opacity(item.isUnread ? 1.0 : 0.78)
                            }
                            .buttonStyle(.plain)
                            .listRowBackground(item.isUnread ? pal.accent.opacity(0.06) : pal.card)
                        }

                        Button {
                            UIPasteboard.general.string = reminderManager.exportDiagnosticsText()
                            copiedLogs = true
                        } label: {
                            Label(copiedLogs ? "Đã chép toàn bộ log!" : "Chép log để báo lỗi", systemImage: "doc.on.doc")
                                .font(.caption.bold())
                                .foregroundColor(pal.accent)
                        }
                        .buttonStyle(.plain)
                        .listRowBackground(pal.card)

                        Button(role: .destructive) {
                            reminderManager.clearLogs()
                        } label: {
                            Label("Xóa nhật ký thông báo", systemImage: "trash")
                                .font(.caption.bold())
                        }
                        .listRowBackground(pal.card)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(pal.bg.ignoresSafeArea())
            .navigationTitle("Nhật ký thông báo")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Đóng") { dismiss() }
                }
            }
            .onAppear {
                reminderManager.markViewed()
                reminderManager.refreshDiagnostics()
            }
        }
    }

    private func badgeColor(_ kind: String) -> Color {
        switch kind {
        case "Lỗi": return .red
        case "Đã nhận": return .green
        case "Đã gửi thử": return .orange
        case "Đã lên lịch": return .blue
        default: return .gray
        }
    }
}

struct ReleaseNotesSheet: View {
    @EnvironmentObject var store: WordStore
    @Environment(\.dismiss) var dismiss

    var body: some View {
        let pal = store.palette
        NavigationStack {
            List {
                Section("v2.3.1 (Build 42) — Mới nhất") {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("• Thêm đăng nhập tài khoản Email & Đồng bộ Cloud 2 chiều qua Supabase (gộp thông minh tiến độ SRS, từ đã thuộc, chuỗi ngày và lỗi sai giữa iPhone và LexiNote Web).")
                    }
                    .font(.caption)
                    .foregroundColor(pal.ink)
                    .padding(.vertical, 2)
                }
                .listRowBackground(pal.card)

                Section("v2.3.0 (Build 41)") {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("• Nâng cấp hệ thống chấm phát âm 3 lớp: Lớp 1 AVAudioConverter (WAV 16kHz Mono), Lớp 2 Apple Speech đối chiếu & chấm điểm từng từ, Lớp 3 Gemini AI phân tích âm IPA (3 mức: Chuẩn / Hơi mờ / Sai), phát hiện âm sai và hướng dẫn đặt miệng & lưỡi.")
                        Text("• Hỗ trợ thu âm chấm bằng Gemini AI ngay cả khi Apple Dictation tạm thời không khả dụng; hiển thị rõ lỗi 401/429 nếu Key hết lượt.")
                    }
                    .font(.caption)
                    .foregroundColor(pal.ink)
                    .padding(.vertical, 2)
                }
                .listRowBackground(pal.card)

                Section("v2.2.2 (Build 40)") {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("• Mặc định chấm phát âm trên máy bằng Apple Speech (bảo vệ riêng tư); tùy chọn bật Gemini AI nghe audio WAV 16kHz trong Cài đặt.")
                        Text("• Sửa đồng bộ phiên ghi âm (tránh kết quả cũ ghi đè), lọc im lặng trước khi gửi AI và khắc phục lỗi sửa/xóa ghi chú cũ.")
                        Text("• Đồng bộ lịch sử học 7 ngày cho cả từ vựng, siết điều kiện hoàn thành lỗi sai (3 lần đúng) và bỏ chỉ số tin cậy giả.")
                    }
                    .font(.caption)
                    .foregroundColor(pal.ink)
                    .padding(.vertical, 2)
                }
                .listRowBackground(pal.card)

                Section("v2.2.0 (Build 38)") {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("• Chuẩn hóa mã lỗi ngữ pháp (mistake_code) và gộp lỗi lặp theo mã chuẩn, giữ ưu tiên lỗi nặng thay vì cắt bỏ theo thứ tự.")
                        Text("• Gắn đúng ID lỗi cho từng câu bài tập, chấm đúng lỗi đó thay vì đánh dấu nhầm lỗi top.")
                        Text("• Tự đánh giá trình độ kết hợp thêm tín hiệu hội thoại & bài tập, hạ trần B1 nếu chỉ có dữ liệu từ vựng.")
                        Text("• Kế hoạch ngày cá nhân hóa theo lỗi đang gặp; tách riêng Lượt trò chuyện & Lượt nói Micro kèm lịch sử 7 ngày.")
                        Text("• Ghi chú bạn đồng hành hiển thị nguồn, ngày tạo, độ tin cậy & cho phép sửa; vá an toàn Keychain & kiểm tra formatVersion khi nhập sao lưu.")
                    }
                    .font(.caption)
                    .foregroundColor(pal.ink)
                    .padding(.vertical, 2)
                }
                .listRowBackground(pal.card)

                Section("v2.1.9 (Build 37)") {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("• Tích hợp AI nghe trực tiếp file ghi âm (WAV) để chấm phát âm khắt khe: phát hiện chính xác khi bạn nuốt âm cuối như /t/ trong 'night', /d/, /s/, /k/...")
                        Text("• Hiển thị âm thực tế AI nghe được và mẹo đặt lưỡi/hơi để sửa ngay.")
                        Text("• Có thể bật/tắt chế độ 'AI nghe & chấm phát âm khắt khe' trong Cài đặt.")
                    }
                    .font(.caption)
                    .foregroundColor(pal.ink)
                    .padding(.vertical, 2)
                }
                .listRowBackground(pal.card)

                Section("v2.1.8 (Build 36)") {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("• Bắt lỗi âm cuối chặt hơn: từ đơn chỉ đạt Chuẩn xác khi khớp hoàn toàn và đủ độ rõ (confidence), tự phát hiện & tô đỏ âm cuối bị thiếu (-s, -ed, -t, -d, -k, -p...).")
                        Text("• 3 âm thanh + rung phản hồi riêng biệt cho Đọc chuẩn, Thiếu âm cuối/Gần đúng và Đọc sai (tắt/bật được trong Cài đặt).")
                        Text("• Sóng âm trực tiếp (Live Waveform) nhảy theo giọng nói khi đang đọc.")
                        Text("• Nút 'Nghe lại giọng mình' để đối chiếu trực tiếp với giọng mẫu.")
                    }
                    .font(.caption)
                    .foregroundColor(pal.muted)
                    .padding(.vertical, 4)
                    .listRowBackground(pal.card)
                }

                Section("v2.1.7 (Build 35)") {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("• Sửa lỗi lưu từ vào SRS: bấm '+ Lưu vào SRS' từ Gia sư AI nay đưa thẳng từ vào hàng đợi ôn tập SRS (kể cả các từ AI bạn đã lưu trước đó).")
                        Text("• Giọng đọc tiếng Việt mượt & tự nhiên hơn: giữ nguyên cao độ chuẩn (1.0), bỏ ngắt quãng chuyển giọng giữa câu và tự động ưu tiên giọng tiếng Việt Nâng cao (Enhanced) nếu có trên máy.")
                    }
                    .font(.caption)
                    .foregroundColor(pal.muted)
                    .padding(.vertical, 4)
                    .listRowBackground(pal.card)
                }

                Section("v2.1.6 (Build 34)") {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("• Đọc song ngữ EN–VI thông minh: tự tách từ tiếng Anh xen trong câu tiếng Việt để đọc đúng giọng bản xứ nối tiếp liền mạch.")
                        Text("• Thêm nhịp nghỉ tự nhiên giữa các câu và tinh chỉnh nhẹ cao độ giọng đọc cho tự nhiên hơn.")
                        Text("• Nút 'Chậm' (0.32x) ngay trên bong bóng chat AI và chế độ 'Shadowing' (Nghe → tự bật mic nhắc lại) dưới phần Sửa chuẩn.")
                        Text("• Đổi nhanh giọng vùng Mỹ (US) / Anh (UK) / Úc (AU) ngay trong menu Công cụ của Gia sư AI.")
                        Text("• Tùy chọn tự động điều chỉnh tốc độ tiếng Anh theo trình độ (A0 → B2+) trong Cài đặt.")
                    }
                    .font(.caption)
                    .foregroundColor(pal.muted)
                    .padding(.vertical, 4)
                    .listRowBackground(pal.card)
                }

                Section("v2.1.5 (Build 33)") {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("• Thêm mục Cài đặt → Giọng đọc & Tốc độ AI: chọn giọng tiếng Việt / tiếng Anh có sẵn trên iPhone, chỉnh tốc độ riêng cho từng ngôn ngữ và bấm Nghe thử ngay.")
                        Text("• Nâng tốc độ đọc tiếng Việt mặc định lên 0.55x (tự nhiên, đỡ chậm hơn hẳn so với tốc độ học tiếng Anh).")
                    }
                    .font(.caption)
                    .foregroundColor(pal.muted)
                    .padding(.vertical, 4)
                    .listRowBackground(pal.card)
                }

                Section("v2.1.4 (Build 32)") {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("• Gia sư AI hiểu & trả lời tiếng Việt chuẩn: tự nhận biết khi bạn nói hoặc gõ tiếng Việt, trả lời trực tiếp bằng tiếng Việt (cả chữ lẫn giọng đọc) và không báo sai thống kê học tập.")
                        Text("• Thêm nút chuyển nhanh EN / VI ngay cạnh micro để nói tiếng Việt trực tiếp với Gia sư AI.")
                        Text("• Nhật ký thông báo gọn gàng: bỏ phần trạng thái iPhone, thêm bộ lọc Tất cả / Chưa đọc / Đã đọc và nút Đọc hết.")
                        Text("• Bố cục lại phần đầu Gia sư AI gọn 2 tầng: đưa chọn tình huống lên tiêu đề và gom các công cụ phụ vào nút Công cụ.")
                    }
                    .font(.caption)
                    .foregroundColor(pal.muted)
                    .padding(.vertical, 4)
                    .listRowBackground(pal.card)
                }

                Section("v2.1.3 (Build 31)") {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Bộ 5 nâng cấp Gia sư AI Thông minh (100% Free):")
                            .font(.subheadline.bold())
                            .foregroundColor(pal.ink)
                        Text("• Skill Router tự động hiểu ý khi bạn hỏi tiếng Việt, sửa câu, hoặc nhờ viết tin nhắn/email NCC.")
                        Text("• Nút '+ Lưu vào SRS' ngay dưới tin nhắn AI + nút 'Tổng kết' chắt lọc trí nhớ buổi học.")
                        Text("• Nút 'Tại sao sai?' giải thích ngắn gọn lý do sai theo tư duy người Việt.")
                        Text("• Skill mới 'Viết Email NCC': tạo 2 bản Chat nhanh (WeChat/Zalo) & Email chuẩn kèm nút Chép.")
                        Text("• Chế độ 'Rảnh tay': AI nói xong tự bật micro nghe bạn đáp liên tục 2 chiều.")
                        Text("• Nhật ký thông báo (Chuông góc trên): xem lịch hẹn iOS, lịch sử thông báo đã đẩy, phát hiện & chép log lỗi.")
                        Text("• Reset từ đã học (Cài đặt → Reset từ đã học): xóa sạch tiến độ test để bắt đầu học chính thức từ Bài 1.")
                    }
                    .font(.caption)
                    .foregroundColor(pal.muted)
                    .padding(.vertical, 4)
                    .listRowBackground(pal.card)
                }

                Section("v2.0.4 – v2.0.5 (Build 26–27)") {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("• Thêm 3 skills: Dịch & Nói chuẩn, Luyện phát âm yếu (offline), Thử thách 60s.")
                        Text("• Thêm Chủ đề mới (16+ tình huống Thu mua, Công sở, Đời sống, Xã giao & tự nhập chủ đề).")
                    }
                    .font(.caption)
                    .foregroundColor(pal.muted)
                    .listRowBackground(pal.card)
                }

                Section("v2.0.0 – v2.0.3 (Build 22–25)") {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("• Trí nhớ Bạn đồng hành (Lexi), cấp độ A0–B2+, Luyện lỗi sai, Báo cáo ngày.")
                        Text("• Khóa đúng vai AI = Nhà cung cấp, bạn = Người mua trong đàm phán NCC.")
                    }
                    .font(.caption)
                    .foregroundColor(pal.muted)
                    .listRowBackground(pal.card)
                }
            }
            .scrollContentBackground(.hidden)
            .background(pal.bg.ignoresSafeArea())
            .navigationTitle("Ghi chú phiên bản")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Đóng") { dismiss() }
                }
            }
        }
    }
}

struct CoachTopicItem: Identifiable {
    let id = UUID()
    let category: String
    let title: String
    let subtitleVi: String
    let openingEn: String
    let openingVi: String
    let hintEn: String
    let rolePrompt: String
}

struct CoachTopicPickerSheet: View {
    @EnvironmentObject var store: WordStore
    @Environment(\.dismiss) var dismiss
    let onSelect: (CoachTopicItem) -> Void
    @State private var customTopic: String = ""
    @FocusState private var isCustomFocused: Bool

    private let curatedTopics: [CoachTopicItem] = [
        // 1. Thu mua & Nhà cung cấp (AI = Supplier, User = Buyer)
        CoachTopicItem(
            category: "Thu mua & Nhà cung cấp",
            title: "Đàm phán giá & chiết khấu",
            subtitleVi: "Bạn là Người mua, AI đóng vai Nhà cung cấp",
            openingEn: "Hello! What target price do you need for 1,000 units?",
            openingVi: "Xin chào! Bạn cần mức giá mục tiêu bao nhiêu cho 1.000 cái?",
            hintEn: "Can you offer $2.80 if we order 1,000 units?",
            rolePrompt: "roleplay as the Supplier/Partner (Nhà cung cấp) and keep the learner as the Buyer (Người mua hàng)"
        ),
        CoachTopicItem(
            category: "Thu mua & Nhà cung cấp",
            title: "Hỏi mẫu & MOQ phụ kiện",
            subtitleVi: "Xin mẫu ốp lưng/cáp sạc & hỏi số lượng tối thiểu",
            openingEn: "Hi! Which phone accessory sample would you like to test?",
            openingVi: "Chào bạn! Bạn muốn kiểm tra mẫu phụ kiện điện thoại nào?",
            hintEn: "We want two Type-C cable samples. What is your MOQ?",
            rolePrompt: "roleplay as the Supplier/Partner (Nhà cung cấp) and keep the learner as the Buyer (Người mua hàng)"
        ),
        CoachTopicItem(
            category: "Thu mua & Nhà cung cấp",
            title: "Hỏi tiến độ & giao hàng trễ",
            subtitleVi: "Giục lịch giao hàng khi NCC bị chậm tiến độ",
            openingEn: "Hi! Our factory needs two more days to finish your order.",
            openingVi: "Chào bạn! Xưởng bên mình cần thêm 2 ngày nữa để hoàn thành đơn của bạn.",
            hintEn: "We need the goods on Friday. Can you ship faster?",
            rolePrompt: "roleplay as the Supplier/Partner (Nhà cung cấp) explaining production status, while the learner is the Buyer (Người mua hàng)"
        ),
        CoachTopicItem(
            category: "Thu mua & Nhà cung cấp",
            title: "Khiếu nại hàng lỗi / thiếu",
            subtitleVi: "Báo lỗi sản phẩm và yêu cầu đổi hoặc bù hàng",
            openingEn: "Hello! I heard there was an issue with your last shipment?",
            openingVi: "Xin chào! Mình nghe nói lô hàng vừa rồi có vấn đề phải không?",
            hintEn: "Yes, 20 cases are scratched. Can you replace them?",
            rolePrompt: "roleplay as the Supplier/Partner (Nhà cung cấp) handling a quality issue politely, while the learner is the Buyer (Người mua hàng)"
        ),
        // 2. Công sở & Đồng nghiệp
        CoachTopicItem(
            category: "Công sở & Đồng nghiệp",
            title: "Họp nhanh buổi sáng",
            subtitleVi: "Cập nhật ngắn gọn việc hôm nay với sếp/team",
            openingEn: "Good morning! What is your main task today?",
            openingVi: "Chào buổi sáng! Việc chính hôm nay của bạn là gì?",
            hintEn: "Today I will check supplier quotes and update the sheet.",
            rolePrompt: "roleplay as a friendly team lead having a quick morning standup"
        ),
        CoachTopicItem(
            category: "Công sở & Đồng nghiệp",
            title: "Nhờ đồng nghiệp hỗ trợ",
            subtitleVi: "Nhờ gửi file, kiểm tra giá hoặc xác nhận thông tin",
            openingEn: "Hey! Do you need any help with the price list?",
            openingVi: "Này bạn! Bạn có cần giúp gì với bảng giá không?",
            hintEn: "Could you send me the latest price file?",
            rolePrompt: "roleplay as a helpful coworker at the office"
        ),
        CoachTopicItem(
            category: "Công sở & Đồng nghiệp",
            title: "Phỏng vấn Thu mua",
            subtitleVi: "Trả lời câu hỏi kinh nghiệm chọn NCC & đàm phán",
            openingEn: "Welcome! How do you choose a reliable supplier?",
            openingVi: "Chào mừng bạn! Bạn chọn nhà cung cấp uy tín bằng cách nào?",
            hintEn: "We check product samples, price, and delivery time.",
            rolePrompt: "roleplay as a friendly hiring manager interviewing a Purchasing candidate"
        ),
        CoachTopicItem(
            category: "Công sở & Đồng nghiệp",
            title: "Báo cáo tiến độ cho sếp",
            subtitleVi: "Báo cáo ngắn gọn kết quả làm việc trong tuần",
            openingEn: "Hi! How is the new accessory order going this week?",
            openingVi: "Chào bạn! Đơn phụ kiện mới tuần này tiến triển thế nào rồi?",
            hintEn: "We confirmed the price and the samples are on the way.",
            rolePrompt: "roleplay as a supportive manager checking weekly progress"
        ),
        // 3. Đời sống & Du lịch
        CoachTopicItem(
            category: "Đời sống & Du lịch",
            title: "Gọi cà phê & đặt món",
            subtitleVi: "Gọi đồ uống, chọn ít đường/đá, thanh toán",
            openingEn: "Hello! What would you like to drink today?",
            openingVi: "Xin chào! Hôm nay bạn muốn uống gì?",
            hintEn: "One iced latte with less sugar, please.",
            rolePrompt: "roleplay as a friendly cafe barista"
        ),
        CoachTopicItem(
            category: "Đời sống & Du lịch",
            title: "Check-in khách sạn",
            subtitleVi: "Nhận phòng, hỏi wifi và giờ ăn sáng",
            openingEn: "Welcome to our hotel! Do you have a reservation?",
            openingVi: "Chào mừng đến khách sạn! Bạn đã đặt phòng trước chưa?",
            hintEn: "Yes, I booked a room under Minh The.",
            rolePrompt: "roleplay as a polite hotel receptionist"
        ),
        CoachTopicItem(
            category: "Đời sống & Du lịch",
            title: "Mua sắm & hỏi giá",
            subtitleVi: "Hỏi size, màu sắc, thử đồ và giảm giá",
            openingEn: "Hi there! Are you looking for anything special today?",
            openingVi: "Chào bạn! Hôm nay bạn đang tìm món gì đặc biệt không?",
            hintEn: "Do you have this shirt in medium size?",
            rolePrompt: "roleplay as a helpful shop assistant"
        ),
        CoachTopicItem(
            category: "Đời sống & Du lịch",
            title: "Sân bay & Hỏi đường",
            subtitleVi: "Hỏi cửa ra máy bay, lấy hành lý, gọi xe",
            openingEn: "Excuse me, do you need help finding your gate?",
            openingVi: "Xin lỗi, bạn có cần giúp tìm cổng lên máy bay không?",
            hintEn: "Yes, where is Gate 12, please?",
            rolePrompt: "roleplay as a helpful airport staff member"
        ),
        // 4. Xã giao & Thói quen
        CoachTopicItem(
            category: "Xã giao & Thói quen",
            title: "Kể về cuối tuần",
            subtitleVi: "Luyện thì quá khứ đơn kể chuyện đi chơi, nghỉ ngơi",
            openingEn: "Hey! How was your weekend? What did you do?",
            openingVi: "Này bạn! Cuối tuần của bạn thế nào? Bạn đã làm gì?",
            hintEn: "It was great! I stayed home and drank coffee.",
            rolePrompt: "roleplay as a close friend chatting casually about the weekend"
        ),
        CoachTopicItem(
            category: "Xã giao & Thói quen",
            title: "Thói quen buổi sáng",
            subtitleVi: "Nói về ăn sáng, tập thể dục, đi làm",
            openingEn: "Good morning! What time do you usually wake up?",
            openingVi: "Chào buổi sáng! Bạn thường thức dậy lúc mấy giờ?",
            hintEn: "I usually wake up at 6:30 and have breakfast.",
            rolePrompt: "roleplay as a friendly buddy chatting about daily routines"
        ),
        CoachTopicItem(
            category: "Xã giao & Thói quen",
            title: "Giới thiệu bản thân",
            subtitleVi: "Nói tên, quê quán, công việc và sở thích",
            openingEn: "Nice to meet you! Could you tell me a little about yourself?",
            openingVi: "Rất vui được gặp bạn! Bạn giới thiệu một chút về bản thân nhé?",
            hintEn: "I am The, and I work in purchasing in Ho Chi Minh City.",
            rolePrompt: "roleplay as a friendly new international colleague meeting for the first time"
        ),
        CoachTopicItem(
            category: "Xã giao & Thói quen",
            title: "Rủ bạn đi ăn tối",
            subtitleVi: "Hẹn giờ, chọn quán ăn, hỏi sở thích món",
            openingEn: "Are you free this Friday evening? Let's grab dinner!",
            openingVi: "Tối thứ Sáu này bạn rảnh không? Đi ăn tối nhé!",
            hintEn: "Yes, I am free! What food do you like?",
            rolePrompt: "roleplay as a warm friend making dinner plans"
        )
    ]

    private var categories: [String] {
        var seen = Set<String>()
        var result: [String] = []
        for t in curatedTopics where !seen.contains(t.category) {
            seen.insert(t.category)
            result.append(t.category)
        }
        return result
    }

    var body: some View {
        let pal = store.palette
        NavigationStack {
            List {
                Section("Tự tạo chủ đề riêng của bạn") {
                    HStack(spacing: 8) {
                        TextField("VD: Hỏi thông số cáp sạc, Đặt lịch khám...", text: $customTopic)
                            .focused($isCustomFocused)
                            .submitLabel(.go)
                            .onSubmit { startCustomTopic() }
                        Button {
                            startCustomTopic()
                        } label: {
                            Text("Bắt đầu")
                                .font(.caption.bold())
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(customTopic.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? Color.gray : pal.accent)
                                .foregroundColor(.white)
                                .cornerRadius(8)
                        }
                        .buttonStyle(.plain)
                        .disabled(customTopic.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                    .listRowBackground(pal.card)
                }

                ForEach(categories, id: \.self) { cat in
                    Section(cat) {
                        ForEach(curatedTopics.filter { $0.category == cat }) { item in
                            Button {
                                onSelect(item)
                                dismiss()
                            } label: {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(item.title)
                                        .font(.subheadline.bold())
                                        .foregroundColor(pal.ink)
                                    Text(item.subtitleVi)
                                        .font(.caption)
                                        .foregroundColor(pal.muted)
                                }
                                .padding(.vertical, 3)
                            }
                            .buttonStyle(.plain)
                            .listRowBackground(pal.card)
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(pal.bg.ignoresSafeArea())
            .navigationTitle("Chọn chủ đề giao tiếp (16+)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Đóng") { dismiss() }
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Ẩn bàn phím") { isCustomFocused = false }
                }
            }
        }
    }

    private func startCustomTopic() {
        let trimmed = customTopic.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        isCustomFocused = false
        let item = CoachTopicItem(
            category: "Chủ đề riêng",
            title: trimmed,
            subtitleVi: "Chủ đề tùy chỉnh của bạn",
            openingEn: "Let's practice '\(trimmed)'! How would you like to start?",
            openingVi: "Cùng luyện chủ đề '\(trimmed)' nhé! Bạn muốn mở đầu bằng câu tiếng Anh nào (hoặc gõ tiếng Việt để mình gợi ý)?",
            hintEn: "Hello, I would like to ask about this.",
            rolePrompt: "roleplay naturally as the conversation partner for the topic: \(trimmed)"
        )
        onSelect(item)
        dismiss()
    }
}

struct CoachTranslateResult: Decodable {
    let simple_en: String
    let pro_en: String
    let phonetic_vi: String
    let tip_vi: String
}

struct CoachTranslateSheet: View {
    @EnvironmentObject var store: WordStore
    @Environment(\.dismiss) var dismiss
    @StateObject private var speaker = SpeechSpeaker.shared
    @StateObject private var checker = PronunciationChecker()
    @State private var viInput: String = ""
    @State private var result: CoachTranslateResult? = nil
    @State private var isLoading: Bool = false
    @State private var errText: String? = nil
    @FocusState private var isFocused: Bool

    private let quickSamples = [
        "Bạn có thể gửi báo giá tốt hơn cho 1.000 cái không?",
        "Cho mình xin 2 mẫu thử để kiểm tra chất lượng nhé.",
        "Thời gian giao hàng mất bao lâu vậy?",
        "Mình đã nhận được hàng, cảm ơn bạn nhiều."
    ]

    var body: some View {
        let pal = store.palette
        NavigationStack {
            List {
                Section("Nhập câu tiếng Việt bạn muốn nói") {
                    TextField("VD: Cho mình xin báo giá mới nhất...", text: $viInput, axis: .vertical)
                        .lineLimit(2...4)
                        .focused($isFocused)
                        .listRowBackground(pal.card)

                    Button {
                        translateNow()
                    } label: {
                        HStack {
                            Spacer()
                            if isLoading {
                                ProgressView().padding(.trailing, 6)
                            }
                            Text(isLoading ? "Đang chuyển sang tiếng Anh..." : "Chuyển thành câu tiếng Anh chuẩn")
                                .font(.subheadline.bold())
                            Spacer()
                        }
                        .padding(.vertical, 6)
                        .foregroundColor(.white)
                        .background(viInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? Color.gray : pal.accent)
                        .cornerRadius(10)
                    }
                    .buttonStyle(.plain)
                    .disabled(isLoading || viInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .listRowBackground(pal.card)
                }

                Section("Mẫu nhanh hay dùng") {
                    ForEach(quickSamples, id: \.self) { sample in
                        Button {
                            viInput = sample
                            translateNow()
                        } label: {
                            HStack {
                                Text(sample)
                                    .font(.caption)
                                    .foregroundColor(pal.ink)
                                Spacer()
                                Image(systemName: "arrow.up.left.circle.fill")
                                    .foregroundColor(pal.accent)
                            }
                        }
                        .buttonStyle(.plain)
                        .listRowBackground(pal.card)
                    }
                }

                if let errText {
                    Section {
                        Text(errText)
                            .font(.caption)
                            .foregroundColor(.red)
                            .listRowBackground(pal.card)
                    }
                }

                if let res = result {
                    Section("1. Câu đơn giản (Dễ nói, dễ nhớ)") {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(res.simple_en)
                                .font(.headline)
                                .foregroundColor(pal.ink)
                            if !res.phonetic_vi.isEmpty {
                                Text("Đọc theo kiểu Việt: \(res.phonetic_vi)")
                                    .font(.caption)
                                    .foregroundColor(pal.accent)
                            }
                            HStack(spacing: 12) {
                                Button {
                                    speaker.speak(res.simple_en, rate: SpeechSpeaker.slowRate)
                                } label: {
                                    Label("Nghe chậm", systemImage: "tortoise.fill")
                                        .font(.caption.bold())
                                        .foregroundColor(.orange)
                                }
                                .buttonStyle(.plain)

                                Button {
                                    speaker.speak(res.simple_en, rate: SpeechSpeaker.normalRate)
                                } label: {
                                    Label("Nghe thường", systemImage: "speaker.wave.2.fill")
                                        .font(.caption.bold())
                                        .foregroundColor(pal.accent)
                                }
                                .buttonStyle(.plain)

                                Button {
                                    if checker.isRecording {
                                        checker.stopAndEvaluate()
                                    } else {
                                        speaker.stop()
                                        checker.startRecording(targetWord: res.simple_en)
                                    }
                                } label: {
                                    Label(checker.isRecording ? "Dừng" : "Nói thử", systemImage: checker.isRecording ? "stop.circle.fill" : "mic.fill")
                                        .font(.caption.bold())
                                        .foregroundColor(checker.isRecording ? .red : pal.green)
                                }
                                .buttonStyle(.plain)
                            }
                            if !checker.feedbackMessage.isEmpty {
                                Text(checker.feedbackMessage)
                                    .font(.caption2.bold())
                                    .foregroundColor((checker.matchScore ?? 0) >= 0.7 ? pal.green : .orange)
                            }
                        }
                        .padding(.vertical, 4)
                        .listRowBackground(pal.card)
                    }

                    Section("2. Câu lịch sự chuyên nghiệp") {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(res.pro_en)
                                .font(.subheadline.bold())
                                .foregroundColor(pal.ink)
                            HStack(spacing: 12) {
                                Button {
                                    speaker.speak(res.pro_en, rate: SpeechSpeaker.normalRate)
                                } label: {
                                    Label("Nghe mẫu", systemImage: "speaker.wave.2.fill")
                                        .font(.caption.bold())
                                        .foregroundColor(pal.accent)
                                }
                                .buttonStyle(.plain)
                            }
                            if !res.tip_vi.isEmpty {
                                Text("Mẹo: \(res.tip_vi)")
                                    .font(.caption2)
                                    .foregroundColor(pal.muted)
                            }
                        }
                        .padding(.vertical, 4)
                        .listRowBackground(pal.card)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(pal.bg.ignoresSafeArea())
            .navigationTitle("Dịch & Nói chuẩn")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Đóng") { dismiss() }
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Ẩn bàn phím") { isFocused = false }
                }
            }
            .onDisappear {
                speaker.stop()
                if checker.isRecording {
                    checker.stopAndEvaluate()
                }
            }
        }
    }

    private func translateNow() {
        let trimmed = viInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        isFocused = false
        errText = nil
        let apiKey = store.geminiAPIKey
        guard !apiKey.isEmpty else {
            result = offlineFallback(for: trimmed)
            return
        }
        isLoading = true
        let lvl = store.effectiveLearnerLevel().level.shortLabel
        let prompt = """
        Convert this Vietnamese sentence into practical English for a Vietnamese learner (level: \(lvl), working in purchasing/daily communication):
        "\(trimmed)"
        Return JSON:
        - simple_en: short, easy-to-speak English sentence (5-10 words).
        - pro_en: polite, natural business/purchasing English sentence.
        - phonetic_vi: approximate Vietnamese reading guide for simple_en (e.g., "Can you send me -> Ken iu xen mi").
        - tip_vi: 1 short Vietnamese pronunciation or usage tip (under 15 words).
        """
        guard let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/gemini-3.5-flash-lite:generateContent") else {
            isLoading = false
            return
        }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 18
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(apiKey, forHTTPHeaderField: "x-goog-api-key")
        let body: [String: Any] = [
            "contents": [["parts": [["text": prompt]]]],
            "generationConfig": [
                "maxOutputTokens": 300,
                "responseMimeType": "application/json",
                "responseSchema": [
                    "type": "OBJECT",
                    "properties": [
                        "simple_en": ["type": "STRING"],
                        "pro_en": ["type": "STRING"],
                        "phonetic_vi": ["type": "STRING"],
                        "tip_vi": ["type": "STRING"]
                    ],
                    "required": ["simple_en", "pro_en", "phonetic_vi", "tip_vi"]
                ]
            ]
        ]
        req.httpBody = try? JSONSerialization.data(withJSONObject: body)
        URLSession.shared.dataTask(with: req) { data, _, _ in
            DispatchQueue.main.async {
                self.isLoading = false
                guard let data = data,
                      let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let candidates = root["candidates"] as? [[String: Any]],
                      let content = candidates.first?["content"] as? [String: Any],
                      let parts = content["parts"] as? [[String: Any]],
                      let text = parts.first?["text"] as? String,
                      let jsonData = text.data(using: .utf8),
                      let decoded = try? JSONDecoder().decode(CoachTranslateResult.self, from: jsonData) else {
                    self.result = self.offlineFallback(for: trimmed)
                    return
                }
                self.result = decoded
            }
        }.resume()
    }

    private func offlineFallback(for text: String) -> CoachTranslateResult {
        let low = text.lowercased()
        if low.contains("giá") || low.contains("báo giá") {
            return CoachTranslateResult(
                simple_en: "Can you give me a better price?",
                pro_en: "Could you offer a better quotation for this order?",
                phonetic_vi: "Ken iu ghi-v mi ơ bét-tơ prai-x?",
                tip_vi: "Chữ price nhớ bật nhẹ âm cuối /s/ (prai-x)."
            )
        } else if low.contains("mẫu") {
            return CoachTranslateResult(
                simple_en: "Can you send us two samples?",
                pro_en: "Could you arrange two samples for quality inspection?",
                phonetic_vi: "Ken iu xen ớt tu xam-pồ-z?",
                tip_vi: "Samples số nhiều có âm /z/ nhẹ ở cuối."
            )
        } else if low.contains("giao") || low.contains("bao lâu") {
            return CoachTranslateResult(
                simple_en: "How long is the delivery time?",
                pro_en: "Could you confirm the production and delivery lead time?",
                phonetic_vi: "Hao long i-z đơ đi-li-vơ-ri tham?",
                tip_vi: "Nhấn vào từ long và li trong delivery."
            )
        }
        return CoachTranslateResult(
            simple_en: "Thank you, I received the goods.",
            pro_en: "Thank you very much. We have received the shipment.",
            phonetic_vi: "Thăng-kiu, ai ri-xi-vd đơ gút-z.",
            tip_vi: "Thêm Gemini API Key trong Cài đặt để dịch mọi câu bất kỳ."
        )
    }
}

struct PronouncePracticeItem: Identifiable {
    let id = UUID()
    let word: String
    let ipa: String
    let phoneticVi: String
    let vi: String
    let tip: String
}

struct CoachPronunciationSheet: View {
    @EnvironmentObject var store: WordStore
    @Environment(\.dismiss) var dismiss
    @StateObject private var speaker = SpeechSpeaker.shared
    @StateObject private var checker = PronunciationChecker()
    @State private var index: Int = 0
    @State private var items: [PronouncePracticeItem] = []

    var body: some View {
        let pal = store.palette
        NavigationStack {
            VStack(spacing: 16) {
                if items.isEmpty {
                    ProgressView("Đang chuẩn bị bài luyện âm...")
                } else {
                    let current = items[min(index, items.count - 1)]
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("Từ \(index + 1)/\(items.count)")
                                .font(.caption.bold())
                                .foregroundColor(pal.muted)
                            Spacer()
                            Text("100% Offline • Miễn phí")
                                .font(.caption2.bold())
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(pal.green.opacity(0.14))
                                .foregroundColor(pal.green)
                                .cornerRadius(6)
                        }

                        Text(current.word)
                            .font(.largeTitle.bold())
                            .foregroundColor(pal.ink)

                        HStack(spacing: 10) {
                            Text(current.ipa)
                                .font(.subheadline)
                                .foregroundColor(pal.muted)
                            if !current.phoneticVi.isEmpty {
                                Text("• \(current.phoneticVi)")
                                    .font(.subheadline.bold())
                                    .foregroundColor(pal.accent)
                            }
                        }

                        Text(current.vi)
                            .font(.headline)
                            .foregroundColor(pal.green)

                        Text("Mẹo phát âm: \(current.tip)")
                            .font(.caption)
                            .foregroundColor(pal.muted)

                        HStack(spacing: 12) {
                            Button {
                                speaker.speak(current.word, rate: SpeechSpeaker.slowRate)
                            } label: {
                                Label("Nghe chậm", systemImage: "tortoise.fill")
                                    .font(.caption.bold())
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 10)
                                    .background(Color.orange.opacity(0.14))
                                    .foregroundColor(.orange)
                                    .cornerRadius(10)
                            }
                            .buttonStyle(.plain)

                            Button {
                                speaker.speak(current.word, rate: SpeechSpeaker.normalRate)
                            } label: {
                                Label("Nghe chuẩn", systemImage: "speaker.wave.2.fill")
                                    .font(.caption.bold())
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 10)
                                    .background(pal.accent.opacity(0.14))
                                    .foregroundColor(pal.accent)
                                    .cornerRadius(10)
                            }
                            .buttonStyle(.plain)
                        }

                        Button {
                            if checker.isRecording {
                                checker.stopAndEvaluate()
                            } else {
                                speaker.stop()
                                checker.startRecording(targetWord: current.word)
                            }
                        } label: {
                            HStack {
                                Image(systemName: checker.isRecording ? "stop.circle.fill" : "mic.fill")
                                Text(checker.isRecording ? "Đang nghe... Bấm để chấm điểm" : "Bấm nói thử từ này")
                                    .fontWeight(.bold)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(checker.isRecording ? Color.red : pal.green)
                            .foregroundColor(.white)
                            .cornerRadius(12)
                        }
                        .buttonStyle(.plain)

                        if checker.isRecording {
                            LiveWaveformView(levels: checker.audioLevels, color: .red)
                        }
                        if !checker.recognizedText.isEmpty {
                            Text("Máy nghe được: \"\(checker.recognizedText)\"")
                                .font(.caption)
                                .foregroundColor(pal.muted)
                        }
                        if !checker.feedbackMessage.isEmpty {
                            Text(checker.feedbackMessage)
                                .font(.subheadline.bold())
                                .foregroundColor((checker.matchScore ?? 0) >= 0.85 ? pal.green : ((checker.matchScore ?? 0) >= 0.55 ? .orange : .red))
                            PronunciationResultDetailsView(checker: checker, target: current.word, pal: pal)
                        }
                    }
                    .padding(18)
                    .background(pal.card)
                    .cornerRadius(16)
                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(pal.border, lineWidth: 1))

                    HStack(spacing: 12) {
                        Button {
                            if index > 0 {
                                index -= 1
                                checker.feedbackMessage = ""
                                checker.recognizedText = ""
                            }
                        } label: {
                            Text("← Trước")
                                .font(.subheadline.bold())
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(pal.cardSub)
                                .foregroundColor(index > 0 ? pal.ink : pal.muted)
                                .cornerRadius(12)
                        }
                        .buttonStyle(.plain)
                        .disabled(index == 0)

                        Button {
                            if index + 1 < items.count {
                                index += 1
                            } else {
                                index = 0
                            }
                            checker.feedbackMessage = ""
                            checker.recognizedText = ""
                        } label: {
                            Text(index + 1 < items.count ? "Từ tiếp theo →" : "Luyện lại từ đầu")
                                .font(.subheadline.bold())
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(pal.accent)
                                .foregroundColor(.white)
                                .cornerRadius(12)
                        }
                        .buttonStyle(.plain)
                    }
                }
                Spacer()
            }
            .padding()
            .background(pal.bg.ignoresSafeArea())
            .navigationTitle("Luyện phát âm yếu")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Đóng") { dismiss() }
                }
            }
            .onAppear { loadItems() }
            .onDisappear {
                speaker.stop()
                if checker.isRecording {
                    checker.stopAndEvaluate()
                }
            }
        }
    }

    private func loadItems() {
        var list: [PronouncePracticeItem] = store.weakWords(limit: 4).map { w in
            PronouncePracticeItem(
                word: w.word,
                ipa: w.ipa,
                phoneticVi: w.vietnamesePhonetic ?? "",
                vi: w.vi,
                tip: "Đọc chậm rõ âm cuối, không nuốt đuôi từ."
            )
        }
        let defaults: [PronouncePracticeItem] = [
            PronouncePracticeItem(word: "ordered", ipa: "/ˈɔːrdərd/", phoneticVi: "ó-đờ-đ", vi: "đã đặt hàng", tip: "Đuôi -ed sau âm /r/ đọc nhẹ là /d/, không đọc 'ớt'."),
            PronouncePracticeItem(word: "checked", ipa: "/tʃekt/", phoneticVi: "chéc-t", vi: "đã kiểm tra", tip: "Đuôi -ed sau /k/ bật nhẹ âm gió /t/."),
            PronouncePracticeItem(word: "price", ipa: "/praɪs/", phoneticVi: "prai-x", vi: "giá cả", tip: "Nhớ âm /s/ nhẹ ở cuối, tránh đọc thành 'prai'."),
            PronouncePracticeItem(word: "sample", ipa: "/ˈsæmpəl/", phoneticVi: "xam-pồ", vi: "mẫu thử", tip: "Nhấn mạnh âm đầu 'xam', hạ giọng âm 'pồ'."),
            PronouncePracticeItem(word: "lead time", ipa: "/ˈliːd taɪm/", phoneticVi: "lít-đ tham", vi: "thời gian giao hàng", tip: "Tách rõ 2 từ, giữ âm /d/ cuối từ lead.")
        ]
        for d in defaults where list.count < 5 {
            if !list.contains(where: { $0.word.lowercased() == d.word.lowercased() }) {
                list.append(d)
            }
        }
        items = list
    }
}

struct LearnerProfileSheet: View {
    @EnvironmentObject var store: WordStore
    @Environment(\.dismiss) var dismiss
    @State private var editingNoteID: UUID? = nil
    @State private var editingNoteText: String = ""

    var body: some View {
        let pal = store.palette
        let lvlInfo = store.effectiveLearnerLevel()
        NavigationStack {
            List {
                Section(
                    header: Text("Trình độ AI đang áp dụng"),
                    footer: Text("Mặc định AI tự nâng cấp độ khi bạn thuộc nhiều từ và làm đúng cao. Bạn có thể tự chọn cấp độ phù hợp bất kỳ lúc nào.")
                ) {
                    Picker("Chế độ cấp độ", selection: Binding(
                        get: { store.learnerProfile.manualLevel },
                        set: { store.setManualLevel($0) }
                    )) {
                        Text("Tự động (\(lvlInfo.level.shortLabel))").tag(Optional<LearnerLevel>.none)
                        ForEach(LearnerLevel.allCases, id: \.self) { lvl in
                            Text(lvl.title).tag(Optional(lvl))
                        }
                    }
                    .listRowBackground(pal.card)
                }

                Section("Từ hay quên cần ưu tiên (\(store.weakWords(limit: 8).count))") {
                    let weak = store.weakWords(limit: 8)
                    if weak.isEmpty {
                        Text("Chưa có từ nào bị lặp quên nhiều lần.")
                            .font(.caption)
                            .foregroundColor(pal.muted)
                            .listRowBackground(pal.card)
                    } else {
                        ForEach(weak) { w in
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(w.word).font(.subheadline.bold()).foregroundColor(pal.ink)
                                    Text(w.vi).font(.caption).foregroundColor(pal.green)
                                }
                                Spacer()
                                let lapses = store.reviewState(for: w.id)?.lapses ?? 0
                                Text("Quên \(lapses) lần")
                                    .font(.caption2.bold())
                                    .foregroundColor(.orange)
                            }
                            .listRowBackground(pal.card)
                        }
                    }
                }

                Section("Ghi chú bạn đồng hành đang nhớ (\(store.allCompanionNoteItems().count))") {
                    let noteItems = store.allCompanionNoteItems()
                    if noteItems.isEmpty {
                        Text("Khi bạn chia sẻ mục tiêu, công việc hoặc thói quen học, bạn đồng hành sẽ tự động ghi nhớ tại đây.")
                            .font(.caption)
                            .foregroundColor(pal.muted)
                            .listRowBackground(pal.card)
                    } else {
                        ForEach(noteItems) { item in
                            HStack(alignment: .top, spacing: 8) {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(item.text)
                                        .font(.caption.bold())
                                        .foregroundColor(pal.ink)
                                    Text("\(item.source) • \(item.createdAt.formatted(date: .abbreviated, time: .omitted))")
                                        .font(.caption2)
                                        .foregroundColor(pal.muted)
                                }
                                Spacer()
                                Button {
                                    editingNoteID = item.id
                                    editingNoteText = item.text
                                } label: {
                                    Image(systemName: "pencil")
                                        .font(.caption)
                                        .foregroundColor(pal.accent)
                                }
                                .buttonStyle(.plain)
                                Button {
                                    store.deleteCompanionNote(id: item.id)
                                } label: {
                                    Image(systemName: "trash")
                                        .font(.caption)
                                        .foregroundColor(.red)
                                }
                                .buttonStyle(.plain)
                            }
                            .listRowBackground(pal.card)
                        }
                    }
                }

                Section("Lỗi cá nhân AI đang ghi nhớ (\(store.learnerProfile.mistakes.count))") {
                    if store.learnerProfile.mistakes.isEmpty {
                        Text("Chưa ghi nhận lỗi lặp lại nào.")
                            .font(.caption)
                            .foregroundColor(pal.muted)
                            .listRowBackground(pal.card)
                    } else {
                        ForEach(store.learnerProfile.mistakes) { m in
                            HStack {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(m.pattern)
                                        .font(.caption.bold())
                                        .foregroundColor(pal.ink)
                                    Text("\(m.category) • Lặp \(m.count) lần • \(m.isResolved ? "Đã khắc phục" : "Đang ưu tiên ôn")")
                                        .font(.caption2)
                                        .foregroundColor(m.isResolved ? pal.green : pal.accent)
                                }
                                Spacer()
                                Button {
                                    store.deleteMistake(id: m.id)
                                } label: {
                                    Image(systemName: "trash")
                                        .font(.caption)
                                        .foregroundColor(.red)
                                }
                                .buttonStyle(.plain)
                            }
                            .listRowBackground(pal.card)
                        }
                    }
                }

                if !store.learnerProfile.mistakes.isEmpty || store.learnerProfile.manualLevel != nil {
                    Section {
                        Button("Xóa toàn bộ trí nhớ cá nhân AI", role: .destructive) {
                            store.clearLearnerProfile()
                        }
                        .listRowBackground(pal.card)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(pal.bg)
            .navigationTitle("Hồ sơ Trí nhớ AI")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Đóng") { dismiss() }
                }
            }
            .alert("Sửa ghi chú bạn đồng hành", isPresented: Binding(
                get: { editingNoteID != nil },
                set: { if !$0 { editingNoteID = nil } }
            )) {
                TextField("Nội dung ghi chú...", text: $editingNoteText)
                Button("Hủy", role: .cancel) { editingNoteID = nil }
                Button("Lưu") {
                    if let id = editingNoteID {
                        store.updateCompanionNote(id: id, newText: editingNoteText)
                    }
                    editingNoteID = nil
                }
            }
        }
    }
}

struct MistakeDrillQuestion: Identifiable, Decodable {
    var id = UUID()
    let prompt: String
    let options: [String]
    let answer: String
    let explanation_vi: String
    let example_en: String
    let mistake_code: String?
    var targetMistakeID: UUID? = nil

    enum CodingKeys: String, CodingKey {
        case prompt, options, answer, explanation_vi, example_en, mistake_code
    }
}

struct MistakeDrillPayload: Decodable {
    let questions: [MistakeDrillQuestion]
}

struct ErrorDrillSheet: View {
    @EnvironmentObject var store: WordStore
    @Environment(\.dismiss) var dismiss
    @StateObject private var speaker = SpeechSpeaker.shared

    @State private var questions: [MistakeDrillQuestion] = []
    @State private var currentIndex: Int = 0
    @State private var selectedOption: String? = nil
    @State private var score: Int = 0
    @State private var isLoading: Bool = false
    @State private var statusText: String = ""

    var body: some View {
        let pal = store.palette
        NavigationStack {
            VStack(spacing: 14) {
                if isLoading {
                    Spacer()
                    ProgressView("AI đang tạo bài tập từ lỗi sai của bạn...")
                        .foregroundColor(pal.ink)
                    Spacer()
                } else if questions.isEmpty {
                    Spacer()
                    Text("Chưa tạo được bài tập.")
                        .foregroundColor(pal.muted)
                    Spacer()
                } else {
                    let q = questions[min(currentIndex, questions.count - 1)]
                    ScrollView {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Text("Câu \(currentIndex + 1)/\(questions.count)")
                                    .font(.caption.bold())
                                    .foregroundColor(pal.muted)
                                Spacer()
                                Text("Đúng: \(score)/\(questions.count)")
                                    .font(.caption.bold())
                                    .foregroundColor(pal.green)
                            }

                            if !statusText.isEmpty {
                                Text(statusText)
                                    .font(.caption2)
                                    .foregroundColor(pal.accent)
                            }

                            Text(q.prompt)
                                .font(.headline)
                                .foregroundColor(pal.ink)

                            ForEach(q.options, id: \.self) { opt in
                                let isPicked = selectedOption == opt
                                let isRight = opt == q.answer
                                let bg: Color = {
                                    guard selectedOption != nil else { return pal.card }
                                    if isRight { return pal.green.opacity(0.2) }
                                    if isPicked { return Color.red.opacity(0.2) }
                                    return pal.card
                                }()
                                Button {
                                    guard selectedOption == nil else { return }
                                    selectedOption = opt
                                    if isRight { score += 1 }
                                    if let targetID = q.targetMistakeID {
                                        store.markMistakePracticed(id: targetID, correct: isRight)
                                    }
                                } label: {
                                    HStack {
                                        Text(opt)
                                            .font(.subheadline.bold())
                                            .foregroundColor(pal.ink)
                                        Spacer()
                                        if selectedOption != nil && isRight {
                                            Image(systemName: "checkmark.circle.fill").foregroundColor(pal.green)
                                        } else if selectedOption != nil && isPicked {
                                            Image(systemName: "xmark.circle.fill").foregroundColor(.red)
                                        }
                                    }
                                    .padding(12)
                                    .background(bg)
                                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(pal.border, lineWidth: 1))
                                    .cornerRadius(10)
                                }
                                .buttonStyle(.plain)
                            }

                            if selectedOption != nil {
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(q.explanation_vi)
                                        .font(.caption)
                                        .foregroundColor(pal.ink)
                                    HStack {
                                        Text("Mẫu: \(q.example_en)")
                                            .font(.caption.bold())
                                            .foregroundColor(pal.green)
                                        Spacer()
                                        Button {
                                            speaker.speak(q.example_en, rate: SpeechSpeaker.normalRate)
                                        } label: {
                                            Image(systemName: "speaker.wave.2.fill")
                                                .foregroundColor(pal.accent)
                                        }
                                    }
                                }
                                .padding(10)
                                .background(pal.cardSub)
                                .cornerRadius(10)

                                Button {
                                    if currentIndex + 1 < questions.count {
                                        currentIndex += 1
                                        selectedOption = nil
                                    } else {
                                        dismiss()
                                    }
                                } label: {
                                    Text(currentIndex + 1 < questions.count ? "Câu tiếp theo →" : "Hoàn thành (\(score)/\(questions.count))")
                                        .font(.subheadline.bold())
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 12)
                                        .background(pal.accent)
                                        .foregroundColor(.white)
                                        .cornerRadius(10)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding()
                    }
                }
            }
            .background(pal.bg.ignoresSafeArea())
            .navigationTitle("Luyện từ lỗi sai")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Đóng") { dismiss() }
                }
            }
            .onAppear {
                loadDrills()
            }
            .onDisappear {
                speaker.stop()
            }
        }
    }

    private func loadDrills() {
        let mistakes = store.prioritizedActiveMistakes(limit: 4)
        let weak = store.weakWords(limit: 4)
        let apiKey = store.geminiAPIKey

        guard !apiKey.isEmpty, (!mistakes.isEmpty || !weak.isEmpty) else {
            buildOfflineDrills(mistakes: mistakes, weak: weak)
            return
        }

        isLoading = true
        let mistakeList = mistakes.map { $0.pattern }.joined(separator: "; ")
        let weakList = weak.map { "\($0.word) (\($0.vi))" }.joined(separator: ", ")
        let prompt = """
        Create 3 short English multiple-choice correction drills for a Vietnamese learner (\(store.effectiveLearnerLevel().level.teachingRule)).
        Target mistakes (with code): [\(mistakes.map { "\($0.code ?? "general"): \($0.pattern)" }.joined(separator: "; "))].
        Set mistake_code on each question to the matching mistake code (or "" if general/vocab).
        Weak words: [\(weakList)].
        Each question must have: prompt (in Vietnamese/English), 3 concise options, exact answer matching one option, explanation_vi (short Vietnamese explanation), and example_en (short natural English sentence).
        Return JSON matching schema.
        """

        guard let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/gemini-3.5-flash-lite:generateContent") else {
            buildOfflineDrills(mistakes: mistakes, weak: weak)
            return
        }

        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 20
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(apiKey, forHTTPHeaderField: "x-goog-api-key")
        let body: [String: Any] = [
            "contents": [["parts": [["text": prompt]]]],
            "generationConfig": [
                "maxOutputTokens": 600,
                "responseMimeType": "application/json",
                "responseSchema": [
                    "type": "OBJECT",
                    "properties": [
                        "questions": [
                            "type": "ARRAY",
                            "items": [
                                "type": "OBJECT",
                                "properties": [
                                    "prompt": ["type": "STRING"],
                                    "options": ["type": "ARRAY", "items": ["type": "STRING"]],
                                    "answer": ["type": "STRING"],
                                    "explanation_vi": ["type": "STRING"],
                                    "example_en": ["type": "STRING"],
                                    "mistake_code": ["type": "STRING"]
                                ],
                                "required": ["prompt", "options", "answer", "explanation_vi", "example_en"]
                            ]
                        ]
                    ],
                    "required": ["questions"]
                ]
            ]
        ]
        req.httpBody = try? JSONSerialization.data(withJSONObject: body)

        URLSession.shared.dataTask(with: req) { data, resp, err in
            DispatchQueue.main.async {
                self.isLoading = false
                let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
                if err == nil, (200...299).contains(code),
                   let data = data,
                   let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let candidates = root["candidates"] as? [[String: Any]],
                   let content = candidates.first?["content"] as? [String: Any],
                   let parts = content["parts"] as? [[String: Any]],
                   let rawText = parts.first?["text"] as? String,
                   let jsonData = rawText.data(using: .utf8),
                   let payload = try? JSONDecoder().decode(MistakeDrillPayload.self, from: jsonData),
                   !payload.questions.isEmpty {
                    self.questions = payload.questions.map { q in
                        var copy = q
                        let qCode = (q.mistake_code ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                        if !qCode.isEmpty {
                            copy.targetMistakeID = mistakes.first(where: { ($0.code ?? "").lowercased() == qCode })?.id
                        }
                        return copy
                    }
                    self.statusText = "Bài tập được AI tạo riêng từ lỗi sai của bạn."
                } else {
                    self.buildOfflineDrills(mistakes: mistakes, weak: weak)
                }
            }
        }.resume()
    }

    private func buildOfflineDrills(mistakes: [MistakeRecord], weak: [WordItem]) {
        isLoading = false
        statusText = "Bài tập nền tảng (chế độ Offline)"
        var list: [MistakeDrillQuestion] = []
        if let w = weak.first {
            list.append(MistakeDrillQuestion(
                prompt: "Ôn lại từ hay quên: '\(w.word)' nghĩa là gì?",
                options: [w.vi, "Hợp đồng mới", "Thời gian nghỉ"].shuffled(),
                answer: w.vi,
                explanation_vi: "'\(w.word)' (\(w.ipa)) có nghĩa là '\(w.vi)'.",
                example_en: w.ex,
                mistake_code: nil,
                targetMistakeID: nil
            ))
        }
        let pastMistakeID = mistakes.first(where: { ($0.code ?? "").contains("past") || ($0.code ?? "").contains("tense") })?.id
        list.append(MistakeDrillQuestion(
            prompt: "Chọn câu đúng thì Quá khứ: 'Hôm qua tôi đã gửi báo giá'",
            options: ["I sent the quote yesterday.", "I send the quote yesterday.", "I am send the quote."],
            answer: "I sent the quote yesterday.",
            explanation_vi: "Quá khứ của 'send' là 'sent' (bất quy tắc).",
            example_en: "I sent the quote yesterday.",
            mistake_code: "past_tense",
            targetMistakeID: pastMistakeID
        ))
        let svaMistakeID = mistakes.first(where: { ($0.code ?? "").contains("subject_verb") })?.id
        list.append(MistakeDrillQuestion(
            prompt: "Chọn câu đúng với ngôi He/She: 'Anh ấy làm việc lúc 8 giờ'",
            options: ["He work at 8 AM.", "He works at 8 AM.", "He working at 8 AM."],
            answer: "He works at 8 AM.",
            explanation_vi: "Ngôi He/She/It ở hiện tại đơn phải thêm -s vào sau động từ.",
            example_en: "He works at 8 AM.",
            mistake_code: "subject_verb_agreement",
            targetMistakeID: svaMistakeID
        ))
        questions = list
    }
}

struct DailyReportSheet: View {
    @EnvironmentObject var store: WordStore
    @Environment(\.dismiss) var dismiss

    var body: some View {
        let pal = store.palette
        let m = store.dailyReportMetrics()
        let plan = store.dailyStudyPlan()
        NavigationStack {
            List {
                Section("Số liệu thực tế hôm nay") {
                    reportRow(title: "Trình độ hiện tại", value: "\(m.level.shortLabel)\(m.isAutoLevel ? " (Tự động)" : " (Tự chọn)")", pal: pal)
                    reportRow(title: "Từ đã thuộc tích lũy", value: "\(m.masteredCount) / \(m.totalWordsCount)", pal: pal)
                    reportRow(title: "Học mới + Ôn hôm nay", value: "\(m.todayNewCount + m.todayReviewCount) / \(m.dailyTarget) từ", pal: pal)
                    reportRow(title: "Lượt trò chuyện AI hôm nay", value: "\(m.chatTurnsToday) lượt", pal: pal)
                    reportRow(title: "Lượt nói Micro hôm nay", value: "\(m.micTurnsToday) lượt", pal: pal)
                    reportRow(title: "Từ cần ôn SRS hiện tại", value: "\(m.dueSRSCount) từ", pal: pal)
                    reportRow(title: "Chuỗi học liên tục", value: "\(m.streakCount) ngày", pal: pal)
                }

                Section("Từ hay quên & Lỗi cần chú ý") {
                    if m.weakWords.isEmpty && m.activeMistakes.isEmpty {
                        Text("Hôm nay bạn chưa ghi nhận điểm yếu nào nổi bật. Tiếp tục giữ nhịp nhé!")
                            .font(.caption)
                            .foregroundColor(pal.green)
                            .listRowBackground(pal.card)
                    } else {
                        if !m.weakWords.isEmpty {
                            Text("Từ hay quên: " + m.weakWords.map { $0.word }.joined(separator: ", "))
                                .font(.caption.bold())
                                .foregroundColor(pal.ink)
                                .listRowBackground(pal.card)
                        }
                        ForEach(m.activeMistakes) { err in
                            Text("• \(err.pattern) (lặp \(err.count) lần)")
                                .font(.caption)
                                .foregroundColor(pal.accent)
                                .listRowBackground(pal.card)
                        }
                    }
                }

                if !m.recentHistory.isEmpty {
                    Section("Xu hướng 7 ngày gần nhất") {
                        ForEach(m.recentHistory) { day in
                            HStack {
                                Text(day.date)
                                    .font(.caption.bold())
                                    .foregroundColor(pal.ink)
                                Spacer()
                                Text("\(day.vocabCount) từ • \(day.chatTurns) chat • \(day.micTurns) mic")
                                    .font(.caption2)
                                    .foregroundColor(pal.muted)
                            }
                            .listRowBackground(pal.card)
                        }
                    }
                }

                Section("Đề xuất bước tiếp theo") {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("1. Từ vựng: \(plan.vocabTask)")
                        Text("2. Ngữ pháp: \(plan.grammarTask)")
                        Text("3. Giao tiếp: \(plan.speakingTask)")
                    }
                    .font(.caption)
                    .foregroundColor(pal.muted)
                    .listRowBackground(pal.card)
                }
            }
            .scrollContentBackground(.hidden)
            .background(pal.bg)
            .navigationTitle("Báo cáo học tập")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Đóng") { dismiss() }
                }
            }
        }
    }

    private func reportRow(title: String, value: String, pal: ThemePalette) -> some View {
        HStack {
            Text(title).font(.caption).foregroundColor(pal.muted)
            Spacer()
            Text(value).font(.caption.bold()).foregroundColor(pal.ink)
        }
        .listRowBackground(pal.card)
    }
}

struct PracticeTabView: View {
    @EnvironmentObject var store: WordStore
    @Binding var selectedTab: Int
    @Binding var showSettings: Bool
    @State private var subTab: Int = 0
    @State private var showAddSheet = false

    var body: some View {
        let pal = store.palette
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Chế độ luyện tập", selection: $subTab) {
                    Text("🎯 Quiz & Thống kê").tag(0)
                    Text("📋 Sổ tay (\(store.allWords.count))").tag(1)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                .padding(.vertical, 8)
                .background(pal.bg)

                if subTab == 0 {
                    StatsAndQuizContent()
                } else {
                    NotebookListContent(selectedTab: $selectedTab)
                }
            }
            .background(pal.bg.ignoresSafeArea())
            .navigationTitle(subTab == 0 ? "Luyện tập & Quiz" : "Sổ tay Từ vựng")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(pal.bg, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { showSettings = true } label: {
                        Image(systemName: "gearshape.fill").foregroundColor(pal.accent)
                    }
                }
                if subTab == 1 {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            showAddSheet = true
                        } label: {
                            Image(systemName: "plus.circle.fill")
                                .foregroundColor(pal.accent)
                        }
                    }
                }
            }
            .sheet(isPresented: $showAddSheet) {
                AddCustomWordSheet()
                    .environmentObject(store)
                    .preferredColorScheme(store.selectedTheme.colorScheme)
            }
        }
    }
}

struct NotebookListContent: View {
    @EnvironmentObject var store: WordStore
    @Binding var selectedTab: Int
    @State private var searchText: String = ""
    @State private var filterMastered: Int = 0

    private var filteredWords: [WordItem] {
        store.allWords.filter { item in
            let matchesSearch = searchText.isEmpty ||
                item.word.localizedCaseInsensitiveContains(searchText) ||
                item.vi.localizedCaseInsensitiveContains(searchText)
            let isM = store.masteredIDs.contains(item.id)
            if filterMastered == 1 { return matchesSearch && isM }
            if filterMastered == 2 { return matchesSearch && !isM }
            return matchesSearch
        }
    }

    var body: some View {
        let pal = store.palette
        VStack(spacing: 0) {
            Picker("Lọc", selection: $filterMastered) {
                Text("Tất cả (\(store.allWords.count))").tag(0)
                Text("Đã thuộc (\(store.masteredIDs.count))").tag(1)
                Text("Chưa thuộc").tag(2)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal)
            .padding(.bottom, 8)
            .background(pal.bg)

            List(filteredWords) { item in
                Button {
                    store.selectWord(id: item.id)
                    selectedTab = 0
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 6) {
                                Text(item.word)
                                    .font(.headline)
                                    .foregroundColor(pal.ink)
                                Text(item.grammarTag)
                                    .font(.caption2.bold())
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(pal.accent.opacity(0.14))
                                    .foregroundColor(pal.accent)
                                    .cornerRadius(4)
                            }
                            Text("\(item.ipa)  •  \(item.vietnamesePhonetic)")
                                .font(.caption)
                                .foregroundColor(pal.muted)
                            Text(item.vi)
                                .font(.subheadline.bold())
                                .foregroundColor(pal.green)
                        }
                        Spacer()
                        if store.masteredIDs.contains(item.id) {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundColor(pal.green)
                        }
                    }
                }
                .listRowBackground(pal.card)
            }
            .scrollContentBackground(.hidden)
            .background(pal.bg)
            .searchable(text: $searchText, prompt: "Tìm từ tiếng Anh hoặc tiếng Việt...")
        }
    }
}

struct AddCustomWordSheet: View {
    @EnvironmentObject var store: WordStore
    @Environment(\.dismiss) var dismiss
    @FocusState private var isFormFocused: Bool
    @State private var word = ""
    @State private var ipa = ""
    @State private var vi = ""
    @State private var ex = ""
    @State private var pos = "Danh từ"
    private let posOptions = ["Danh từ", "Động từ", "Tính từ", "Trạng từ", "Cụm từ"]

    var body: some View {
        let pal = store.palette
        NavigationStack {
            Form {
                TextField("Từ tiếng Anh (VD: Quotation)", text: $word)
                    .focused($isFormFocused)
                    .listRowBackground(pal.card)
                TextField("Phiên âm IPA (tùy chọn)", text: $ipa)
                    .focused($isFormFocused)
                    .listRowBackground(pal.card)
                TextField("Nghĩa tiếng Việt", text: $vi)
                    .focused($isFormFocused)
                    .listRowBackground(pal.card)
                Picker("Từ loại", selection: $pos) {
                    ForEach(posOptions, id: \.self) { Text($0) }
                }.listRowBackground(pal.card)
                TextField("Câu ví dụ ngắn", text: $ex)
                    .focused($isFormFocused)
                    .listRowBackground(pal.card)
            }
            .scrollContentBackground(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .background(pal.bg)
            .navigationTitle("Thêm từ mới")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Hủy") {
                        isFormFocused = false
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Lưu") {
                        isFormFocused = false
                        store.addCustomWord(word: word, ipa: ipa, vi: vi, ex: ex, pos: pos)
                        dismiss()
                    }
                    .disabled(word.trimmingCharacters(in: .whitespaces).isEmpty || vi.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button {
                        isFormFocused = false
                    } label: {
                        Label("Ẩn bàn phím", systemImage: "keyboard.chevron.compact.down")
                            .font(.caption.bold())
                    }
                }
            }
            .onDisappear {
                isFormFocused = false
            }
        }
    }
}

enum QuizMode: Int, CaseIterable {
    case listenToMeaning = 0
    case meaningToWord = 1
    case wordToMeaning = 2
    case dictation = 3

    var title: String {
        switch self {
        case .listenToMeaning: return "Nghe → Nghĩa"
        case .meaningToWord: return "Nghĩa → Từ"
        case .wordToMeaning: return "Từ → Nghĩa"
        case .dictation: return "Nghe & Đánh vần"
        }
    }
}

struct StatsAndQuizContent: View {
    @EnvironmentObject var store: WordStore
    @StateObject private var speaker = SpeechSpeaker.shared

    @State private var quizMode: QuizMode = .listenToMeaning
    @State private var onlyLearnedScope: Bool = true
    @State private var quizQuestion: WordItem? = nil
    @State private var quizOptions: [WordItem] = []
    @State private var selectedOptionID: Int? = nil
    @State private var dictationInput: String = ""
    @FocusState private var isDictationFocused: Bool
    @State private var dictationChecked: Bool = false
    @State private var dictationCorrect: Bool = false
    @State private var showSpellingHint: Bool = false
    @State private var quizCorrectCount: Int = 0
    @State private var quizTotalCount: Int = 0

    var body: some View {
        let pal = store.palette
        ScrollView {
            VStack(spacing: 14) {
                summaryCard
                quizSection
            }
            .padding()
        }
        .scrollDismissesKeyboard(.interactively)
        .background(pal.bg)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button {
                    isDictationFocused = false
                } label: {
                    Label("Ẩn bàn phím", systemImage: "keyboard.chevron.compact.down")
                        .font(.caption.bold())
                }
            }
        }
        .onAppear {
            if quizQuestion == nil {
                generateQuiz(autoSpeak: false)
            }
        }
        .onDisappear {
            isDictationFocused = false
            speaker.stop()
        }
    }

    private var summaryCard: some View {
        let pal = store.palette
        let total = max(1, store.allWords.count)
        let mastered = store.masteredIDs.count
        let due = store.dueReviewWords.count
        return VStack(alignment: .leading, spacing: 10) {
            Text("Tiến độ của bạn")
                .font(.headline)
                .foregroundColor(pal.ink)
            ProgressView(value: Double(mastered), total: Double(total))
                .tint(pal.green)
            HStack {
                Label("\(mastered)/\(total) từ đã thuộc", systemImage: "checkmark.seal.fill")
                    .foregroundColor(pal.green)
                Spacer()
                Label("\(due) từ cần ôn", systemImage: "clock.fill")
                    .foregroundColor(pal.accent)
            }
            .font(.caption.bold())
        }
        .padding()
        .background(pal.card)
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(pal.border, lineWidth: 1))
        .cornerRadius(14)
    }

    private var quizSection: some View {
        let pal = store.palette
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Kiểm tra nhanh (Quiz)")
                    .font(.headline)
                    .foregroundColor(pal.ink)
                Spacer()
                Text("Đúng: \(quizCorrectCount)/\(quizTotalCount)")
                    .font(.caption.bold())
                    .foregroundColor(pal.green)
            }

            Toggle("Ưu tiên từ trong các bài đã học", isOn: $onlyLearnedScope)
                .font(.caption.bold())
                .foregroundColor(pal.ink)
                .tint(pal.accent)
                .onChange(of: onlyLearnedScope) { _, _ in
                    generateQuiz(autoSpeak: false)
                }

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                ForEach(QuizMode.allCases, id: \.rawValue) { m in
                    Button {
                        quizMode = m
                        generateQuiz(autoSpeak: m == .listenToMeaning || m == .dictation)
                    } label: {
                        Text(m.title)
                            .font(.caption.bold())
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(quizMode == m ? pal.accent : pal.cardSub)
                            .foregroundColor(quizMode == m ? .white : pal.ink)
                            .cornerRadius(10)
                    }
                }
            }

            if let q = quizQuestion {
                VStack(alignment: .leading, spacing: 10) {
                    if quizMode == .listenToMeaning || quizMode == .dictation {
                        HStack(spacing: 8) {
                            Button {
                                speaker.speak(q.word, rate: SpeechSpeaker.normalRate)
                            } label: {
                                Label("Nghe từ", systemImage: "speaker.wave.2.fill")
                                    .font(.subheadline.bold())
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 11)
                                    .background(pal.accent.opacity(0.15))
                                    .foregroundColor(pal.accent)
                                    .cornerRadius(10)
                            }
                            Button {
                                speaker.speak(q.word, rate: SpeechSpeaker.slowRate)
                            } label: {
                                Label("Chậm", systemImage: "tortoise.fill")
                                    .font(.subheadline.bold())
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 11)
                                    .background(pal.cardSub)
                                    .foregroundColor(pal.ink)
                                    .cornerRadius(10)
                            }
                        }
                    } else if quizMode == .meaningToWord {
                        Text(q.vi)
                            .font(.title3.bold())
                            .foregroundColor(pal.green)
                    } else {
                        Text(q.word)
                            .font(.title2.bold())
                            .foregroundColor(pal.ink)
                        Text(q.ipa)
                            .font(.caption.monospaced())
                            .foregroundColor(pal.muted)
                    }

                    if quizMode == .dictation {
                        dictationView(for: q)
                    } else {
                        multipleChoiceView(for: q)
                    }
                }
                .padding()
                .background(pal.card)
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(pal.border, lineWidth: 1))
                .cornerRadius(14)
            }
        }
        .padding()
        .background(pal.card.opacity(0.75))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(pal.border, lineWidth: 1))
        .cornerRadius(16)
    }

    private func dictationView(for q: WordItem) -> some View {
        let pal = store.palette
        return VStack(alignment: .leading, spacing: 10) {
            Text("Nghĩa gợi ý: \(q.vi)")
                .font(.caption.bold())
                .foregroundColor(pal.muted)

            if showSpellingHint {
                let firstChar = String(q.word.prefix(1))
                Text("Gợi ý: Bắt đầu bằng '\(firstChar)...' (\(q.word.count) ký tự)")
                    .font(.caption.bold())
                    .foregroundColor(pal.accent)
            }

            TextField("Gõ lại từ tiếng Anh bạn nghe được...", text: $dictationInput)
                .focused($isDictationFocused)
                .submitLabel(.done)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .onSubmit { isDictationFocused = false }
                .padding(.horizontal, 10)
                .padding(.vertical, 9)
                .background(pal.cardSub)
                .foregroundColor(pal.ink)
                .cornerRadius(10)
                .disabled(dictationChecked)

            if !dictationChecked {
                HStack {
                    Button("Gợi ý chữ đầu") {
                        showSpellingHint = true
                    }
                    .font(.caption.bold())
                    .foregroundColor(pal.accent)

                    Spacer()

                    Button("Kiểm tra") {
                        isDictationFocused = false
                        let cleanInput = dictationInput.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                        let cleanTarget = q.word.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                        dictationCorrect = (cleanInput == cleanTarget)
                        dictationChecked = true
                        quizTotalCount += 1
                        if dictationCorrect {
                            quizCorrectCount += 1
                            store.recordReview(wordID: q.id, remembered: true)
                        } else {
                            store.recordReview(wordID: q.id, remembered: false)
                        }
                    }
                    .font(.subheadline.bold())
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(pal.accent)
                    .foregroundColor(.white)
                    .cornerRadius(10)
                    .disabled(dictationInput.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            } else {
                Text(dictationCorrect ? "Chính xác! Từ đúng là \"\(q.word)\"." : "Chưa đúng. Đáp án đúng là: \(q.word) (\(q.ipa))")
                    .font(.subheadline.bold())
                    .foregroundColor(dictationCorrect ? pal.green : .red)

                Button {
                    generateQuiz(autoSpeak: true)
                } label: {
                    Text("Câu tiếp theo →")
                        .font(.subheadline.bold())
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(pal.accent)
                        .foregroundColor(.white)
                        .cornerRadius(10)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func multipleChoiceView(for q: WordItem) -> some View {
        let pal = store.palette
        return VStack(spacing: 8) {
            ForEach(quizOptions) { opt in
                let isSelected = selectedOptionID == opt.id
                let isRight = opt.id == q.id
                let bgColor: Color = {
                    guard selectedOptionID != nil else { return pal.cardSub }
                    if isRight { return pal.green.opacity(0.2) }
                    if isSelected { return Color.red.opacity(0.2) }
                    return pal.cardSub
                }()

                Button {
                    guard selectedOptionID == nil else { return }
                    selectedOptionID = opt.id
                    quizTotalCount += 1
                    if isRight {
                        quizCorrectCount += 1
                        store.recordReview(wordID: q.id, remembered: true)
                    } else {
                        store.recordReview(wordID: q.id, remembered: false)
                    }
                } label: {
                    HStack {
                        Text(quizMode == .meaningToWord ? opt.word : opt.vi)
                            .font(.subheadline.bold())
                            .foregroundColor(pal.ink)
                        Spacer()
                        if selectedOptionID != nil && isRight {
                            Image(systemName: "checkmark.circle.fill").foregroundColor(pal.green)
                        } else if selectedOptionID != nil && isSelected {
                            Image(systemName: "xmark.circle.fill").foregroundColor(.red)
                        }
                    }
                    .padding(12)
                    .background(bgColor)
                    .cornerRadius(10)
                }
            }

            if selectedOptionID != nil {
                Button {
                    generateQuiz(autoSpeak: quizMode == .listenToMeaning)
                } label: {
                    Text("Câu tiếp theo →")
                        .font(.subheadline.bold())
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(pal.accent)
                        .foregroundColor(.white)
                        .cornerRadius(10)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.top, 4)
            }
        }
    }

    private func generateQuiz(autoSpeak: Bool) {
        selectedOptionID = nil
        dictationInput = ""
        dictationChecked = false
        dictationCorrect = false
        showSpellingHint = false

        let pool: [WordItem]
        if onlyLearnedScope {
            let lessonIDs = Set(store.currentLesson?.words.map(\.id) ?? [])
            let studiedIDs = lessonIDs.union(store.masteredIDs).union(Set(store.wordReviews.keys))
            let scoped = store.allWords.filter { studiedIDs.contains($0.id) }
            pool = scoped.count >= 4 ? scoped : store.allWords
        } else {
            pool = store.allWords
        }

        let candidates = pool.filter { $0.id != quizQuestion?.id }
        guard let target = (candidates.isEmpty ? pool : candidates).randomElement() else { return }
        var opts = [target]
        let distractors = store.allWords.filter { $0.id != target.id }.shuffled().prefix(3)
        opts.append(contentsOf: distractors)
        quizQuestion = target
        quizOptions = opts.shuffled()

        if autoSpeak {
            speaker.speak(target.word, rate: SpeechSpeaker.normalRate)
        }
    }
}

struct SettingsView: View {
    @EnvironmentObject var store: WordStore
    @ObservedObject var reminderManager: StudyReminderManager
    @ObservedObject private var speaker = SpeechSpeaker.shared
    @Environment(\.dismiss) var dismiss
    @State private var apiKeyInput: String = ""
    @State private var sbURLInput: String = ""
    @State private var sbAnonInput: String = ""
    @State private var cloudEmailInput: String = ""
    @State private var cloudPassInput: String = ""
    @State private var showSupabaseConfig: Bool = false
    @State private var savedBanner: Bool = false
    @FocusState private var isApiKeyFocused: Bool

    @State private var showExporter = false
    @State private var showImporter = false
    @State private var backupDocument = BackupFileDocument()
    @State private var backupAlertTitle = ""
    @State private var backupAlertMessage = ""
    @State private var showBackupAlert = false
    @State private var showReleaseNotes = false
    @State private var showResetConfirm = false
    @State private var showResetDone = false

    private var appVersionText: String {
        let ver = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "2.1.8"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "36"
        return "\(ver) (Build \(build))"
    }

    private var backupFilename: String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        return "LexiNote_Backup_\(f.string(from: Date())).json"
    }

    private var lastAutoBackupText: String {
        guard let d = store.lastAutoBackupDate else { return "Chưa có bản tự động" }
        let f = DateFormatter()
        f.dateFormat = "HH:mm dd/MM/yyyy"
        return f.string(from: d)
    }

    var body: some View {
        let pal = store.palette
        NavigationStack {
            Form {
                Section(
                    header: Text("Giao diện ứng dụng (Theme)"),
                    footer: Text("Đồng bộ màu sắc toàn bộ Sổ tay, Mẫu câu, Quiz & Cài đặt.")
                ) {
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                        ForEach(LexiNoteTheme.allCases, id: \.self) { theme in
                            let selected = store.selectedTheme == theme
                            Button {
                                store.selectedTheme = theme
                            } label: {
                                Text(theme.title)
                                    .font(.caption.bold())
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 10)
                                    .background(selected ? pal.accent : pal.cardSub)
                                    .foregroundColor(selected ? .white : pal.ink)
                                    .cornerRadius(10)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)
                    .listRowBackground(pal.card)
                }

                Section(
                    header: Text("Giọng đọc & Tốc độ AI"),
                    footer: Text("App tự ưu tiên giọng tiếng Việt Nâng cao nếu máy đã tải. Để nghe tự nhiên nhất như người bản xứ, vào Cài đặt iPhone → Trợ năng → Nội dung được đọc → Giọng nói → Tiếng Việt → tải Linh (Nâng cao).")
                ) {
                    let viVoices = SpeechSpeaker.availableVoices(forPrefix: "vi")
                    Picker("Giọng tiếng Việt", selection: $speaker.vietnameseVoiceIdentifier) {
                        Text("Mặc định (vi-VN)").tag("")
                        ForEach(viVoices, id: \.identifier) { v in
                            Text(SpeechSpeaker.voiceDisplayName(v)).tag(v.identifier)
                        }
                    }
                    .listRowBackground(pal.card)

                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("Tốc độ tiếng Việt")
                                .foregroundColor(pal.ink)
                            Spacer()
                            Text(String(format: "%.2fx", speaker.vietnameseRate))
                                .font(.caption.bold())
                                .foregroundColor(pal.accent)
                            Button("Nghe thử") {
                                speaker.speak("Xin chào! Hôm nay bạn đã học rất tốt rồi nhé.", rate: SpeechSpeaker.normalRate, language: "vi-VN")
                            }
                            .font(.caption.bold())
                            .buttonStyle(.bordered)
                            .tint(pal.accent)
                        }
                        Slider(value: $speaker.vietnameseRate, in: 0.45...0.66, step: 0.01)
                            .tint(pal.accent)
                    }
                    .listRowBackground(pal.card)

                    let enVoices = SpeechSpeaker.availableVoices(forPrefix: "en")
                    Picker("Giọng tiếng Anh", selection: $speaker.englishVoiceIdentifier) {
                        Text("Mặc định (en-US)").tag("")
                        ForEach(enVoices, id: \.identifier) { v in
                            Text(SpeechSpeaker.voiceDisplayName(v)).tag(v.identifier)
                        }
                    }
                    .listRowBackground(pal.card)

                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("Tốc độ tiếng Anh")
                                .foregroundColor(pal.ink)
                            Spacer()
                            Text(String(format: "%.2fx", speaker.englishRate))
                                .font(.caption.bold())
                                .foregroundColor(pal.green)
                            Button("Nghe thử") {
                                speaker.speak("Hello! Let's practice English together today.", rate: SpeechSpeaker.normalRate, language: "en-US")
                            }
                            .font(.caption.bold())
                            .buttonStyle(.bordered)
                            .tint(pal.green)
                        }
                        Slider(value: $speaker.englishRate, in: 0.38...0.60, step: 0.01)
                            .tint(pal.green)
                    }
                    .listRowBackground(pal.card)

                    Toggle("Tự chỉnh tốc độ Anh theo trình độ (A0→B2+)", isOn: $speaker.adaptiveEnglishRate)
                        .tint(pal.green)
                        .listRowBackground(pal.card)

                    Toggle("AI Gemini nghe & chấm phát âm", isOn: $speaker.aiPronunciationJudgeEnabled)
                        .tint(pal.accent)
                        .listRowBackground(pal.card)

                    Toggle("Âm thanh chấm phát âm (Đúng / Nhắc / Sai)", isOn: $speaker.soundEffectsEnabled)
                        .tint(pal.accent)
                        .listRowBackground(pal.card)
                }

                Section(
                    header: Text("Nhắc nhở học hằng ngày"),
                    footer: Text("Thông báo sẽ tự cập nhật số từ cần ôn SRS và bài học hôm nay để nhắc bạn giữ chuỗi.")
                ) {
                    Toggle(isOn: Binding(
                        get: { reminderManager.isEnabled },
                        set: { reminderManager.setEnabled($0, plan: store.dailyStudyPlan()) }
                    )) {
                        Label("Bật thông báo nhắc học", systemImage: reminderManager.isEnabled ? "bell.badge.fill" : "bell")
                            .foregroundColor(pal.ink)
                    }
                    .tint(pal.green)
                    .listRowBackground(pal.card)

                    if reminderManager.isEnabled {
                        DatePicker(
                            "Giờ nhắc mỗi ngày",
                            selection: Binding(
                                get: { reminderManager.reminderTime },
                                set: {
                                    reminderManager.reminderTime = $0
                                    reminderManager.requestAndSchedule(plan: store.dailyStudyPlan())
                                }
                            ),
                            displayedComponents: .hourAndMinute
                        )
                        .listRowBackground(pal.card)
                    }

                    Button {
                        reminderManager.sendTestNotification(plan: store.dailyStudyPlan())
                    } label: {
                        Label("Gửi thử thông báo ngay (sau 5 giây)", systemImage: "bell.badge.fill")
                            .foregroundColor(pal.accent)
                    }
                    .listRowBackground(pal.card)

                    if !reminderManager.statusMessage.isEmpty {
                        Text(reminderManager.statusMessage)
                            .font(.caption)
                            .foregroundColor(reminderManager.permissionDenied ? .red : pal.green)
                            .listRowBackground(pal.card)
                    }

                    if reminderManager.permissionDenied, let url = URL(string: UIApplication.openSettingsURLString) {
                        Link("Mở Cài đặt iPhone để bật thông báo", destination: url)
                            .font(.caption.bold())
                            .foregroundColor(pal.accent)
                            .listRowBackground(pal.card)
                    }
                }

                Section(
                    header: Text("Sao lưu & Tự động sao lưu (7 ngày)"),
                    footer: Text("Bản tự động lưu tại Tệp → Trên iPhone → LexiNote/LexiNote_AutoBackup.json. Trước khi xóa app cài lại, nên bấm 'Xuất bản sao lưu' lưu thêm 1 bản ra iCloud Drive.")
                ) {
                    Toggle("Tự động sao lưu (.json)", isOn: $store.autoBackupEnabled)
                        .tint(pal.green)
                        .listRowBackground(pal.card)

                    if store.autoBackupEnabled {
                        Picker("Tần suất tự động", selection: $store.autoBackupFrequency) {
                            ForEach(AutoBackupFrequency.allCases, id: \.self) { f in
                                Text(f.title).tag(f)
                            }
                        }
                        .listRowBackground(pal.card)

                        HStack {
                            Text("Sao lưu tự động gần nhất")
                                .font(.caption)
                                .foregroundColor(pal.muted)
                            Spacer()
                            Text(lastAutoBackupText)
                                .font(.caption.bold())
                                .foregroundColor(pal.ink)
                        }
                        .listRowBackground(pal.card)
                    }

                    Button {
                        if let data = store.exportBackupData() {
                            backupDocument = BackupFileDocument(data: data)
                            showExporter = true
                        }
                    } label: {
                        Label("Xuất bản sao lưu (.json)", systemImage: "square.and.arrow.up")
                            .foregroundColor(pal.accent)
                    }
                    .listRowBackground(pal.card)

                    Button {
                        showImporter = true
                    } label: {
                        Label("Khôi phục từ file sao lưu (.json)", systemImage: "square.and.arrow.down")
                            .foregroundColor(pal.green)
                    }
                    .listRowBackground(pal.card)

                    if store.hasLocalAutoBackup {
                        Button {
                            switch store.restoreFromAutoBackup() {
                            case .success(let stats):
                                backupAlertTitle = "Khôi phục thành công!"
                                backupAlertMessage = "Đã khôi phục \(stats.mastered) từ đã thuộc, \(stats.reviews) lịch ôn SRS và \(stats.custom) từ tự thêm từ bản tự động."
                            case .failure(let err):
                                backupAlertTitle = "Lỗi khôi phục"
                                backupAlertMessage = err.localizedDescription
                            }
                            showBackupAlert = true
                        } label: {
                            Label("Khôi phục nhanh từ bản tự động trên máy", systemImage: "clock.arrow.circlepath")
                                .foregroundColor(pal.ink)
                        }
                        .listRowBackground(pal.card)
                    }
                }

                Section(
                    header: Text("Tài khoản & Đồng bộ Cloud (Email)"),
                    footer: Text("Đăng nhập cùng Email trên iPhone và LexiNote Web để gộp tiến độ tự động qua Supabase (miễn phí, không cần thẻ).")
                ) {
                    DisclosureGroup("Cấu hình máy chủ Supabase", isExpanded: $showSupabaseConfig) {
                        TextField("https://xxxx.supabase.co", text: $sbURLInput)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        SecureField("Supabase Anon Public Key...", text: $sbAnonInput)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        Button("Lưu cấu hình Supabase") {
                            store.supabaseURL = sbURLInput
                            store.supabaseAnonKey = sbAnonInput
                            showSupabaseConfig = false
                        }
                        .foregroundColor(pal.accent)
                    }
                    .listRowBackground(pal.card)

                    if store.isCloudSignedIn {
                        HStack {
                            Text("Tài khoản")
                            Spacer()
                            Text(store.cloudEmail).foregroundColor(pal.green).font(.caption.bold())
                        }
                        .listRowBackground(pal.card)

                        Button {
                            store.supabaseURL = sbURLInput
                            store.supabaseAnonKey = sbAnonInput
                            store.syncWithCloud()
                        } label: {
                            HStack {
                                Label(store.isSyncingCloud ? "Đang đồng bộ..." : "Đồng bộ ngay (2 chiều)", systemImage: "arrow.triangle.2.circlepath.icloud")
                                    .foregroundColor(pal.accent)
                                if store.isSyncingCloud {
                                    Spacer()
                                    ProgressView().scaleEffect(0.8)
                                }
                            }
                        }
                        .disabled(store.isSyncingCloud)
                        .listRowBackground(pal.card)

                        Button(role: .destructive) {
                            store.cloudSignOut()
                        } label: {
                            Label("Đăng xuất tài khoản Cloud", systemImage: "rectangle.portrait.and.arrow.right")
                        }
                        .listRowBackground(pal.card)
                    } else {
                        TextField("Email đăng nhập...", text: $cloudEmailInput)
                            .keyboardType(.emailAddress)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .listRowBackground(pal.card)
                        SecureField("Mật khẩu (>= 6 ký tự)...", text: $cloudPassInput)
                            .listRowBackground(pal.card)
                        HStack(spacing: 12) {
                            Button("Đăng nhập") {
                                store.supabaseURL = sbURLInput
                                store.supabaseAnonKey = sbAnonInput
                                store.cloudSignIn(email: cloudEmailInput, password: cloudPassInput)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(pal.accent)
                            .disabled(store.isSyncingCloud)

                            Button("Đăng ký") {
                                store.supabaseURL = sbURLInput
                                store.supabaseAnonKey = sbAnonInput
                                store.cloudSignUp(email: cloudEmailInput, password: cloudPassInput)
                            }
                            .buttonStyle(.bordered)
                            .tint(pal.green)
                            .disabled(store.isSyncingCloud)
                        }
                        .listRowBackground(pal.card)
                    }

                    if !store.cloudSyncStatus.isEmpty {
                        Text(store.cloudSyncStatus)
                            .font(.caption)
                            .foregroundColor(pal.muted)
                            .listRowBackground(pal.card)
                    }
                }

                Section(
                    header: Text("Gemini API Key (Bảo mật Keychain)"),
                    footer: Text("API Key được lưu an toàn trong iOS Keychain trên máy, không đưa vào file sao lưu.")
                ) {
                    SecureField("Dán Gemini API Key...", text: $apiKeyInput)
                        .focused($isApiKeyFocused)
                        .submitLabel(.done)
                        .onSubmit { isApiKeyFocused = false }
                        .listRowBackground(pal.card)
                    Button("Lưu API Key") {
                        isApiKeyFocused = false
                        store.geminiAPIKey = apiKeyInput
                        savedBanner = true
                    }
                    .foregroundColor(pal.accent)
                    .listRowBackground(pal.card)
                    if savedBanner {
                        Text("Đã lưu API Key vào Keychain!")
                            .font(.caption)
                            .foregroundColor(pal.green)
                            .listRowBackground(pal.card)
                    }
                }

                Section("Thông tin ứng dụng") {
                    HStack {
                        Text("Ứng dụng")
                        Spacer()
                        Text("LexiNote").foregroundColor(pal.muted)
                    }.listRowBackground(pal.card)
                    HStack {
                        Text("Phiên bản")
                        Spacer()
                        Text(appVersionText).foregroundColor(pal.muted)
                    }.listRowBackground(pal.card)
                    Button {
                        showReleaseNotes = true
                    } label: {
                        HStack {
                            Label("Ghi chú phiên bản (Có gì mới?)", systemImage: "doc.text.magnifyingglass")
                                .foregroundColor(pal.accent)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption)
                                .foregroundColor(pal.muted)
                        }
                    }.listRowBackground(pal.card)
                    HStack {
                        Text("Từ đã thuộc")
                        Spacer()
                        Text("\(store.masteredIDs.count) / \(store.allWords.count)")
                            .foregroundColor(pal.muted)
                    }.listRowBackground(pal.card)
                    Button(role: .destructive) {
                        showResetConfirm = true
                    } label: {
                        Label("Reset từ đã học & bắt đầu học lại", systemImage: "arrow.counterclockwise.circle.fill")
                    }.listRowBackground(pal.card)
                }
            }
            .scrollContentBackground(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .background(pal.bg)
            .navigationTitle("Cài đặt")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(pal.bg, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Đóng") {
                        isApiKeyFocused = false
                        dismiss()
                    }
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button {
                        isApiKeyFocused = false
                    } label: {
                        Label("Ẩn bàn phím", systemImage: "keyboard.chevron.compact.down")
                            .font(.caption.bold())
                    }
                }
            }
            .onAppear {
                apiKeyInput = store.geminiAPIKey
                sbURLInput = store.supabaseURL
                sbAnonInput = store.supabaseAnonKey
                cloudEmailInput = store.cloudEmail
                showSupabaseConfig = store.supabaseURL.isEmpty || store.supabaseAnonKey.isEmpty
            }
            .onDisappear {
                isApiKeyFocused = false
            }
            .fileExporter(
                isPresented: $showExporter,
                document: backupDocument,
                contentType: .json,
                defaultFilename: backupFilename
            ) { result in
                switch result {
                case .success:
                    backupAlertTitle = "Đã xuất bản sao lưu"
                    backupAlertMessage = "File \(backupFilename) đã được lưu. Khi cài lại app sau 7 ngày, bạn chỉ cần chọn file này để khôi phục!"
                case .failure(let error):
                    backupAlertTitle = "Chưa xuất được file"
                    backupAlertMessage = error.localizedDescription
                }
                showBackupAlert = true
            }
            .fileImporter(
                isPresented: $showImporter,
                allowedContentTypes: [.json],
                allowsMultipleSelection: false
            ) { result in
                switch result {
                case .success(let urls):
                    guard let url = urls.first else { return }
                    let accessing = url.startAccessingSecurityScopedResource()
                    defer { if accessing { url.stopAccessingSecurityScopedResource() } }
                    guard let data = try? Data(contentsOf: url) else {
                        backupAlertTitle = "Lỗi đọc file"
                        backupAlertMessage = "Không thể đọc dữ liệu từ file đã chọn."
                        showBackupAlert = true
                        return
                    }
                    switch store.importBackupData(data) {
                    case .success(let stats):
                        backupAlertTitle = "Khôi phục thành công!"
                        backupAlertMessage = "Đã khôi phục \(stats.mastered) từ đã thuộc, \(stats.reviews) lịch ôn SRS và \(stats.custom) từ tự thêm."
                    case .failure:
                        backupAlertTitle = "File không hợp lệ"
                        backupAlertMessage = "File này không đúng định dạng sao lưu của LexiNote."
                    }
                    showBackupAlert = true
                case .failure(let error):
                    backupAlertTitle = "Lỗi chọn file"
                    backupAlertMessage = error.localizedDescription
                    showBackupAlert = true
                }
            }
            .sheet(isPresented: $showReleaseNotes) {
                ReleaseNotesSheet()
                    .environmentObject(store)
                    .preferredColorScheme(store.selectedTheme.colorScheme)
            }
            .alert("Xác nhận reset tiến độ học?", isPresented: $showResetConfirm) {
                Button("Hủy", role: .cancel) { }
                Button("Reset toàn bộ", role: .destructive) {
                    store.resetLearningProgress()
                    showResetDone = true
                }
            } message: {
                Text("Toàn bộ từ đã thuộc, lịch ôn SRS, bài học hiện tại và số đếm hôm nay sẽ về 0 (API Key, từ tự thêm, danh sách lỗi & trình độ chọn tay vẫn giữ nguyên — vào Hồ sơ trí nhớ nếu muốn xóa riêng).")
            }
            .alert("Đã reset xong!", isPresented: $showResetDone) {
                Button("Bắt đầu học ngay", role: .cancel) { }
            } message: {
                Text("Bạn đã sẵn sàng bắt đầu lộ trình học chính thức từ Bài 1.")
            }
            .alert(backupAlertTitle, isPresented: $showBackupAlert) {
                Button("Đóng", role: .cancel) {}
            } message: {
                Text(backupAlertMessage)
            }
        }
    }
}
