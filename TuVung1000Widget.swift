import WidgetKit
import SwiftUI
import AppIntents

struct NextWordIntent: AppIntent {
    static var title: LocalizedStringResource = "Đổi từ mới"
    static var description = IntentDescription("Chuyển sang một từ tiếng Anh ngẫu nhiên khác.")

    func perform() async throws -> some IntentResult {
        WordStore.shared.pickRandomNext(unlearnedOnly: WordStore.shared.widgetUnlearnedOnly)
        return .result()
    }
}

struct WordEntry: TimelineEntry {
    let date: Date
    let item: WordItem
    let theme: AppTheme
}

struct WordProvider: TimelineProvider {
    func placeholder(in context: Context) -> WordEntry {
        WordEntry(date: .now, item: WordStore.shared.currentWord, theme: WordStore.shared.selectedTheme)
    }

    func getSnapshot(in context: Context, completion: @escaping (WordEntry) -> Void) {
        completion(WordEntry(date: .now, item: WordStore.shared.currentWord, theme: WordStore.shared.selectedTheme))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<WordEntry>) -> Void) {
        let current = WordStore.shared.currentWord
        let theme = WordStore.shared.selectedTheme
        let entry = WordEntry(date: .now, item: current, theme: theme)
        let mins = WordStore.shared.refreshMinutes
        let nextUpdate = Calendar.current.date(byAdding: .minute, value: mins, to: .now) ?? .now.addingTimeInterval(Double(mins * 60))
        completion(Timeline(entries: [entry], policy: .after(nextUpdate)))
    }
}

struct TuVungWidgetEntryView: View {
    @Environment(\.widgetFamily) var family
    var entry: WordProvider.Entry

    var body: some View {
        let theme = entry.theme
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .center) {
                Text(entry.item.word)
                    .font(.system(size: family == .systemSmall ? 18 : 22, weight: .bold))
                    .foregroundStyle(theme.primaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)

                Spacer()

                if family != .systemSmall {
                    Button(intent: NextWordIntent()) {
                        Label("Đổi từ", systemImage: "arrow.triangle.2.circlepath")
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(theme.buttonBg, in: Capsule())
                            .foregroundStyle(theme.ipaColor)
                    }
                    .buttonStyle(.plain)
                }
            }

            if !entry.item.ipa.isEmpty {
                Text(entry.item.ipa)
                    .font(.caption)
                    .foregroundStyle(theme.ipaColor)
            }

            Spacer(minLength: 2)

            Text(entry.item.vi)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(theme.meaningColor)
                .lineLimit(2)

            if family != .systemSmall {
                HStack {
                    Text(entry.item.ex)
                        .font(.caption.italic())
                        .foregroundStyle(theme.secondaryText)
                        .lineLimit(2)
                    Spacer()
                    Text("#\(entry.item.id)")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.gray)
                }
            }
        }
        .widgetURL(URL(string: "tuvung1000://speak"))
        .containerBackground(theme.cardBackground, for: .widget)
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
