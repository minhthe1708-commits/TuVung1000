import SwiftUI

struct ContentView: View {
    @Environment(\.scenePhase) private var scenePhase
    @State private var currentWord: WordItem = WordStore.shared.currentWord
    @State private var learnedIDs: Set<Int> = WordStore.shared.learnedIDs
    @State private var speechRate: Float = WordStore.shared.speechRate
    @State private var autoSpeakOnNext: Bool = WordStore.shared.autoSpeakOnNext
    @State private var theme: AppTheme = WordStore.shared.selectedTheme
    @State private var searchText: String = ""
    @State private var showSearch: Bool = false
    @State private var showSettings: Bool = false

    private let store = WordStore.shared
    private let speech = SpeechManager.shared

    var filteredWords: [WordItem] {
        guard !searchText.trimmingCharacters(in: .whitespaces).isEmpty else {
            return store.allWords
        }
        let q = searchText.lowercased()
        return store.allWords.filter {
            $0.word.lowercased().contains(q) || $0.vi.lowercased().contains(q)
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 18) {
                HStack {
                    Text("Đã thuộc: \(learnedIDs.count)/\(store.allWords.count)")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("#\(currentWord.id)")
                        .font(.caption.monospacedDigit())
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(.ultraThinMaterial, in: Capsule())
                }

                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(currentWord.word)
                                .font(.system(size: 34, weight: .bold))
                                .foregroundStyle(theme.primaryText)
                            if !currentWord.ipa.isEmpty {
                                Text(currentWord.ipa)
                                    .font(.title3)
                                    .foregroundStyle(theme.ipaColor)
                            }
                        }
                        Spacer()
                        Button {
                            store.toggleLearned(id: currentWord.id)
                            learnedIDs = store.learnedIDs
                        } label: {
                            Image(systemName: learnedIDs.contains(currentWord.id) ? "checkmark.circle.fill" : "circle")
                                .font(.title2)
                                .foregroundStyle(learnedIDs.contains(currentWord.id) ? theme.meaningColor : .gray)
                        }
                    }

                    Divider().overlay(theme.primaryText.opacity(0.15))

                    Text(currentWord.vi)
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(theme.meaningColor)

