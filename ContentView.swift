import SwiftUI

struct ContentView: View {
    @State private var currentWord: WordItem = WordStore.shared.currentWord
    @State private var learnedIDs: Set<Int> = WordStore.shared.learnedIDs
    @State private var speechRate: Float = WordStore.shared.speechRate
    @State private var searchText: String = ""
    @State private var showSearch: Bool = false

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
            VStack(spacing: 20) {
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

                // Thẻ từ vựng chính
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(currentWord.word)
                                .font(.system(size: 34, weight: .bold))
                                .foregroundStyle(.white)
                            Text(currentWord.ipa)
                                .font(.title3)
                                .foregroundStyle(Color(red: 1.0, green: 0.84, blue: 0.04))
                        }
                        Spacer()
                        Button {
                            store.toggleLearned(id: currentWord.id)
                            learnedIDs = store.learnedIDs
                        } label: {
                            Image(systemName: learnedIDs.contains(currentWord.id) ? "checkmark.circle.fill" : "circle")
                                .font(.title2)
                                .foregroundStyle(learnedIDs.contains(currentWord.id) ? .green : .gray)
                        }
                    }

                    Divider().overlay(.white.opacity(0.15))

                    Text(currentWord.vi)
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(Color(red: 0.19, green: 0.82, blue: 0.35))

                    Text(currentWord.ex)
                        .font(.body.italic())
                        .foregroundStyle(.white.opacity(0.8))
                }
                .padding(22)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(red: 0.11, green: 0.11, blue: 0.12), in: RoundedRectangle(cornerRadius: 20))

                // Các nút thao tác nhanh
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
                        speech.speak(currentWord.ex, rate: speechRate)
                    } label: {
                        Label("Đọc ví dụ", systemImage: "text.bubble.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                }

                Button {
                    currentWord = store.pickRandomNext()
                    speech.speak(currentWord.word, rate: speechRate)
                } label: {
                    Label("Đổi từ mới", systemImage: "arrow.triangle.2.circlepath")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .tint(.orange)

                // Thanh chỉnh tốc độ đọc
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
                Button {
                    showSearch = true
                } label: {
                    Image(systemName: "magnifyingglass")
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
                    .navigationTitle("Danh sách 1.000 từ")
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("Đóng") { showSearch = false }
                        }
                    }
                }
            }
        }
    }
}
