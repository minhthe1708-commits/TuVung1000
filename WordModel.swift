import Foundation
import SwiftUI
import WidgetKit

struct WordItem: Codable, Identifiable, Hashable {
    let id: Int
    let word: String
    let ipa: String
    let vi: String
    let ex: String
    var isCustom: Bool?
}

enum AppTheme: String, CaseIterable, Identifiable {
    case midnight
    case ocean
    case forest
    case plum
    case light

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .midnight: return "Tối cổ điển"
        case .ocean: return "Xanh đại dương"
        case .forest: return "Xanh rừng"
        case .plum: return "Tím hoàng hôn"
        case .light: return "Sáng tối giản"
        }
    }

    var cardBackground: Color {
        switch self {
        case .midnight: return Color(red: 0.11, green: 0.11, blue: 0.12)
        case .ocean: return Color(red: 0.06, green: 0.12, blue: 0.21)
        case .forest: return Color(red: 0.06, green: 0.14, blue: 0.11)
        case .plum: return Color(red: 0.14, green: 0.08, blue: 0.18)
        case .light: return Color(red: 0.96, green: 0.96, blue: 0.98)
        }
    }

    var primaryText: Color {
        self == .light ? Color(red: 0.07, green: 0.09, blue: 0.15) : .white
    }

    var secondaryText: Color {
        self == .light ? Color(red: 0.35, green: 0.38, blue: 0.45) : .white.opacity(0.78)
    }

    var ipaColor: Color {
        switch self {
        case .midnight: return Color(red: 1.0, green: 0.84, blue: 0.04)
        case .ocean: return Color(red: 0.39, green: 0.82, blue: 1.0)
        case .forest: return Color(red: 1.0, green: 0.88, blue: 0.40)
        case .plum: return Color(red: 1.0, green: 0.62, blue: 0.95)
        case .light: return Color(red: 0.85, green: 0.47, blue: 0.02)
        }
    }

    var meaningColor: Color {
        switch self {
        case .midnight, .ocean: return Color(red: 0.19, green: 0.82, blue: 0.35)
        case .forest: return Color(red: 0.29, green: 0.87, blue: 0.50)
        case .plum: return Color(red: 1.0, green: 0.82, blue: 0.40)
        case .light: return Color(red: 0.08, green: 0.50, blue: 0.24)
        }
    }

    var buttonBg: Color {
        self == .light ? Color.black.opacity(0.08) : Color.white.opacity(0.15)
    }

    var colorScheme: ColorScheme {
        self == .light ? .light : .dark
    }
}

final class WordStore {
    static let shared = WordStore()
    static let appGroupID = "group.com.tuvung1000.shared"

    private let currentIndexKey = "currentWordIndex"
    private let learnedIDsKey = "learnedWordIDs"
    private let speechRateKey = "speechRate"
    private let customWordsKey = "customWordsData"
    private let autoSpeakKey = "autoSpeakOnNext"
    private let widgetUnlearnedKey = "widgetUnlearnedOnly"
    private let refreshMinutesKey = "refreshMinutes"
    private let themeKey = "selectedAppTheme"

    private var defaults: UserDefaults {
        UserDefaults(suiteName: Self.appGroupID) ?? .standard
    }