                    if !currentWord.ex.isEmpty {
                        Text(currentWord.ex)
                            .font(.body.italic())
                            .foregroundStyle(theme.secondaryText)
                    }
                }
                .padding(22)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(theme.cardBackground, in: RoundedRectangle(cornerRadius: 20))
                .overlay(
                    RoundedRectangle(cornerRadius: 20)
                        .stroke(theme.primaryText.opacity(0.08), lineWidth: 1)
                )

                HStack(spacing: 12) {
                    Button {
                        speech.speak(currentWord.word, rate: speechRate)
                    } label: {
                        Label("Đọc từ", systemImage: "speaker.wave.2.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.blue)

                    Button {
                        let target = currentWord.ex.isEmpty ? currentWord.word : currentWord.ex
                        speech.speak(target, rate: speechRate)
                    } label: {
                        Label("Đọc ví dụ", systemImage: "text.bubble.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                }

                Button {
                    currentWord = store.pickRandomNext(unlearnedOnly: store.widgetUnlearnedOnly)
                    if autoSpeakOnNext {
                        speech.speak(currentWord.word, rate: speechRate)
                    }
                } label: {
                    Label("Đổi từ mới", systemImage: "arrow.triangle.2.circlepath")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .tint(.orange)

                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Tốc độ giọng đọc")
                            .font(.subheadline.weight(.medium))
                        Spacer()
                        Text(String(format: "%.2fx", speechRate * 2))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    HStack {
                        Text("Chậm").font(.caption).foregroundStyle(.secondary)
                        Slider(value: $speechRate, in: 0.25...0.55, step: 0.02)
                            .onChange(of: speechRate) { _, newValue in
                                store.speechRate = newValue
                            }
                        Text("Nhanh").font(.caption).foregroundStyle(.secondary)
                    }
                }
                .padding()
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14))

                Spacer()
            }
            .padding()
            .navigationTitle("1.000 Từ Tiếng Anh")
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button {
                        showSearch = true
                    } label: {
                        Image(systemName: "magnifyingglass")
                    }
                    Button {
                        showSettings = true
                    } label: {
                        Image(systemName: "gearshape")
                    }
                }
            }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active {
                    syncFromStore()
                }
            }
            .onOpenURL { url in
                syncFromStore()
                if url.host == "speak" {
                    speech.speak(currentWord.word, rate: speechRate)
                }
            }
            .sheet(isPresented: $showSearch) {
                NavigationStack {
                    List(filteredWords) { item in
                        Button {
                            store.selectWord(id: item.id)
                            currentWord = item
                            showSearch = false
                        } label: {
                            HStack {
                                VStack(alignment: .leading) {
                                    Text(item.word).font(.headline)
                                    Text(item.vi).font(.subheadline).foregroundStyle(.secondary)
                                }
                                Spacer()
                                if learnedIDs.contains(item.id) {
                                    Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                                }
                            }
                        }
                        .foregroundStyle(.primary)
                    }
                    .searchable(text: $searchText, prompt: "Tìm từ tiếng Anh hoặc tiếng Việt")
                    .navigationTitle("Danh sách \(store.allWords.count) từ")
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("Đóng") { showSearch = false }
                        }
                    }
                }
            }
            .sheet(isPresented: $showSettings, onDismiss: {
                syncFromStore()
            }) {
                SettingsView()
            }
        }
        .preferredColorScheme(theme.colorScheme)
    }

    private func syncFromStore() {
        currentWord = store.currentWord
        speechRate = store.speechRate
        learnedIDs = store.learnedIDs
        autoSpeakOnNext = store.autoSpeakOnNext
        theme = store.selectedTheme
    }
}

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var newWord: String = ""
    @State private var newIPA: String = ""
    @State private var newVi: String = ""
    @State private var newEx: String = ""
    @State private var bulkText: String = ""
    @State private var importMessage: String = ""

    @State private var selectedTheme: AppTheme = WordStore.shared.selectedTheme
    @State private var autoSpeak: Bool = WordStore.shared.autoSpeakOnNext
    @State private var unlearnedOnly: Bool = WordStore.shared.widgetUnlearnedOnly
    @State private var refreshMinutes: Int = WordStore.shared.refreshMinutes
    @State private var customWords: [WordItem] = WordStore.shared.customWords
    @State private var showResetConfirm: Bool = false

    private let store = WordStore.shared

    var body: some View {
        NavigationStack {
            Form {
                Section("Giao diện (Theme)") {
                    ForEach(AppTheme.allCases) { item in
                        Button {
                            selectedTheme = item
                            store.selectedTheme = item
                        } label: {
                            HStack(spacing: 12) {
                                Circle()
                                    .fill(item.cardBackground)
                                    .frame(width: 24, height: 24)
                                    .overlay(Circle().stroke(Color.gray.opacity(0.4), lineWidth: 1))
                                Text(item.displayName)
                                    .foregroundStyle(.primary)
                                Spacer()
                                if selectedTheme == item {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(.blue)
                                        .fontWeight(.semibold)
                                }
                            }
                        }
                    }
                }

                Section("Thêm 1 từ mới") {
                    TextField("Từ tiếng Anh (vd: Sample)", text: $newWord)
                        .textInputAutocapitalization(.never)
                    TextField("Phiên âm IPA (tùy chọn)", text: $newIPA)
                        .textInputAutocapitalization(.never)
                    TextField("Nghĩa tiếng Việt (vd: Hàng mẫu)", text: $newVi)
                    TextField("Câu ví dụ (tùy chọn)", text: $newEx)
                    Button("Thêm vào kho từ vựng") {
                        store.addCustomWord(word: newWord, ipa: newIPA, vi: newVi, ex: newEx)
                        newWord = ""; newIPA = ""; newVi = ""; newEx = ""
                        customWords = store.customWords
                        importMessage = "Đã thêm 1 từ mới!"
                    }
                    .disabled(newWord.trimmingCharacters(in: .whitespaces).isEmpty || newVi.trimmingCharacters(in: .whitespaces).isEmpty)
                }

                Section {
                    Text("Mỗi dòng 1 từ theo mẫu:\nTừ | Phiên âm | Nghĩa | Ví dụ\n(hoặc ngắn gọn: Từ | Nghĩa)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    TextEditor(text: $bulkText)
                        .frame(minHeight: 110)
                        .font(.callout)
                    Button("Nạp danh sách từ") {
                        let count = store.importBulk(text: bulkText)
                        customWords = store.customWords
                        if count > 0 {
                            bulkText = ""
                            importMessage = "Đã nạp thành công \(count) từ mới!"
                        } else {
                            importMessage = "Không nhận diện được dòng hợp lệ (cần dấu |)."
                        }
                    }
                    .disabled(bulkText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    if !importMessage.isEmpty {
                        Text(importMessage)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.green)
                    }
                } header: {
                    Text("Nạp hàng loạt nhiều từ")
                }

                if !customWords.isEmpty {
                    Section("Từ bạn đã tự thêm (\(customWords.count))") {
                        ForEach(customWords) { item in
                            HStack {
                                VStack(alignment: .leading) {
                                    Text(item.word).font(.headline)
                                    Text(item.vi).font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Button(role: .destructive) {
                                    store.removeCustomWord(id: item.id)
                                    customWords = store.customWords
                                } label: {
                                    Image(systemName: "trash")
                                }
                            }
                        }
                    }
                }

                Section("Cài đặt học & Widget") {
                    Toggle("Tự động đọc khi bấm Đổi từ", isOn: $autoSpeak)
                        .onChange(of: autoSpeak) { _, val in
                            store.autoSpeakOnNext = val
                        }
                    Toggle("Chỉ hiện từ chưa thuộc trên Widget", isOn: $unlearnedOnly)
                        .onChange(of: unlearnedOnly) { _, val in
                            store.widgetUnlearnedOnly = val
                        }
                    Picker("Chu kỳ tự đổi từ trên Widget", selection: $refreshMinutes) {
                        Text("15 phút").tag(15)
                        Text("30 phút").tag(30)
                        Text("1 giờ").tag(60)
                        Text("2 giờ").tag(120)
                    }
                    .onChange(of: refreshMinutes) { _, val in
                        store.refreshMinutes = val
                    }
                }

                Section("Dữ liệu học tập") {
                    Button("Đặt lại tiến độ Đã thuộc", role: .destructive) {
                        showResetConfirm = true
                    }
                }
            }
            .navigationTitle("Cài đặt")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Xong") { dismiss() }
                }
            }
            .confirmationDialog("Xóa toàn bộ đánh dấu Đã thuộc?", isPresented: $showResetConfirm, titleVisibility: .visible) {
                Button("Đặt lại", role: .destructive) {
                    store.resetLearned()
                }
                Button("Hủy", role: .cancel) {}
            }
        }
        .preferredColorScheme(selectedTheme.colorScheme)
    }
}
