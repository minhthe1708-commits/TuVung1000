import WidgetKit
import SwiftUI
import AppIntents

struct NextWordIntent: AppIntent {
    static var title: LocalizedStringResource = "Đổi từ mới"
    static var description = IntentDescription("Chuyển sang một từ tiếng Anh ngẫu nhiên khác.")

    func perform() async throws -> some IntentResult {
        WordStore.shared.pickRandomNext()
        return .result()
    }
}

struct WordEntry: TimelineEntry {
    let date: Date
    let item: WordItem
}

struct WordProvider: TimelineProvider {
    func placeholder(in context: Context) -> WordEntry {
        WordEntry(date: .now, item: WordStore.shared.allWords.first!)
    }

    func getSnapshot(in context: Context, completion: @escaping (WordEntry) -> Void) {
        completion(WordEntry(date: .now, item: WordStore.shared.currentWord))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<WordEntry>) -> Void) {
        let current = WordStore.shared.currentWord
        let entry = WordEntry(date: .now, item: current)
        // Tự động làm mới sau mỗi 30 phút
        let nextUpdate = Calendar.current.date(byAdding: .minute, value: 30, to: .now) ?? .now.addingTimeInterval(1800)
        completion(Timeline(entries: [entry], policy: .after(nextUpdate)))
    }
}

struct TuVungWidgetEntryView: View {
    @Environment(\.widgetFamily) var family
    var entry: WordProvider.Entry

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .center) {
                Text(entry.item.word)
                    .font(.system(size: family == .systemSmall ? 18 : 22, weight: .bold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)

                Spacer()

                if family != .systemSmall {
                    Button(intent: NextWordIntent()) {
                        Label("Đổi từ", systemImage: "arrow.triangle.2.circlepath")
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.white.opacity(0.15), in: Capsule())
                            .foregroundStyle(Color(red: 1.0, green: 0.84, blue: 0.04))
                    }
                    .buttonStyle(.plain)
                }
            }

            Text(entry.item.ipa)
                .font(.caption)
                .foregroundStyle(Color(red: 1.0, green: 0.84, blue: 0.04))

            Spacer(minLength: 2)

            Text(entry.item.vi)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color(red: 0.19, green: 0.82, blue: 0.35))
                .lineLimit(2)

            if family != .systemSmall {
                HStack {
                    Text(entry.item.ex)
                        .font(.caption.italic())
                        .foregroundStyle(.white.opacity(0.75))
                        .lineLimit(2)
                    Spacer()
                    Text("#\(entry.item.id)")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.gray)
                }
            }
        }
        .containerBackground(Color(red: 0.11, green: 0.11, blue: 0.12), for: .widget)
    }
}

@main
struct TuVung1000Widget: Widget {
    let kind: String = "TuVung1000Widget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: WordProvider()) { entry in
            TuVungWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("1.000 Từ Tiếng Anh")
        .description("Hiển thị từ vựng tiếng Anh kèm IPA, nghĩa tiếng Việt và nút đổi từ ngay trên màn hình.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