    private lazy var builtInWords: [WordItem] = {
        guard let url = Bundle.main.url(forResource: "words", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode([WordItem].self, from: data) else {
            return [
                WordItem(id: 1, word: "Confirm", ipa: "/kənˈfɜːrm/", vi: "Xác nhận", ex: "Please confirm the order.")
            ]
        }
        return decoded
    }()

    var customWords: [WordItem] {
        get {
            guard let data = defaults.data(forKey: customWordsKey),
                  let decoded = try? JSONDecoder().decode([WordItem].self, from: data) else {
                return []
            }
            return decoded
        }
        set {
            if let data = try? JSONEncoder().encode(newValue) {
                defaults.set(data, forKey: customWordsKey)
            }
        }
    }

    var allWords: [WordItem] {
        builtInWords + customWords
    }

    var selectedTheme: AppTheme {
        get {
            let raw = defaults.string(forKey: themeKey) ?? AppTheme.midnight.rawValue
            return AppTheme(rawValue: raw) ?? .midnight
        }
        set {
            defaults.set(newValue.rawValue, forKey: themeKey)
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    var currentIndex: Int {
        get {
            let idx = defaults.integer(forKey: currentIndexKey)
            return (0..<allWords.count).contains(idx) ? idx : 0
        }
        set {
            defaults.set(newValue, forKey: currentIndexKey)
        }
    }

    var currentWord: WordItem {
        let list = allWords
        guard !list.isEmpty else {
            return WordItem(id: 1, word: "Hello", ipa: "/həˈloʊ/", vi: "Xin chào", ex: "Hello!")
        }
        let idx = (0..<list.count).contains(currentIndex) ? currentIndex : 0
        return list[idx]
    }

    var speechRate: Float {
        get {
            let saved = defaults.float(forKey: speechRateKey)
            return saved > 0 ? saved : 0.38
        }
        set {
            defaults.set(newValue, forKey: speechRateKey)
        }
    }

    var autoSpeakOnNext: Bool {
        get {
            defaults.object(forKey: autoSpeakKey) == nil ? true : defaults.bool(forKey: autoSpeakKey)
        }
        set {
            defaults.set(newValue, forKey: autoSpeakKey)
        }
    }

    var widgetUnlearnedOnly: Bool {
        get {
            defaults.bool(forKey: widgetUnlearnedKey)
        }
        set {
            defaults.set(newValue, forKey: widgetUnlearnedKey)
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    var refreshMinutes: Int {
        get {
            let val = defaults.integer(forKey: refreshMinutesKey)
            return val > 0 ? val : 30
        }
        set {
            defaults.set(newValue, forKey: refreshMinutesKey)
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    var learnedIDs: Set<Int> {
        get {
            let arr = defaults.array(forKey: learnedIDsKey) as? [Int] ?? []
            return Set(arr)
        }
        set {
            defaults.set(Array(newValue), forKey: learnedIDsKey)
        }
    }

    @discardableResult
    func pickRandomNext(unlearnedOnly: Bool = false) -> WordItem {
        let list = allWords
        guard list.count > 1 else { return currentWord }
        let learned = learnedIDs
        var candidates = Array(0..<list.count)
        if unlearnedOnly {
            let unlearned = candidates.filter { !learned.contains(list[$0].id) }
            if !unlearned.isEmpty {
                candidates = unlearned
            }
        }
        var next = candidates.randomElement() ?? 0
        if candidates.count > 1 && next == currentIndex {
            let pos = candidates.firstIndex(of: currentIndex) ?? 0
            next = candidates[(pos + 1) % candidates.count]
        }
        currentIndex = next
        WidgetCenter.shared.reloadAllTimelines()
        return currentWord
    }

    func selectWord(id: Int) {
        if let idx = allWords.firstIndex(where: { $0.id == id }) {
            currentIndex = idx
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    func toggleLearned(id: Int) {
        var set = learnedIDs
        if set.contains(id) {
            set.remove(id)
        } else {
            set.insert(id)
        }
        learnedIDs = set
    }

    func resetLearned() {
        learnedIDs = []
    }

    func addCustomWord(word: String, ipa: String, vi: String, ex: String) {
        let w = word.trimmingCharacters(in: .whitespacesAndNewlines)
        let v = vi.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !w.isEmpty, !v.isEmpty else { return }
        var current = customWords
        let nextID = max(1000, (allWords.map(\.id).max() ?? 1000)) + 1
        let item = WordItem(
            id: nextID,
            word: w,
            ipa: ipa.trimmingCharacters(in: .whitespacesAndNewlines),
            vi: v,
            ex: ex.trimmingCharacters(in: .whitespacesAndNewlines),
            isCustom: true
        )
        current.append(item)
        customWords = current
        WidgetCenter.shared.reloadAllTimelines()
    }

    @discardableResult
    func importBulk(text: String) -> Int {
        let lines = text.components(separatedBy: .newlines)
        var current = customWords
        var nextID = max(1000, (allWords.map(\.id).max() ?? 1000)) + 1
        var added = 0
        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty { continue }
            let parts = trimmed.components(separatedBy: "|").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            if parts.count >= 2 && !parts[0].isEmpty && !parts[1].isEmpty {
                let word = parts[0]
                let ipa = parts.count >= 3 ? parts[1] : ""
                let vi = parts.count >= 3 ? parts[2] : parts[1]
                let ex = parts.count >= 4 ? parts[3] : ""
                current.append(WordItem(id: nextID, word: word, ipa: ipa, vi: vi, ex: ex, isCustom: true))
                nextID += 1
                added += 1
            }
        }
        if added > 0 {
            customWords = current
            WidgetCenter.shared.reloadAllTimelines()
        }
        return added
    }

    func removeCustomWord(id: Int) {
        var current = customWords
        current.removeAll { $0.id == id }
        customWords = current
        if currentIndex >= allWords.count {
            currentIndex = 0
        }
        WidgetCenter.shared.reloadAllTimelines()
    }
}
