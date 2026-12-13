import WidgetKit
import SwiftUI
import AppIntents

enum WidgetThemeOption: String, AppEnum {
    case auto = "auto"
    case paper = "paper"
    case matcha = "matcha"
    case midnight = "midnight"
    case ocean = "ocean"

    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Chủ đề Widget"
    static var caseDisplayRepresentations: [WidgetThemeOption: DisplayRepresentation] = [
        .auto: "Tự động (Theo iPhone)",
        .paper: "☀️ Giấy Ấm",
        .matcha: "🌿 Matcha",
        .midnight: "🌙 Midnight",
        .ocean: "🌊 Deep Ocean"
    ]
}

struct SelectWidgetThemeIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "Chủ đề LexiNote"
    static var description = IntentDescription("Chọn màu giao diện riêng cho tiện ích LexiNote.")

    @Parameter(title: "Chủ đề giao diện", default: .auto)
    var themeOption: WidgetThemeOption
}

struct NextWordIntent: AppIntent {
    static var title: LocalizedStringResource = "Đổi từ tiếp theo"
    func perform() async throws -> some IntentResult {
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}

struct WordEntry: TimelineEntry {
    let date: Date
    let item: WordItem
    let themeOption: WidgetThemeOption
}

struct WordProvider: AppIntentTimelineProvider {
    private let suiteName = "group.com.tuvung1000.shared"

    func placeholder(in context: Context) -> WordEntry {
        WordEntry(
            date: Date(),
            item: WordItem(id: 1, word: "Hello", ipa: "/həˈloʊ/", vi: "Xin chào", ex: "Hello, how are you?"),
            themeOption: .auto
        )
    }

    func snapshot(for configuration: SelectWidgetThemeIntent, in context: Context) async -> WordEntry {
        WordEntry(date: Date(), item: loadRandomWord(), themeOption: configuration.themeOption)
    }

    func timeline(for configuration: SelectWidgetThemeIntent, in context: Context) async -> Timeline<WordEntry> {
        let entry = WordEntry(date: Date(), item: loadRandomWord(), themeOption: configuration.themeOption)
        let next = Calendar.current.date(byAdding: .hour, value: 2, to: Date()) ?? Date().addingTimeInterval(7200)
        return Timeline(entries: [entry], policy: .after(next))
    }

    private func loadRandomWord() -> WordItem {
        var words: [WordItem] = []
        if let url = Bundle.main.url(forResource: "words", withExtension: "json"),
           let data = try? Data(contentsOf: url),
           let decoded = try? JSONDecoder().decode([WordItem].self, from: data) {
            words = decoded
        }
        let defaults = UserDefaults(suiteName: suiteName)
        if let customData = defaults?.data(forKey: "custom_words_v1"),
           let custom = try? JSONDecoder().decode([WordItem].self, from: customData) {
            words += custom
        }
        let mastered = Set(defaults?.array(forKey: "mastered_word_ids_v1") as? [Int] ?? [])
        let pool = words.filter { !mastered.contains($0.id) }
        return (pool.isEmpty ? words : pool).randomElement()
            ?? WordItem(id: 1, word: "Hello", ipa: "/həˈloʊ/", vi: "Xin chào", ex: "Hello, how are you?")
    }
}

struct TuVung1000WidgetView: View {
    @Environment(\.widgetFamily) var family
    @Environment(\.colorScheme) var colorScheme
    var entry: WordEntry

    private var activeTheme: LexiNoteTheme {
        switch entry.themeOption {
        case .auto:
            return colorScheme == .dark ? .midnight : .paper
        case .paper:
            return .paper
        case .matcha:
            return .matcha
        case .midnight:
            return .midnight
        case .ocean:
            return .ocean
        }
    }

    var body: some View {
        let pal = activeTheme.palette
        contentView(pal: pal)
            .containerBackground(for: .widget) {
                pal.bg
            }
    }

    @ViewBuilder
    private func contentView(pal: ThemePalette) -> some View {
        switch family {
        case .accessoryInline:
            Text("\(entry.item.word) — \(entry.item.vi)")
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Text(entry.item.word)
                        .font(.headline.bold())
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .layoutPriority(1)
                        .widgetAccentable()
                    Text("• \(entry.item.grammarTag)")
                        .font(.caption2)
                        .opacity(0.8)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                Text(entry.item.vietnamesePhonetic)
                    .font(.caption2.bold())
                    .opacity(0.9)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Text(entry.item.vi)
                    .font(.caption)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        case .systemSmall:
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(entry.item.grammarTag)
                        .font(.system(size: 10, weight: .bold))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(pal.accent.opacity(0.15))
                        .foregroundColor(pal.accent)
                        .cornerRadius(4)
                        .lineLimit(1)
                    Spacer()
                    if let url = URL(string: "tuvung1000://speak?id=\(entry.item.id)") {
                        Link(destination: url) {
                            Image(systemName: "speaker.wave.2.fill")
                                .font(.caption)
                                .foregroundColor(pal.accent)
                        }
                    }
                }
                Text(entry.item.word)
                    .font(.title3.bold())
                    .foregroundColor(pal.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.58)
                Text(entry.item.vietnamesePhonetic)
                    .font(.caption2.bold())
                    .foregroundColor(pal.muted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.65)
                Spacer(minLength: 0)
                Text(entry.item.vi)
                    .font(.caption.bold())
                    .foregroundColor(pal.green)
                    .lineLimit(2)
                    .minimumScaleFactor(0.75)
            }
            .padding(2)
        default:
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text("#\(entry.item.id) • \(entry.item.grammarTag)")
                        .font(.caption2.bold())
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(pal.accent.opacity(0.15))
                        .foregroundColor(pal.accent)
                        .cornerRadius(5)
                        .lineLimit(1)
                    Spacer()
                    if let url = URL(string: "tuvung1000://speak?id=\(entry.item.id)") {
                        Link(destination: url) {
                            Image(systemName: "speaker.wave.2.fill")
                                .font(.subheadline)
                                .foregroundColor(pal.accent)
                        }
                    }
                    Button(intent: NextWordIntent()) {
                        Image(systemName: "arrow.triangle.2.circlepath")
                            .font(.subheadline)
                            .foregroundColor(pal.muted)
                    }
                    .buttonStyle(.plain)
                }

                Text(entry.item.word)
                    .font(.title3.bold())
                    .foregroundColor(pal.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.68)

                HStack(spacing: 6) {
                    Text(entry.item.ipa)
                        .font(.caption.monospaced())
                        .foregroundColor(pal.accent)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    Spacer(minLength: 4)
                    Text(entry.item.vietnamesePhonetic)
                        .font(.caption2.bold())
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(pal.cardSub)
                        .foregroundColor(pal.ink)
                        .cornerRadius(5)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }

                Spacer(minLength: 0)

                Text(entry.item.vi)
                    .font(.subheadline.bold())
                    .foregroundColor(pal.green)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                Text(entry.item.ex)
                    .font(.caption)
                    .italic()
                    .foregroundColor(pal.muted)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
            }
            .padding(2)
        }
    }
}

@main
struct TuVung1000Widget: Widget {
    let kind: String = "TuVung1000Widget"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: kind, intent: SelectWidgetThemeIntent.self, provider: WordProvider()) { entry in
            TuVung1000WidgetView(entry: entry)
        }
        .configurationDisplayName("LexiNote")
        .description("Bấm giữ tiện ích → Sửa tiện ích để chọn chủ đề màu riêng.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline])
    }
}