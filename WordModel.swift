import Foundation
import WidgetKit

struct WordItem: Codable, Identifiable, Hashable {
    let id: Int
    let word: String
    let ipa: String
    let vi: String
    let ex: String
}

final class WordStore {
    static let shared = WordStore()
    // Đổi thành App Group ID của bạn trong Xcode (Signing & Capabilities -> App Groups)
    static let appGroupID = "group.com.tuvung1000.shared"

    private let currentIndexKey = "currentWordIndex"
    private let learnedIDsKey = "learnedWordIDs"
    private let speechRateKey = "speechRate"

    private var defaults: UserDefaults {
        UserDefaults(suiteName: Self.appGroupID) ?? .standard
    }

    lazy var allWords: [WordItem] = {
        guard let url = Bundle.main.url(forResource: "words", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode([WordItem].self, from: data) else {
            return [
                WordItem(id: 1, word: "Confirm", ipa: "/kənˈfɜːrm/", vi: "Xác nhận", ex: "Please confirm the order.")
            ]
        }
        return decoded
    }()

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
        allWords[currentIndex]
    }

    var speechRate: Float {
        get {
            let saved = defaults.float(forKey: speechRateKey)
            return saved > 0 ? saved : 0.38 // Mặc định đọc chậm rõ ràng
        }
        set {
            defaults.set(newValue, forKey: speechRateKey)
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
    func pickRandomNext() -> WordItem {
        guard allWords.count > 1 else { return currentWord }
        var next = Int.random(in: 0..<allWords.count)
        if next == currentIndex {
            next = (currentIndex + 1) % allWords.count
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
}
