import Foundation
import SwiftUI
import WidgetKit
import Security
import UniformTypeIdentifiers

enum LexiNoteTheme: String, CaseIterable, Codable {
    case paper = "paper"
    case matcha = "matcha"
    case midnight = "midnight"
    case ocean = "ocean"

    var title: String {
        switch self {
        case .paper: return "☀️ Giấy Ấm"
        case .matcha: return "🌿 Matcha"
        case .midnight: return "🌙 Midnight"
        case .ocean: return "🌊 Deep Ocean"
        }
    }

    var colorScheme: ColorScheme {
        switch self {
        case .paper, .matcha: return .light
        case .midnight, .ocean: return .dark
        }
    }

    var palette: ThemePalette {
        switch self {
        case .paper:
            return ThemePalette(
                bg: Color(red: 0.965, green: 0.945, blue: 0.914),
                card: Color.white,
                cardSub: Color(red: 0.937, green: 0.910, blue: 0.863),
                ink: Color(red: 0.122, green: 0.114, blue: 0.102),
                muted: Color(red: 0.431, green: 0.416, blue: 0.388),
                border: Color(red: 0.894, green: 0.867, blue: 0.820),
                accent: Color(red: 0.784, green: 0.353, blue: 0.090),
                green: Color(red: 0.122, green: 0.478, blue: 0.298),
                blue: Color(red: 0.133, green: 0.353, blue: 0.651)
            )
        case .matcha:
            return ThemePalette(
                bg: Color(red: 0.945, green: 0.961, blue: 0.949),
                card: Color.white,
                cardSub: Color(red: 0.898, green: 0.925, blue: 0.906),
                ink: Color(red: 0.090, green: 0.137, blue: 0.110),
                muted: Color(red: 0.357, green: 0.420, blue: 0.384),
                border: Color(red: 0.843, green: 0.886, blue: 0.855),
                accent: Color(red: 0.122, green: 0.431, blue: 0.290),
                green: Color(red: 0.122, green: 0.431, blue: 0.290),
                blue: Color(red: 0.133, green: 0.353, blue: 0.651)
            )
        case .midnight:
            return ThemePalette(
                bg: Color(red: 0.067, green: 0.075, blue: 0.082),
                card: Color(red: 0.110, green: 0.122, blue: 0.141),
                cardSub: Color(red: 0.149, green: 0.165, blue: 0.192),
                ink: Color(red: 0.953, green: 0.945, blue: 0.929),
                muted: Color(red: 0.620, green: 0.639, blue: 0.682),
                border: Color(red: 0.184, green: 0.204, blue: 0.239),
                accent: Color(red: 0.941, green: 0.490, blue: 0.227),
                green: Color(red: 0.290, green: 0.871, blue: 0.502),
                blue: Color(red: 0.376, green: 0.647, blue: 0.980)
            )
        case .ocean:
            return ThemePalette(
                bg: Color(red: 0.043, green: 0.075, blue: 0.125),
                card: Color(red: 0.075, green: 0.118, blue: 0.188),
                cardSub: Color(red: 0.110, green: 0.169, blue: 0.259),
                ink: Color(red: 0.933, green: 0.957, blue: 1.000),
                muted: Color(red: 0.576, green: 0.659, blue: 0.780),
                border: Color(red: 0.141, green: 0.212, blue: 0.322),
                accent: Color(red: 0.220, green: 0.741, blue: 0.973),
                green: Color(red: 0.204, green: 0.827, blue: 0.600),
                blue: Color(red: 0.220, green: 0.741, blue: 0.973)
            )
        }
    }
}

struct ThemePalette {
    let bg: Color
    let card: Color
    let cardSub: Color
    let ink: Color
    let muted: Color
    let border: Color
    let accent: Color
    let green: Color
    let blue: Color
}

enum AutoBackupFrequency: String, CaseIterable, Codable {
    case everyChange = "everyChange"
    case daily = "daily"

    var title: String {
        switch self {
        case .everyChange: return "Mỗi lần học xong"
        case .daily: return "Mỗi ngày 1 lần"
        }
    }
}


enum WordPOSCatalog {
    static let nounIDs: Set<Int> = [9, 10, 11, 12, 26, 27, 28, 29, 30, 31, 32, 33, 34, 35, 36, 37, 38, 39, 40, 41, 42, 43, 44, 45, 46, 47, 48, 49, 50, 51, 52, 53, 54, 55, 56, 57, 58, 59, 60, 61, 62, 63, 64, 65, 66, 67, 68, 69, 70, 71, 72, 92, 107, 141, 142, 143, 144, 145, 146, 147, 148, 149, 150, 151, 154, 161, 162, 218, 219, 220, 221, 222, 223, 224, 225, 226, 227, 228, 232, 233, 234, 237, 238, 240, 241, 242, 243, 244, 245, 246, 247, 248, 249, 250, 251, 252, 254, 255, 256, 257, 258, 259, 260, 261, 262, 263, 264, 266, 267, 271, 272, 274, 275, 276, 277, 278, 279, 280, 281, 282, 283, 284, 285, 286, 287, 288, 289, 290, 291, 292, 293, 294, 295, 296, 297, 298, 299, 300, 301, 302, 303, 304, 305, 306, 307, 308, 309, 310, 311, 312, 313, 314, 315, 326, 329, 343, 345, 346, 347, 358, 359, 362, 363, 364, 365, 367, 369, 370, 371, 372, 373, 374, 375, 376, 377, 379, 380, 381, 382, 383, 384, 385, 386, 387, 390, 391, 393, 394, 395, 396, 397, 400, 401, 402, 404, 405, 406, 407, 408, 409, 410, 411, 412, 413, 414, 415, 416, 417, 419, 421, 422, 423, 424, 425, 426, 427, 428, 429, 430, 431, 432, 434, 435, 439, 441, 442, 443, 444, 445, 446, 447, 448, 449, 451, 452, 453, 454, 455, 456, 457, 458, 459, 460, 461, 462, 463, 464, 465, 466, 467, 468, 469, 474, 475, 476, 477, 478, 479, 480, 481, 484, 489, 493, 494, 495, 496, 497, 498, 499, 500, 503, 504, 505, 506, 507, 508, 509, 510, 511, 512, 513, 514, 515, 516, 517, 518, 519, 520, 521, 522, 523, 524, 525, 527, 529, 530, 531, 532, 533, 534, 535, 536, 537, 538, 539, 540, 541, 542, 545, 548, 549, 552, 553, 554, 555, 556, 557, 558, 559, 563, 564, 565, 566, 567, 568, 569, 570, 573, 574, 575, 576, 578, 581, 583, 586, 587, 591, 592, 593, 594, 595, 596, 597, 598, 599, 600, 601, 602, 603, 604, 605, 606, 607, 608, 610, 611, 626, 627, 628, 629, 630, 631, 632, 634, 635, 636, 638, 639, 645, 647, 648, 649, 650, 651, 652, 653, 654, 655, 656, 657, 658, 659, 660, 661, 662, 663, 664, 665, 666, 667, 668, 669, 670, 671, 672, 673, 674, 675, 676, 677, 678, 679, 681, 682, 683, 684, 686, 690, 691, 693, 694, 695, 696, 697, 698, 699, 700, 701, 702, 703, 704, 706, 711, 712, 713, 714, 715, 716, 722, 724, 726, 727, 728, 744, 749, 755, 760, 762, 776, 783, 800, 815, 816, 819, 822, 824, 826, 829, 832, 835, 838, 847, 849, 857, 858, 863, 873, 874, 887, 888, 889, 893, 894, 914, 922, 923, 947, 949, 952, 953, 954, 955, 956, 957, 958, 959, 960, 961, 962, 963, 964, 965, 966, 967, 968, 969, 970, 971, 972, 973, 974, 975, 976, 977, 978, 979, 980, 981, 982, 983, 984, 988, 989, 990, 991, 992, 993, 994, 995, 996, 997, 998, 999, 1000]
    static let verbIDs: Set<Int> = [4, 6, 73, 74, 75, 76, 77, 78, 79, 80, 81, 82, 83, 84, 85, 86, 87, 88, 89, 90, 91, 93, 94, 95, 96, 97, 98, 99, 100, 101, 102, 103, 104, 105, 106, 108, 109, 110, 111, 112, 113, 114, 115, 116, 117, 118, 119, 120, 121, 122, 123, 124, 125, 126, 127, 128, 129, 130, 131, 132, 133, 134, 135, 136, 137, 138, 139, 140, 203, 236, 239, 253, 265, 268, 269, 270, 273, 316, 317, 318, 319, 320, 321, 322, 323, 324, 325, 327, 328, 330, 331, 332, 333, 334, 335, 336, 337, 338, 339, 340, 341, 342, 344, 348, 349, 350, 351, 352, 353, 354, 355, 356, 357, 360, 361, 366, 378, 388, 392, 399, 403, 418, 420, 433, 436, 437, 438, 440, 450, 470, 471, 472, 473, 492, 501, 502, 526, 528, 543, 544, 546, 547, 550, 551, 560, 561, 562, 571, 572, 577, 579, 580, 584, 585, 588, 589, 590, 609, 615, 616, 622, 633, 637, 641, 643, 646, 680, 685, 688, 689, 692, 705, 707, 708, 709, 719, 729, 730, 731, 732, 733, 734, 735, 736, 737, 738, 739, 740, 741, 742, 743, 745, 746, 747, 748, 750, 751, 752, 753, 754, 756, 757, 758, 759, 761, 763, 764, 765, 766, 767, 768, 769, 770, 771, 772, 773, 774, 775, 777, 778, 779, 780, 781, 782, 784, 785, 786, 787, 788, 789, 790, 791, 792, 793, 794, 795, 796, 797, 798, 799, 801, 802, 803, 804, 805, 806, 807, 808, 809, 810, 811, 812, 813, 814, 817, 818, 820, 821, 823, 825, 827, 828, 830, 831, 833, 834, 836, 837, 839, 840, 841, 842, 843, 844, 845, 846, 848, 850, 851, 852, 853, 854, 855, 856, 859, 860, 861, 862, 864, 865, 866, 867, 868, 869, 870, 871, 872, 875, 876, 877, 878, 879, 880, 881, 882, 883, 884, 885, 886, 890, 891, 892, 895, 896, 897, 898, 899, 900, 901, 902, 903, 904, 905, 906, 907, 908, 909, 910, 911, 912, 913, 939, 951, 985, 987]
    static let adjIDs: Set<Int> = [152, 153, 163, 164, 165, 166, 167, 168, 169, 171, 172, 173, 174, 175, 176, 177, 178, 179, 181, 182, 183, 184, 185, 186, 187, 188, 189, 190, 191, 192, 193, 194, 195, 196, 197, 198, 199, 200, 201, 202, 204, 205, 206, 207, 208, 209, 210, 211, 212, 213, 214, 215, 216, 217, 229, 230, 231, 235, 368, 389, 398, 482, 483, 485, 486, 487, 488, 490, 491, 582, 612, 613, 614, 617, 618, 619, 620, 621, 623, 624, 625, 640, 642, 644, 710, 717, 718, 720, 721, 723, 725, 986]
    static let advIDs: Set<Int> = [13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 156, 157, 158, 170, 180, 687, 918, 920, 921, 924, 925, 930, 940, 941, 942, 944, 945, 948, 950]
    static let prepIDs: Set<Int> = [155, 159, 160, 915, 916, 917, 919, 927, 929, 932, 933, 934, 935, 936, 937, 938, 943]
    static let conjIDs: Set<Int> = [926, 931, 946]
    static let pronIDs: Set<Int> = [928]
    static let interjIDs: Set<Int> = [1, 2, 3, 5, 7, 8]

    static func tag(for id: Int) -> String? {
        if verbIDs.contains(id) { return "Động từ" }
        if nounIDs.contains(id) { return "Danh từ" }
        if adjIDs.contains(id) { return "Tính từ" }
        if advIDs.contains(id) { return "Trạng từ" }
        if prepIDs.contains(id) { return "Giới từ" }
        if conjIDs.contains(id) { return "Liên từ" }
        if pronIDs.contains(id) { return "Đại từ" }
        if interjIDs.contains(id) { return "Thán từ" }
        return nil
    }
}

struct WordItem: Codable, Identifiable, Hashable {
    let id: Int
    let word: String
    let ipa: String
    let vi: String
    let ex: String
    var isCustom: Bool?
    var pos: String?
    var exVi: String?

    var grammarTag: String {
        if let pos, !pos.isEmpty { return pos }
        if let catalogTag = WordPOSCatalog.tag(for: id) { return catalogTag }
        let w = word.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        if w.contains(" ") { return "Cụm từ" }
        let preps: Set<String> = ["in", "on", "at", "for", "with", "by", "from", "to", "about", "under", "over", "between", "through", "during", "before", "after"]
        if preps.contains(w) { return "Giới từ" }
        let conjs: Set<String> = ["and", "but", "or", "so", "because", "although", "if", "when", "while", "unless", "however"]
        if conjs.contains(w) { return "Liên từ" }
        if w.hasSuffix("ly") && w.count > 4 { return "Trạng từ" }
        if w.hasSuffix("ful") || w.hasSuffix("less") || w.hasSuffix("able") || w.hasSuffix("ible") || w.hasSuffix("ous") || w.hasSuffix("ive") || w.hasSuffix("ic") {
            return "Tính từ"
        }
        if w.hasSuffix("tion") || w.hasSuffix("sion") || w.hasSuffix("ment") || w.hasSuffix("ness") || w.hasSuffix("ity") || w.hasSuffix("ship") || w.hasSuffix("ance") || w.hasSuffix("ence") {
            return "Danh từ"
        }
        return "Từ vựng"
    }

    var vietnamesePhonetic: String {
        VietnamesePhoneticHelper.transliterate(word: word, ipa: ipa)
    }

    var endingSoundTip: String? {
        let cleaned = ipa
            .replacingOccurrences(of: "/", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return nil }
        let suffixes: [(String, String)] = [
            ("tʃ", "Bật âm cuối /tʃ/ (chờ nhẹ)"),
            ("dʒ", "Âm cuối /dʒ/ (giờ rung)"),
            ("θ", "Thổi hơi âm cuối /θ/ (lưỡi giữa răng)"),
            ("ð", "Rung âm cuối /ð/ (lưỡi giữa răng)"),
            ("ʃ", "Xì nhẹ âm cuối /ʃ/ (sờ nặng)"),
            ("ŋ", "Ngân mũi âm cuối /ŋ/ (ng)"),
            ("t", "Bật nhẹ âm cuối /t/"),
            ("d", "Bật nhẹ âm cuối /d/"),
            ("k", "Bật nhẹ âm cuối /k/"),
            ("p", "Mím môi bật /p/"),
            ("b", "Mím môi bật /b/"),
            ("s", "Xì gió nhẹ âm cuối /s/"),
            ("z", "Rung nhẹ âm cuối /z/"),
            ("f", "Răng chạm môi dưới /f/"),
            ("v", "Răng chạm môi rung /v/"),
            ("l", "Cong đầu lưỡi lên vòm miệng /l/"),
            ("m", "Khép hai môi ở cuối /m/"),
            ("n", "Chạm đầu lưỡi lên lợi /n/")
        ]
        for (sym, tip) in suffixes {
            if cleaned.hasSuffix(sym) {
                return tip
            }
        }
        return nil
    }

    var mouthShapeTips: [String] {
        var tips: [String] = []
        if ipa.contains("ˈ") {
            tips.append("• Trọng âm (ˈ): Đọc mạnh và cao giọng hơn ở âm tiết ngay sau dấu ˈ.")
        }
        if ipa.contains("θ") {
            tips.append("• Âm /θ/: Đặt nhẹ đầu lưỡi giữa 2 hàm răng rồi thổi hơi (không rung).")
        }
        if ipa.contains("ð") {
            tips.append("• Âm /ð/: Đặt nhẹ đầu lưỡi giữa 2 hàm răng và rung cổ họng.")
        }
        if ipa.contains("ʃ") && !ipa.contains("tʃ") {
            tips.append("• Âm /ʃ/: Chu nhẹ môi như 'sờ' nặng, thổi hơi gió.")
        }
        if ipa.contains("tʃ") {
            tips.append("• Âm /tʃ/: Môi hơi chu, bật hơi mạnh giống 'ch' nặng.")
        }
        if ipa.contains("dʒ") {
            tips.append("• Âm /dʒ/: Chu môi bật âm 'ch' nhưng rung cổ họng.")
        }
        if ipa.contains("f") {
            tips.append("• Âm /f/: Răng trên chạm nhẹ môi dưới rồi thổi hơi.")
        }
        if ipa.contains("v") {
            tips.append("• Âm /v/: Răng trên chạm môi dưới và rung cổ họng.")
        }
        if ipa.contains("r") {
            tips.append("• Âm /r/: Chu nhẹ môi, cong đầu lưỡi vào trong (không chạm vòm miệng).")
        }
        if ipa.contains("ŋ") {
            tips.append("• Âm /ŋ/: Âm mũi 'ng', nâng cuống lưỡi ở cuối âm.")
        }
        if ipa.contains("æ") {
            tips.append("• Âm /æ/: Mở miệng rộng ngang như 'a' pha 'e'.")
        }
        if ipa.contains("iː") {
            tips.append("• Âm /iː/: Kéo nhẹ khóe miệng sang hai bên, đọc 'i' kéo dài.")
        }
        if ipa.contains("uː") {
            tips.append("• Âm /uː/: Chu tròn môi, đọc 'u' kéo dài.")
        }
        if tips.isEmpty {
            tips.append("• Đọc rõ âm đầu và bật nhẹ âm cuối để máy nhận diện chính xác hơn.")
        }
        return tips
    }
}

enum VietnamesePhoneticHelper {
    private static let overrides: [String: String] = [
        "hello": "hơ-LÔU",
        "goodbye": "gút-đ-BAI",
        "thank": "thanh-k",
        "thanks": "thanh-x",
        "please": "p-LI-z",
        "sorry": "XO-ri",
        "excuse": "ích-x-KIU-z",
        "people": "PI-pồ",
        "purple": "PƠ-pồ",
        "table": "TÂY-bồ",
        "cable": "KÂY-bồ",
        "apple": "ÁP-pồ",
        "sample": "XAM-pồ",
        "simple": "XIM-pồ",
        "double": "ĐẮP-bồ",
        "trouble": "TRẮP-bồ",
        "bottle": "BO-tồ",
        "little": "LI-tồ",
        "title": "TAI-tồ",
        "middle": "MI-đồ",
        "handle": "HEN-đồ",
        "bundle": "BĂN-đồ",
        "model": "MO-đồ",
        "label": "LÂY-bồ",
        "cancel": "KEN-xồ",
        "travel": "TRE-vồ",
        "level": "LE-vồ",
        "available": "ơ-VÂY-lơ-bồ",
        "comfortable": "CĂM-fơ-tơ-bồ",
        "reasonable": "RI-dơ-nơ-bồ",
        "customer": "CẮT-xtơ-mờ",
        "supplier": "xơ-PLAI-ờ",
        "accessory": "ắc-XE-xơ-ri",
        "accessories": "ắc-XE-xơ-ri-z",
        "warranty": "WO-rờn-ti",
        "water": "WO-tờ",
        "woman": "WU-mờn",
        "women": "WI-mìn",
        "work": "WỚC-k",
        "word": "WỚT-đ",
        "world": "WƠ-l-đ",
        "would": "wút-đ",
        "will": "wiu",
        "week": "wíc-k",
        "weight": "wây-t",
        "wait": "wây-t",
        "want": "won-t",
        "with": "wít-th",
        "where": "we-ờ",
        "when": "wen",
        "what": "wót-t",
        "why": "wai",
        "who": "hu",
        "question": "KUÉT-chờn",
        "quotation": "kuôu-TÂY-shờn",
        "quality": "KUO-lơ-ti",
        "quantity": "KUON-tơ-ti",
        "quick": "kuíc-k",
        "quickly": "KUÍC-k-li",
        "schedule": "XKE-duồ",
        "school": "x-KU-l",
        "screen": "x-K-RIN",
        "change": "chên-j",
        "charge": "cha-j",
        "check": "chéc-k",
        "choose": "chu-z",
        "english": "ING-g-lịch",
        "language": "LENG-guỵch",
        "yesterday": "IÉT-xtơ-đây",
        "tomorrow": "tơ-MO-rôu",
        "business": "BÍZ-nịt-x",
        "minute": "MI-nịt",
        "minutes": "MI-nịt-x",
        "hour": "AU-ờ",
        "money": "MĂ-ni",
        "morning": "MO-ning",
        "evening": "ÍV-ning",
        "night": "nai-t",
        "know": "nôu",
        "knowledge": "NO-lịch",
        "write": "rai-t",
        "right": "rai-t",
        "receipt": "ri-XÍT-t",
        "invoice": "IN-voi-x",
        "confirm": "cờn-FƠM",
        "delivery": "đì-LI-vơ-ri",
        "package": "PE-kịch",
        "discount": "ĐÍT-x-kao-t",
        "price": "p-RAI-x",
        "product": "PRO-đắc-t",
        "carry": "KE-ri"
    ]

    private enum IPAToken {
        case vowel(String)
        case consonant(String)
        case stress(Bool)
        case separator
    }

    static func transliterate(word: String, ipa: String) -> String {
        let lower = word.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        if lower.contains(" ") {
            let parts = lower.split(separator: " ").map { String($0) }
            let mapped = parts.map { overrides[$0] ?? $0 }
            return mapped.joined(separator: " ")
        }
        if let fixed = overrides[lower] {
            return fixed
        }
        let raw = ipa
            .replacingOccurrences(of: "/", with: "")
            .replacingOccurrences(of: "(", with: "")
            .replacingOccurrences(of: ")", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else { return lower }

        let tokens = tokenize(raw)
        let syllables = splitSyllables(tokens)
        let rendered = syllables.map { renderSyllable($0) }.filter { !$0.isEmpty }
        return rendered.isEmpty ? lower : rendered.joined(separator: "-")
    }

    private static let multiVowels = [
        "aɪə", "aʊə", "eɪ", "aɪ", "ɔɪ", "oʊ", "əʊ", "aʊ",
        "iː", "uː", "ɑː", "ɔː", "ɜː", "ɝ", "ɚ", "ɪə", "eə", "ʊə"
    ]
    private static let singleVowels: Set<Character> = ["i", "ɪ", "e", "ɛ", "æ", "ɑ", "ɒ", "ɔ", "ʊ", "u", "ʌ", "ə", "ɜ", "a", "o"]
    private static let multiConsonants = ["tʃ", "dʒ", "kw", "tr", "dr", "pl", "bl", "kl", "gl", "pr", "br", "kr", "gr", "fr", "fl", "sl", "sm", "sn", "sp", "st", "sk", "sw", "θr", "ʃr"]

    private static func tokenize(_ s: String) -> [IPAToken] {
        var tokens: [IPAToken] = []
        var i = s.startIndex
        while i < s.endIndex {
            let ch = s[i]
            if ch == "ˈ" {
                tokens.append(.stress(true))
                i = s.index(after: i)
                continue
            }
            if ch == "ˌ" {
                tokens.append(.stress(false))
                i = s.index(after: i)
                continue
            }
            if ch == "." || ch == "-" || ch == " " {
                tokens.append(.separator)
                i = s.index(after: i)
                continue
            }
            let rem = String(s[i...])
            var matched = false
            for mv in multiVowels where rem.hasPrefix(mv) {
                tokens.append(.vowel(mv))
                i = s.index(i, offsetBy: mv.count)
                matched = true
                break
            }
            if matched { continue }

            if singleVowels.contains(ch) {
                tokens.append(.vowel(String(ch)))
                i = s.index(after: i)
                continue
            }
            for mc in multiConsonants where rem.hasPrefix(mc) {
                tokens.append(.consonant(mc))
                i = s.index(i, offsetBy: mc.count)
                matched = true
                break
            }
            if matched { continue }

            tokens.append(.consonant(String(ch)))
            i = s.index(after: i)
        }
        return tokens
    }

    private struct Syllable {
        var stressed: Bool = false
        var onsets: [String] = []
        var vowel: String = ""
        var codas: [String] = []
    }

    private static func splitSyllables(_ tokens: [IPAToken]) -> [Syllable] {
        var result: [Syllable] = []
        var current = Syllable()
        var pendingStress = false
        var pendingConsonants: [String] = []

        func flushCurrent() {
            if !current.vowel.isEmpty || !current.onsets.isEmpty || !current.codas.isEmpty {
                result.append(current)
            }
            current = Syllable()
        }

        for tok in tokens {
            switch tok {
            case .stress(let primary):
                if !current.vowel.isEmpty {
                    current.codas.append(contentsOf: pendingConsonants)
                    pendingConsonants.removeAll()
                    flushCurrent()
                }
                pendingStress = primary
            case .separator:
                if !current.vowel.isEmpty {
                    current.codas.append(contentsOf: pendingConsonants)
                    pendingConsonants.removeAll()
                    flushCurrent()
                }
            case .consonant(let c):
                pendingConsonants.append(c)
            case .vowel(let v):
                if current.vowel.isEmpty {
                    current.stressed = pendingStress
                    pendingStress = false
                    current.onsets = pendingConsonants
                    pendingConsonants.removeAll()
                    current.vowel = v
                } else {
                    if pendingConsonants.count >= 2 {
                        let splitAt = pendingConsonants.count - 1
                        current.codas.append(contentsOf: pendingConsonants[0..<splitAt])
                        let nextOnset = Array(pendingConsonants[splitAt...])
                        pendingConsonants.removeAll()
                        flushCurrent()
                        current.stressed = pendingStress
                        pendingStress = false
                        current.onsets = nextOnset
                        current.vowel = v
                    } else {
                        let nextOnset = pendingConsonants
                        pendingConsonants.removeAll()
                        flushCurrent()
                        current.stressed = pendingStress
                        pendingStress = false
                        current.onsets = nextOnset
                        current.vowel = v
                    }
                }
            }
        }

        if !pendingConsonants.isEmpty {
            if current.vowel.isEmpty {
                current.onsets.append(contentsOf: pendingConsonants)
            } else {
                let last = pendingConsonants.last ?? ""
                if pendingConsonants.count >= 2 && last == "l" {
                    let prev = pendingConsonants[pendingConsonants.count - 2]
                    if ["p", "b", "t", "d", "k", "g", "f", "v", "z", "s"].contains(prev) {
                        current.codas.append(contentsOf: pendingConsonants.dropLast(2))
                        flushCurrent()
                        var syllabic = Syllable()
                        syllabic.onsets = [prev]
                        syllabic.vowel = "ə"
                        syllabic.codas = ["l"]
                        result.append(syllabic)
                        return result
                    }
                }
                current.codas.append(contentsOf: pendingConsonants)
            }
        }
        flushCurrent()
        return result
    }

    private static let onsetMap: [String: String] = [
        "p": "p", "b": "b", "t": "t", "d": "đ", "k": "c", "g": "g", "ɡ": "g",
        "f": "ph", "v": "v", "θ": "th", "ð": "đ", "s": "x", "z": "d",
        "ʃ": "s", "ʒ": "gi", "h": "h", "m": "m", "n": "n", "ŋ": "ng",
        "l": "l", "r": "r", "j": "d", "w": "w", "tʃ": "ch", "dʒ": "j",
        "kw": "qu", "tr": "tr", "dr": "đr", "pl": "pl", "bl": "bl",
        "kl": "cl", "gl": "gl", "pr": "pr", "br": "br", "kr": "cr",
        "gr": "gr", "fr": "phr", "fl": "phl", "sl": "xl", "sm": "xm",
        "sn": "xn", "sp": "xp", "st": "xt", "sk": "xk", "sw": "xw",
        "θr": "thr", "ʃr": "sr"
    ]

    private static let vowelMap: [String: String] = [
        "iː": "i", "i": "i", "ɪ": "i",
        "e": "e", "ɛ": "e", "æ": "e",
        "ɑː": "a", "ɑ": "a", "ʌ": "ă", "ə": "ơ",
        "ɜː": "ơ", "ɜ": "ơ", "ɝ": "ơ", "ɚ": "ơ",
        "ɔː": "o", "ɔ": "o", "ɒ": "o",
        "uː": "u", "u": "u", "ʊ": "u",
        "eɪ": "ây", "aɪ": "ai", "ɔɪ": "oi",
        "oʊ": "ôu", "əʊ": "ôu", "aʊ": "ao",
        "aɪə": "ai-ơ", "aʊə": "ao-ơ",
        "ɪə": "i-ơ", "eə": "e-ơ", "ʊə": "u-ơ"
    ]

    private static let codaMap: [String: String] = [
        "p": "p", "b": "b", "t": "t", "d": "đ", "k": "c", "g": "g", "ɡ": "g",
        "f": "f", "v": "v", "θ": "th", "ð": "đ", "s": "x", "z": "z",
        "ʃ": "s", "ʒ": "gi", "m": "m", "n": "n", "ŋ": "ng", "l": "ồ",
        "r": "r", "tʃ": "ch", "dʒ": "j"
    ]

    private static func renderSyllable(_ s: Syllable) -> String {
        let onsetStr = s.onsets.map { onsetMap[$0] ?? $0 }.joined()
        var vowelStr = vowelMap[s.vowel] ?? s.vowel
        if s.vowel == "ə" && s.codas == ["l"] {
            vowelStr = "ồ"
            let raw = onsetStr + vowelStr
            return s.stressed ? raw.uppercased() : raw
        }
        var codaParts: [String] = []
        for c in s.codas {
            if s.vowel == "ə" && c == "l" { continue }
            let mapped = codaMap[c] ?? c
            if codaParts.last != mapped {
                codaParts.append(mapped)
            }
        }
        let codaStr = codaParts.joined()
        let raw = onsetStr + vowelStr + codaStr
        return s.stressed ? raw.uppercased() : raw
    }
}

struct WordReviewState: Codable, Hashable {
    let wordID: Int
    var box: Int
    var easeFactor: Double
    var reps: Int
    var lapses: Int
    var lastReviewedAt: Date
    var nextReviewAt: Date

    static func initial(wordID: Int) -> WordReviewState {
        WordReviewState(
            wordID: wordID,
            box: 0,
            easeFactor: 2.5,
            reps: 0,
            lapses: 0,
            lastReviewedAt: Date(),
            nextReviewAt: Date()
        )
    }

    var statusLabel: String {
        switch box {
        case 0: return "Cần ôn ngay"
        case 1: return "Hộp 1 (12 giờ)"
        case 2: return "Hộp 2 (1 ngày)"
        case 3: return "Hộp 3 (3 ngày)"
        case 4: return "Hộp 4 (7 ngày)"
        default: return "Hộp 5 (14 ngày)"
        }
    }
}

struct LessonInfo: Identifiable, Hashable {
    let id: Int
    let title: String
    let subtitle: String
    let words: [WordItem]
}

enum LessonCatalog {
    private static let topicTitles: [(Range<Int>, String)] = [
        (0..<50, "Chào hỏi, Thời gian & Gia đình"),
        (50..<100, "Sinh hoạt & Hoạt động hằng ngày"),
        (100..<160, "Giao tiếp, Cảm xúc & Phương hướng"),
        (160..<240, "Mô tả, Tính chất & Trạng thái"),
        (240..<330, "Công việc, Văn phòng & Máy tính"),
        (330..<420, "Vật liệu, Màu sắc & Kích thước"),
        (420..<500, "Mua sắm, Giá cả & Thanh toán"),
        (500..<620, "Thu mua, Đơn hàng & Phụ kiện"),
        (620..<730, "Đàm phán, Hợp đồng & Báo giá"),
        (730..<1000, "Động từ giao tiếp & Xử lý tình huống")
    ]

    static func topicName(for startIndex: Int) -> String {
        for (range, name) in topicTitles {
            if range.contains(startIndex) { return name }
        }
        return "Từ vựng thực hành"
    }

    static func buildLessons(from allWords: [WordItem]) -> [LessonInfo] {
        let builtIn = allWords.filter { !($0.isCustom ?? false) }
        let custom = allWords.filter { $0.isCustom ?? false }
        var lessons: [LessonInfo] = []
        let pageSize = 10
        var idx = 0
        var lessonNum = 1
        while idx < builtIn.count {
            let end = min(idx + pageSize, builtIn.count)
            let chunk = Array(builtIn[idx..<end])
            let topic = topicName(for: idx)
            lessons.append(LessonInfo(
                id: lessonNum,
                title: "Bài \(lessonNum): \(topic)",
                subtitle: "Từ #\(chunk.first?.id ?? 0) – #\(chunk.last?.id ?? 0) (\(chunk.count) từ)",
                words: chunk
            ))
            idx = end
            lessonNum += 1
        }
        if !custom.isEmpty {
            lessons.append(LessonInfo(
                id: lessonNum,
                title: "Bài \(lessonNum): Từ tự thêm của bạn",
                subtitle: "\(custom.count) từ cá nhân",
                words: custom
            ))
        }
        return lessons
    }
}

struct PhraseItem: Identifiable, Hashable {
    let id: Int
    let category: String
    let en: String
    let ipa: String
    let phonetic: String
    let vi: String
    var alternatives: [String] = []
}

enum PhraseCatalog {
    static let all: [PhraseItem] = [
        PhraseItem(id: 1, category: "Chào hỏi", en: "Good morning, how are you today?", ipa: "/ɡʊd ˈmɔːrnɪŋ haʊ ɑːr juː təˈdeɪ/", phonetic: "gút MO-ning, hao a iu tơ-ĐÂY?", vi: "Chào buổi sáng, hôm nay bạn khỏe không?", alternatives: ["Good afternoon", "Good evening"]),
        PhraseItem(id: 2, category: "Chào hỏi", en: "I am doing great, thank you.", ipa: "/aɪ æm ˈduːɪŋ ɡreɪt θæŋk juː/", phonetic: "ai em ĐU-ing g-rây-t, thanh-k iu", vi: "Tôi rất ổn, cảm ơn bạn.", alternatives: ["I am fine", "Not bad"]),
        PhraseItem(id: 3, category: "Chào hỏi", en: "Nice to meet you.", ipa: "/naɪs tuː miːt juː/", phonetic: "nai-x tu mít-t iu", vi: "Rất vui được gặp bạn.", alternatives: ["Nice to see you again", "Glad to meet you"]),
        PhraseItem(id: 4, category: "Chào hỏi", en: "Excuse me, could you speak slowly?", ipa: "/ɪkˈskjuːz miː kʊd juː spiːk ˈsloʊli/", phonetic: "ích-x-KIU-z mi, cút iu x-píc X-LÔU-li?", vi: "Xin lỗi, bạn nói chậm một chút được không?", alternatives: ["speak a bit louder", "say that again"]),
        PhraseItem(id: 5, category: "Chào hỏi", en: "Sorry, I did not catch that.", ipa: "/ˈsɑːri aɪ dɪd nɑːt kætʃ ðæt/", phonetic: "XO-ri, ai đít not két-ch đát", vi: "Xin lỗi, tôi chưa nghe rõ câu đó.", alternatives: ["I don't understand", "Could you repeat?"]),
        PhraseItem(id: 6, category: "Chào hỏi", en: "See you tomorrow morning.", ipa: "/siː juː təˈmɑːroʊ ˈmɔːrnɪŋ/", phonetic: "xi iu tơ-MO-rôu MO-ning", vi: "Hẹn gặp bạn sáng mai nhé.", alternatives: ["next week", "this afternoon"]),
        PhraseItem(id: 7, category: "Chào hỏi", en: "Have a great weekend!", ipa: "/hæv ə ɡreɪt ˈwiːkend/", phonetic: "he-v ơ g-rây-t WÍC-ken-đ!", vi: "Chúc cuối tuần vui vẻ!", alternatives: ["Have a nice day", "Have a safe trip"]),

        PhraseItem(id: 8, category: "Gia đình & Hằng ngày", en: "I live with my family in Ho Chi Minh City.", ipa: "/aɪ lɪv wɪð maɪ ˈfæməli/", phonetic: "ai lív wít-th mai FE-mơ-li...", vi: "Tôi sống cùng gia đình ở TP. Hồ Chí Minh.", alternatives: ["with my parents", "with my wife and kids"]),
        PhraseItem(id: 9, category: "Gia đình & Hằng ngày", en: "What time do you wake up?", ipa: "/wɑːt taɪm duː juː weɪk ʌp/", phonetic: "wót tam đu iu wây-k ắp?", vi: "Mấy giờ bạn thức dậy?", alternatives: ["go to work", "have lunch"]),
        PhraseItem(id: 10, category: "Gia đình & Hằng ngày", en: "I usually go to work at eight.", ipa: "/aɪ ˈjuːʒuəli ɡoʊ tuː wɜːrk æt eɪt/", phonetic: "ai IU-ruờ-li gôu tu wớc-k ét ây-t", vi: "Tôi thường đi làm lúc 8 giờ.", alternatives: ["at seven thirty", "at nine"]),
        PhraseItem(id: 11, category: "Gia đình & Hằng ngày", en: "I am a bit tired today.", ipa: "/aɪ æm ə bɪt ˈtaɪərd təˈdeɪ/", phonetic: "ai em ơ bít TAI-ợt tơ-ĐÂY", vi: "Hôm nay tôi hơi mệt một chút.", alternatives: ["very busy", "really hungry"]),
        PhraseItem(id: 12, category: "Gia đình & Hằng ngày", en: "Let me check my schedule.", ipa: "/let miː tʃek maɪ ˈskedʒuːl/", phonetic: "lét mi chéc-k mai XKE-duồ", vi: "Để tôi kiểm tra lịch của mình đã.", alternatives: ["check my phone", "check my calendar"]),
        PhraseItem(id: 13, category: "Gia đình & Hằng ngày", en: "Call me when you get home.", ipa: "/kɔːl miː wen juː ɡet hoʊm/", phonetic: "col mi wen iu gét hôm", vi: "Về tới nhà thì gọi cho tôi nhé.", alternatives: ["Message me", "Text me"]),
        PhraseItem(id: 14, category: "Gia đình & Hằng ngày", en: "I need some rest tonight.", ipa: "/aɪ niːd sʌm rest təˈnaɪt/", phonetic: "ai nít-đ xăm rét-xt tơ-NAI-t", vi: "Tối nay tôi cần nghỉ ngơi một chút.", alternatives: ["some coffee", "some water"]),

        PhraseItem(id: 15, category: "Đồ ăn & Quán xá", en: "Can I see the menu, please?", ipa: "/kæn aɪ siː ðə ˈmenjuː pliːz/", phonetic: "ken ai xi đơ ME-niu, p-LI-z?", vi: "Cho tôi xem thực đơn được không?", alternatives: ["see the wine list", "have some water"]),
        PhraseItem(id: 16, category: "Đồ ăn & Quán xá", en: "I would like a cup of iced coffee.", ipa: "/aɪ wʊd laɪk ə kʌp ʌv aɪst ˈkɔːfi/", phonetic: "ai wút lai-k ơ cắp ợp ai-xt CO-phi", vi: "Tôi muốn gọi một ly cà phê đá.", alternatives: ["a bottle of water", "a hot tea"]),
        PhraseItem(id: 17, category: "Đồ ăn & Quán xá", en: "No sugar and less ice, please.", ipa: "/noʊ ˈʃʊɡər ænd les aɪs pliːz/", phonetic: "nôu SU-gờ en lét-x ai-x, p-LI-z", vi: "Không đường và ít đá giúp tôi nhé.", alternatives: ["less spicy", "no onion"]),
        PhraseItem(id: 18, category: "Đồ ăn & Quán xá", en: "This dish is very delicious.", ipa: "/ðɪs dɪʃ ɪz ˈveri dɪˈlɪʃəs/", phonetic: "đít đít-s iz VE-ri đì-LI-sợt-x", vi: "Món này rất ngon.", alternatives: ["too salty", "a little spicy"]),
        PhraseItem(id: 19, category: "Đồ ăn & Quán xá", en: "Could we have the bill, please?", ipa: "/kʊd wiː hæv ðə bɪl pliːz/", phonetic: "cút wi he-v đơ biu, p-LI-z?", vi: "Cho chúng tôi xin hóa đơn tính tiền nhé?", alternatives: ["pay by card", "pay in cash"]),
        PhraseItem(id: 20, category: "Đồ ăn & Quán xá", en: "Can I pay by credit card?", ipa: "/kæn aɪ peɪ baɪ ˈkredɪt kɑːrd/", phonetic: "ken ai pây bai K-RE-đít ca-đ?", vi: "Tôi thanh toán bằng thẻ tín dụng được không?", alternatives: ["by QR code", "by bank transfer"]),
        PhraseItem(id: 21, category: "Đồ ăn & Quán xá", en: "Keep the change, thank you.", ipa: "/kiːp ðə tʃeɪndʒ θæŋk juː/", phonetic: "kíp đơ chên-j, thanh-k iu", vi: "Không cần thối lại đâu, cảm ơn bạn.", alternatives: ["Everything was great"]),

        PhraseItem(id: 22, category: "Hỏi đường & Mua sắm", en: "How much does this one cost?", ipa: "/haʊ mʌtʃ dʌz ðɪs wʌn kɔːst/", phonetic: "hao mắt-ch đơ-z đít wăn cót-xt?", vi: "Cái này giá bao nhiêu tiền?", alternatives: ["How much is this?", "What is the price?"]),
        PhraseItem(id: 23, category: "Hỏi đường & Mua sắm", en: "Do you have a cheaper option?", ipa: "/duː juː hæv ə ˈtʃiːpər ˈɑːpʃən/", phonetic: "đu iu he-v ơ CHI-pờ OP-shờn?", vi: "Bạn có lựa chọn nào rẻ hơn không?", alternatives: ["a bigger size", "another color"]),
        PhraseItem(id: 24, category: "Hỏi đường & Mua sắm", en: "Can I try this on?", ipa: "/kæn aɪ traɪ ðɪs ɑːn/", phonetic: "ken ai trai đít on?", vi: "Tôi thử cái này được không?", alternatives: ["check this item", "open the box"]),
        PhraseItem(id: 25, category: "Hỏi đường & Mua sắm", en: "Where is the nearest restroom?", ipa: "/wer ɪz ðə ˈnɪrɪst ˈrestruːm/", phonetic: "we-ờ iz đơ NI-rịt-xt RÉT-x-trum?", vi: "Nhà vệ sinh gần nhất ở đâu vậy?", alternatives: ["the exit", "the elevator"]),
        PhraseItem(id: 26, category: "Hỏi đường & Mua sắm", en: "Go straight and turn left.", ipa: "/ɡoʊ streɪt ænd tɜːrn left/", phonetic: "gôu x-TRÂY-t en tơn lét-ft", vi: "Đi thẳng rồi rẽ trái.", alternatives: ["turn right", "cross the street"]),
        PhraseItem(id: 27, category: "Hỏi đường & Mua sắm", en: "I am just looking around, thanks.", ipa: "/aɪ æm dʒʌst ˈlʊkɪŋ əˈraʊnd θæŋks/", phonetic: "ai em dắt-xt LÚC-king ơ-RAO-đ, thanh-x", vi: "Tôi chỉ đang xem qua thôi, cảm ơn.", alternatives: ["I'll think about it"]),
        PhraseItem(id: 28, category: "Hỏi đường & Mua sắm", en: "Does it come with a warranty?", ipa: "/dʌz ɪt kʌm wɪð ə ˈwɔːrənti/", phonetic: "đơ-z ít căm wít-th ơ WO-rờn-ti?", vi: "Sản phẩm này có kèm bảo hành không?", alternatives: ["with a charger", "with a cable"]),

        PhraseItem(id: 29, category: "Công việc & Văn phòng", en: "Let us start the meeting now.", ipa: "/let ʌs stɑːrt ðə ˈmiːtɪŋ naʊ/", phonetic: "lét ơ-x x-TÁT đơ MI-ting nao", vi: "Chúng ta bắt đầu cuộc họp ngay bây giờ nhé.", alternatives: ["take a 5-minute break", "review the plan"]),
        PhraseItem(id: 30, category: "Công việc & Văn phòng", en: "Please send me the file by email.", ipa: "/pliːz send miː ðə faɪl baɪ ˈiːmeɪl/", phonetic: "p-LI-z xen-đ mi đơ phai-ồ bai I-mêu", vi: "Vui lòng gửi cho tôi tệp này qua email.", alternatives: ["send me the report", "send me the contract"]),
        PhraseItem(id: 31, category: "Công việc & Văn phòng", en: "I will check and update you soon.", ipa: "/aɪ wɪl tʃek ænd ʌpˈdeɪt juː suːn/", phonetic: "ai wiu chéc-k en ắp-ĐÂY-t iu xun", vi: "Tôi sẽ kiểm tra và báo lại bạn sớm.", alternatives: ["confirm with my team", "reply this afternoon"]),
        PhraseItem(id: 32, category: "Công việc & Văn phòng", en: "Could you explain that part again?", ipa: "/kʊd juː ɪkˈspleɪn ðæt pɑːrt əˈɡen/", phonetic: "cút iu ích-x-PLÊN đát pát ơ-GHEN?", vi: "Bạn giải thích lại phần đó giúp tôi được không?", alternatives: ["check the numbers", "share your screen"]),
        PhraseItem(id: 33, category: "Công việc & Văn phòng", en: "When is the deadline for this task?", ipa: "/wen ɪz ðə ˈdedlaɪn fɔːr ðɪs tæsk/", phonetic: "wen iz đơ ĐÉT-lai pho đít tát-xk?", vi: "Hạn chót cho đầu việc này là khi nào?", alternatives: ["for this order", "for this project"]),
        PhraseItem(id: 34, category: "Công việc & Văn phòng", en: "I agree with your suggestion.", ipa: "/aɪ əˈɡriː wɪð jʊr səɡˈdʒestʃən/", phonetic: "ai ơ-G-RI wít-th io xơ-JÉT-chờn", vi: "Tôi đồng ý với đề xuất của bạn.", alternatives: ["your plan", "your price"]),
        PhraseItem(id: 35, category: "Công việc & Văn phòng", en: "Thank you for your quick support.", ipa: "/θæŋk juː fɔːr jʊr kwɪk səˈpɔːrt/", phonetic: "thanh-k iu pho io kuíc-k xơ-PÓT", vi: "Cảm ơn sự hỗ trợ nhanh chóng của bạn.", alternatives: ["your hard work", "your patience"]),

        PhraseItem(id: 36, category: "Thu mua & NCC", en: "Please send us your latest quotation.", ipa: "/pliːz send ʌs jʊr ˈleɪtɪst kwoʊˈteɪʃən/", phonetic: "p-LI-z xen-đ ơ-x io LÂY-tịt-xt kuôu-TÂY-shờn", vi: "Vui lòng gửi cho chúng tôi bảng báo giá mới nhất.", alternatives: ["latest catalog", "price list"]),
        PhraseItem(id: 37, category: "Thu mua & NCC", en: "What is your minimum order quantity?", ipa: "/wɑːt ɪz jʊr ˈmɪnɪməm ˈɔːrdər ˈkwɑːntəti/", phonetic: "wót iz io MI-ni-mờm O-đờ KUON-tơ-ti?", vi: "Số lượng đặt hàng tối thiểu (MOQ) của bạn là bao nhiêu?", alternatives: ["production lead time", "payment term"]),
        PhraseItem(id: 38, category: "Thu mua & NCC", en: "Can you offer a better price for bulk orders?", ipa: "/kæn juː ˈɔːfər ə ˈbetər praɪs fɔːr bʌlk ˈɔːrdərz/", phonetic: "ken iu O-phơ ơ BE-tờ p-RAI-x pho bắc-k O-đờ-z?", vi: "Bạn có thể báo giá tốt hơn cho đơn số lượng lớn không?", alternatives: ["for long-term orders", "for 1,000 units"]),
        PhraseItem(id: 39, category: "Thu mua & NCC", en: "We need two samples before mass production.", ipa: "/wiː niːd tuː ˈsæmpəlz bɪˈfɔːr mæs prəˈdʌkʃən/", phonetic: "wi nít-đ tu XAM-pồ-z bì-PHO mét-x prơ-ĐẮC-shờn", vi: "Chúng tôi cần 2 mẫu trước khi sản xuất hàng loạt.", alternatives: ["before placing an order", "for quality check"]),
        PhraseItem(id: 40, category: "Thu mua & NCC", en: "How long is the delivery lead time?", ipa: "/haʊ lɔːŋ ɪz ðə dɪˈlɪvəri liːd taɪm/", phonetic: "hao long iz đơ đì-LI-vơ-ri lít-đ tam?", vi: "Thời gian giao hàng mất bao lâu?", alternatives: ["shipping time", "warranty period"]),
        PhraseItem(id: 41, category: "Thu mua & NCC", en: "Please confirm the delivery date.", ipa: "/pliːz kənˈfɜːrm ðə dɪˈlɪvəri deɪt/", phonetic: "p-LI-z cờn-FƠM đơ đì-LI-vơ-ri đây-t", vi: "Vui lòng xác nhận ngày giao hàng.", alternatives: ["the tracking number", "the packing list"]),
        PhraseItem(id: 42, category: "Thu mua & NCC", en: "This batch has some defective items.", ipa: "/ðɪs bætʃ hæz sʌm dɪˈfektɪv ˈaɪtəmz/", phonetic: "đít bét-ch he-z xăm đì-PHÉC-tiv AI-tờm-z", vi: "Lô hàng này có một vài sản phẩm bị lỗi.", alternatives: ["missing accessories", "damaged boxes"]),
        PhraseItem(id: 43, category: "Thu mua & NCC", en: "Is this phone case shockproof and magnetic?", ipa: "/ɪz ðɪs foʊn keɪs ˈʃɑːkpruːf ænd mæɡˈnetɪk/", phonetic: "iz đít phôun kây-x SÓC-p-rúp en meg-NE-tíc?", vi: "Ốp điện thoại này có chống sốc và hít nam châm không?", alternatives: ["scratch-resistant", "waterproof"]),
        PhraseItem(id: 44, category: "Thu mua & NCC", en: "We will place the purchase order this week.", ipa: "/wiː wɪl pleɪs ðə ˈpɜːrtʃəs ˈɔːrdər ðɪs wiːk/", phonetic: "wi wiu p-LÂY-x đơ PƠ-chợt-x O-đờ đít wíc-k", vi: "Chúng tôi sẽ lên đơn đặt hàng trong tuần này.", alternatives: ["next Monday", "after sample approval"])
    ]
}

enum LearnerLevel: String, Codable, CaseIterable {
    case beginner = "beginner"
    case elementary = "elementary"
    case intermediate = "intermediate"
    case upper = "upper"
    case advanced = "advanced"

    var title: String {
        switch self {
        case .beginner: return "Người mới (A0 - Mất gốc)"
        case .elementary: return "Sơ cấp (A1)"
        case .intermediate: return "Trung cấp nhẹ (A2)"
        case .upper: return "Khá (B1)"
        case .advanced: return "Nâng cao (B2+)"
        }
    }

    var shortLabel: String {
        switch self {
        case .beginner: return "Mất gốc (A0)"
        case .elementary: return "Sơ cấp (A1)"
        case .intermediate: return "Trung cấp (A2)"
        case .upper: return "Khá (B1)"
        case .advanced: return "Nâng cao (B2+)"
        }
    }

    var teachingRule: String {
        switch self {
        case .beginner:
            return "Learner is A0 Beginner (mất gốc). Reply in 1 very short sentence (5-8 simple words), high-frequency vocabulary, clear Vietnamese explanations."
        case .elementary:
            return "Learner is A1 Elementary. Reply in 1-2 short sentences (6-10 words), focus on basic tenses (Present/Past) and gentle grammar fixes."
        case .intermediate:
            return "Learner is A2 Intermediate. Reply naturally in 1-2 sentences, explain word choice nuances briefly in Vietnamese."
        case .upper:
            return "Learner is B1 Upper-Intermediate. Increase English ratio, refine phrasing and natural idioms/collocations."
        case .advanced:
            return "Learner is B2+ Advanced. Speak naturally for business/negotiation, focus on subtle tone, fluency, and persuasion."
        }
    }
}

struct MistakeRecord: Codable, Identifiable, Hashable {
    let id: UUID
    var code: String? = nil
    var pattern: String
    var originalSample: String? = nil
    var correctedSample: String? = nil
    var category: String
    var source: String
    var count: Int
    var lastSeenAt: Date
    var resolvedCount: Int

    var isResolved: Bool { resolvedCount >= 3 }

    init(
        id: UUID = UUID(),
        code: String? = nil,
        pattern: String,
        originalSample: String? = nil,
        correctedSample: String? = nil,
        category: String = "Ngữ pháp",
        source: String = "Gia sư AI",
        count: Int = 1,
        lastSeenAt: Date = Date(),
        resolvedCount: Int = 0
    ) {
        self.id = id
        self.code = code
        self.pattern = pattern
        self.originalSample = originalSample
        self.correctedSample = correctedSample
        self.category = category
        self.source = source
        self.count = count
        self.lastSeenAt = lastSeenAt
        self.resolvedCount = resolvedCount
    }
}

struct CompanionNoteItem: Codable, Identifiable, Hashable {
    let id: UUID
    var text: String
    var source: String
    var createdAt: Date
    var confidence: Double

    init(
        id: UUID = UUID(),
        text: String,
        source: String = "Gia sư AI",
        createdAt: Date = Date(),
        confidence: Double = 0.85
    ) {
        self.id = id
        self.text = text
        self.source = source
        self.createdAt = createdAt
        self.confidence = confidence
    }
}

struct DailyActivityPoint: Codable, Identifiable, Hashable {
    var id: String { date }
    var date: String
    var vocabCount: Int
    var chatTurns: Int
    var micTurns: Int
    var grammarCount: Int
}

struct LearnerMemoryProfile: Codable {
    var manualLevel: LearnerLevel? = nil
    var lastAutoLevel: LearnerLevel? = nil
    var mistakes: [MistakeRecord] = []
    var masteredTopics: [String] = []
    var dailySpeakingTurns: Int = 0
    var dailySpeakingDate: String = ""
    var dailyMicTurns: Int? = nil
    var dailyGrammarTurns: Int? = nil
    var dailyGrammarDate: String? = nil
    var companionNotes: [String]? = nil
    var companionNoteItems: [CompanionNoteItem]? = nil
    var dailyHistory: [DailyActivityPoint]? = nil
}

struct DailyReportMetrics {
    let masteredCount: Int
    let totalWordsCount: Int
    let todayNewCount: Int
    let todayReviewCount: Int
    let dailyTarget: Int
    let streakCount: Int
    let dueSRSCount: Int
    let weakWords: [WordItem]
    let activeMistakes: [MistakeRecord]
    let chatTurnsToday: Int
    let micTurnsToday: Int
    let speakingTurnsToday: Int
    let level: LearnerLevel
    let isAutoLevel: Bool
    let recentHistory: [DailyActivityPoint]
}

struct LexiNoteBackup: Codable {
    var formatVersion: Int = 1
    var exportedAt: Date = Date()
    var masteredIDs: [Int]
    var wordReviews: [WordReviewState]
    var customWords: [WordItem]
    var streakCount: Int
    var lastStudyDateString: String
    var currentLessonIndex: Int
    var dailyNewCount: Int
    var dailyReviewCount: Int
    var dailyDateString: String
    var learnerProfile: LearnerMemoryProfile? = nil
}

struct BackupFileDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data

    init(data: Data = Data()) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

enum KeychainHelper {
    private static let service = "com.tuvung1000.app.secrets"

    @discardableResult
    static func save(key: String, value: String) -> Bool {
        let data = Data(value.utf8)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key
        ]
        SecItemDelete(query as CFDictionary)
        guard !value.isEmpty else { return true }
        var newItem = query
        newItem[kSecValueData as String] = data
        newItem[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        let status = SecItemAdd(newItem as CFDictionary, nil)
        return status == errSecSuccess
    }

    static func load(key: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess, let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }
}

struct SavedChatMessage: Codable, Identifiable {
    let id: UUID
    let isUser: Bool
    let text: String
    let viTranslation: String?
    let suggestion: String?
    let correctedEn: String?
    let naturalEn: String?
    var explainVi: String? = nil
    var saveWordEn: String? = nil
    var saveWordVi: String? = nil
}

struct DailyStudyPlan {
    let headline: String
    let vocabTask: String
    let grammarTask: String
    let speakingTask: String
    let notificationBody: String
    let aiContextPrompt: String
    let weakWords: [WordItem]
}

class WordStore: ObservableObject {
    static let appGroupID = "group.com.tuvung1000.shared"
    private let masteredKey = "mastered_word_ids_v1"
    private let customKey = "custom_words_v1"
    private let streakKey = "study_streak_v1"
    private let lastDateKey = "study_last_date_v1"
    private let reviewsKey = "word_reviews_srs_v1"
    private let lessonIndexKey = "current_lesson_index_v1"
    private let dailyNewKey = "daily_new_count_v1"
    private let dailyReviewKey = "daily_review_count_v1"
    private let dailyDateKey = "daily_progress_date_v1"
    private let apiKeyKeychainAccount = "gemini_api_key_v1"
    private let legacyApiKeyUserDefaultsKey = "gemini_api_key_v1"
    private let themeKey = "selected_theme_v1"
    private let autoBackupEnabledKey = "auto_backup_enabled_v1"
    private let autoBackupFreqKey = "auto_backup_freq_v1"
    private let aiMistakesKey = "ai_coach_mistakes_v1"
    private let aiChatKey = "ai_coach_messages_v1"
    private let aiGreetingDayKey = "ai_coach_last_greeting_day_v1"
    private let learnerProfileKey = "learner_memory_profile_v1"
    @Published var aiCoachMistakes: [String] = []
    @Published var savedAIChat: [SavedChatMessage] = []
    @Published var learnerProfile = LearnerMemoryProfile()
    private let lastAutoBackupKey = "last_auto_backup_date_v1"

    @Published var allWords: [WordItem] = []
    @Published var masteredIDs: Set<Int> = []
    @Published var currentWord: WordItem = WordItem(id: 1, word: "Hello", ipa: "/həˈloʊ/", vi: "Xin chào", ex: "Hello, how are you?", exVi: "Xin chào, bạn khỏe không?")
    @Published var streakCount: Int = 1
    @Published var wordReviews: [Int: WordReviewState] = [:]
    @Published var currentLessonIndex: Int = 0
    @Published var lessonWordCursor: Int = 0
    @Published var dailyNewCount: Int = 0
    @Published var dailyReviewCount: Int = 0
    @Published var selectedTheme: LexiNoteTheme = .paper {
        didSet { writeValue(selectedTheme.rawValue, forKey: themeKey); WidgetCenter.shared.reloadAllTimelines() }
    }
    @Published var autoBackupEnabled: Bool = true {
        didSet {
            writeValue(autoBackupEnabled, forKey: autoBackupEnabledKey)
            if autoBackupEnabled { performAutoBackupIfNeeded(force: true) }
        }
    }
    @Published var autoBackupFrequency: AutoBackupFrequency = .everyChange {
        didSet { writeValue(autoBackupFrequency.rawValue, forKey: autoBackupFreqKey) }
    }
    @Published var lastAutoBackupDate: Date? = nil
    @Published var isSyncingCloud: Bool = false
    @Published var cloudSyncStatus: String = ""
    @Published var cloudLastSyncDate: Date? = nil
    let dailyTarget: Int = 10

    private let supabaseURLKey = "lexinote_supabase_url_v1"
    private let supabaseAnonKeyAccount = "lexinote_supabase_anon_v1"
    private let cloudEmailKey = "lexinote_cloud_email_v1"
    private let cloudUserIDKey = "lexinote_cloud_uid_v1"
    private let cloudAccessTokenAccount = "lexinote_cloud_access_v1"
    private let cloudRefreshTokenAccount = "lexinote_cloud_refresh_v1"
    private let cloudLastSyncKey = "lexinote_cloud_last_sync_v1"

    var supabaseURL: String {
        get { (UserDefaults.standard.string(forKey: supabaseURLKey) ?? "").trimmingCharacters(in: .whitespacesAndNewlines) }
        set {
            let cleaned = newValue.trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            UserDefaults.standard.set(cleaned, forKey: supabaseURLKey)
            objectWillChange.send()
        }
    }

    var supabaseAnonKey: String {
        get { (KeychainHelper.load(key: supabaseAnonKeyAccount) ?? "").trimmingCharacters(in: .whitespacesAndNewlines) }
        set {
            KeychainHelper.save(key: supabaseAnonKeyAccount, value: newValue.trimmingCharacters(in: .whitespacesAndNewlines))
            objectWillChange.send()
        }
    }

    var cloudEmail: String {
        get { UserDefaults.standard.string(forKey: cloudEmailKey) ?? "" }
        set { UserDefaults.standard.set(newValue, forKey: cloudEmailKey); objectWillChange.send() }
    }

    var cloudUserID: String {
        get { UserDefaults.standard.string(forKey: cloudUserIDKey) ?? "" }
        set { UserDefaults.standard.set(newValue, forKey: cloudUserIDKey); objectWillChange.send() }
    }

    var isCloudSignedIn: Bool {
        !cloudUserID.isEmpty && !(KeychainHelper.load(key: cloudAccessTokenAccount) ?? "").isEmpty
    }

    var palette: ThemePalette { selectedTheme.palette }

    var geminiAPIKey: String {
        get {
            if let kc = KeychainHelper.load(key: apiKeyKeychainAccount), !kc.isEmpty {
                return kc
            }
            let legacy = UserDefaults.standard.string(forKey: legacyApiKeyUserDefaultsKey) ?? ""
            if !legacy.isEmpty {
                if KeychainHelper.save(key: apiKeyKeychainAccount, value: legacy) {
                    UserDefaults.standard.removeObject(forKey: legacyApiKeyUserDefaultsKey)
                }
            }
            return legacy
        }
        set {
            let trimmed = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
            KeychainHelper.save(key: apiKeyKeychainAccount, value: trimmed)
            UserDefaults.standard.removeObject(forKey: legacyApiKeyUserDefaultsKey)
            objectWillChange.send()
        }
    }

    private var groupDefaults: UserDefaults? {
        UserDefaults(suiteName: Self.appGroupID)
    }

    private func readValue<T>(forKey key: String) -> T? {
        if let v = groupDefaults?.object(forKey: key) as? T { return v }
        return UserDefaults.standard.object(forKey: key) as? T
    }

    private func writeValue(_ value: Any?, forKey key: String) {
        groupDefaults?.set(value, forKey: key)
        UserDefaults.standard.set(value, forKey: key)
    }

    init() {
        loadWords()
        loadProgress()
        refreshDailyCountersIfNeeded()
        if let firstLessonWord = lessons.first?.words.first {
            currentWord = firstLessonWord
        }
        if currentLessonIndex < lessons.count, let w = lessons[currentLessonIndex].words.first {
            currentWord = w
        }
        self.aiCoachMistakes = UserDefaults.standard.stringArray(forKey: aiMistakesKey) ?? []
        if let chatData = UserDefaults.standard.data(forKey: aiChatKey),
           let decodedChat = try? JSONDecoder().decode([SavedChatMessage].self, from: chatData) {
            self.savedAIChat = decodedChat
        }
        if let profileData = UserDefaults.standard.data(forKey: learnerProfileKey),
           var decodedProfile = try? JSONDecoder().decode(LearnerMemoryProfile.self, from: profileData) {
            let needsSave = Self.migrateLegacyProfile(&decodedProfile)
            self.learnerProfile = decodedProfile
            if needsSave { saveLearnerProfile() }
        }
        if self.learnerProfile.dailySpeakingDate != todayKey() {
            self.learnerProfile.dailySpeakingDate = todayKey()
            self.learnerProfile.dailySpeakingTurns = 0
        }
    }

    var lessons: [LessonInfo] {
        LessonCatalog.buildLessons(from: allWords)
    }

    var currentLesson: LessonInfo? {
        let list = lessons
        guard !list.isEmpty else { return nil }
        let safeIdx = min(max(0, currentLessonIndex), list.count - 1)
        return list[safeIdx]
    }

    var dueReviewWords: [WordItem] {
        let now = Date()
        return allWords.filter { word in
            if let state = wordReviews[word.id] {
                return state.box == 0 || state.nextReviewAt <= now
            }
            return false
        }.sorted { a, b in
            let ra = wordReviews[a.id]?.nextReviewAt ?? .distantPast
            let rb = wordReviews[b.id]?.nextReviewAt ?? .distantPast
            return ra < rb
        }
    }

    func reviewState(for wordID: Int) -> WordReviewState? {
        wordReviews[wordID]
    }

    func loadWords() {
        var base: [WordItem] = []
        if let url = Bundle.main.url(forResource: "words", withExtension: "json"),
           let data = try? Data(contentsOf: url),
           let decoded = try? JSONDecoder().decode([WordItem].self, from: data) {
            base = decoded
        }
        var custom: [WordItem] = []
        if let data: Data = readValue(forKey: customKey),
           let decoded = try? JSONDecoder().decode([WordItem].self, from: data) {
            custom = decoded
        }
        allWords = base + custom
    }

    func loadProgress() {
        if let arr: [Int] = readValue(forKey: masteredKey) {
            masteredIDs = Set(arr)
        }
        if let data: Data = readValue(forKey: reviewsKey),
           let decoded = try? JSONDecoder().decode([WordReviewState].self, from: data) {
            wordReviews = Dictionary(uniqueKeysWithValues: decoded.map { ($0.wordID, $0) })
        }
        if let idx: Int = readValue(forKey: lessonIndexKey) {
            currentLessonIndex = idx
        }
        let savedStreak: Int = readValue(forKey: streakKey) ?? 0
        streakCount = max(1, savedStreak)
        dailyNewCount = readValue(forKey: dailyNewKey) ?? 0
        dailyReviewCount = readValue(forKey: dailyReviewKey) ?? 0
        if let rawTheme: String = readValue(forKey: themeKey),
           let t = LexiNoteTheme(rawValue: rawTheme) {
            selectedTheme = t
        }
        if let ab: Bool = readValue(forKey: autoBackupEnabledKey) {
            autoBackupEnabled = ab
        }
        if let rawFreq: String = readValue(forKey: autoBackupFreqKey),
           let freq = AutoBackupFrequency(rawValue: rawFreq) {
            autoBackupFrequency = freq
        }
        if let ts: Double = readValue(forKey: lastAutoBackupKey) {
            lastAutoBackupDate = Date(timeIntervalSince1970: ts)
        }
        var addedMissingSRS = false
        for w in allWords where (w.isCustom ?? false) && wordReviews[w.id] == nil && !masteredIDs.contains(w.id) {
            wordReviews[w.id] = WordReviewState.initial(wordID: w.id)
            addedMissingSRS = true
        }
        if addedMissingSRS {
            saveReviews()
        }
    }

    private func todayKey() -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: Date())
    }

    private func refreshDailyCountersIfNeeded() {
        let today = todayKey()
        let savedDate: String = readValue(forKey: dailyDateKey) ?? ""
        if savedDate != today {
            dailyNewCount = 0
            dailyReviewCount = 0
            writeValue(0, forKey: dailyNewKey)
            writeValue(0, forKey: dailyReviewKey)
            writeValue(today, forKey: dailyDateKey)
        }
    }

    func touchStreak() {
        refreshDailyCountersIfNeeded()
        let today = todayKey()
        let last: String = readValue(forKey: lastDateKey) ?? ""
        if last != today {
            if let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: Date()) {
                let f = DateFormatter()
                f.dateFormat = "yyyy-MM-dd"
                if last == f.string(from: yesterday) {
                    streakCount += 1
                } else {
                    streakCount = 1
                }
            }
            writeValue(today, forKey: lastDateKey)
            writeValue(streakCount, forKey: streakKey)
        }
    }

    func recordReview(wordID: Int, remembered: Bool) {
        refreshDailyCountersIfNeeded()
        var state = wordReviews[wordID] ?? WordReviewState.initial(wordID: wordID)
        let wasReviewedBefore = wordReviews[wordID] != nil
        let now = Date()
        state.lastReviewedAt = now

        if remembered {
            state.reps += 1
            state.box = min(5, state.box + 1)
            state.easeFactor = min(2.8, state.easeFactor + 0.1)
            let intervalHours: Double
            switch state.box {
            case 1: intervalHours = 12
            case 2: intervalHours = 24
            case 3: intervalHours = 72
            case 4: intervalHours = 168
            default: intervalHours = 336
            }
            state.nextReviewAt = now.addingTimeInterval(intervalHours * 3600)
            masteredIDs.insert(wordID)
            if wasReviewedBefore {
                dailyReviewCount += 1
                writeValue(dailyReviewCount, forKey: dailyReviewKey)
            } else {
                dailyNewCount += 1
                writeValue(dailyNewCount, forKey: dailyNewKey)
            }
        } else {
            state.lapses += 1
            state.reps = 0
            state.box = 0
            state.easeFactor = max(1.3, state.easeFactor - 0.2)
            state.nextReviewAt = now
            masteredIDs.remove(wordID)
        }

        wordReviews[wordID] = state
        saveReviews()
        saveMastered()
        touchStreak()
        syncTodayHistory()
        saveLearnerProfile()
        performAutoBackupIfNeeded(force: false)
        WidgetCenter.shared.reloadAllTimelines()
    }

    func toggleMastered(_ id: Int) {
        let willMaster = !masteredIDs.contains(id)
        recordReview(wordID: id, remembered: willMaster)
    }

    func selectLesson(at index: Int) {
        let list = lessons
        guard !list.isEmpty else { return }
        let safeIdx = min(max(0, index), list.count - 1)
        currentLessonIndex = safeIdx
        lessonWordCursor = 0
        writeValue(safeIdx, forKey: lessonIndexKey)
        if let first = list[safeIdx].words.first {
            currentWord = first
        }
    }

    func nextWordInLesson() {
        guard let lesson = currentLesson, !lesson.words.isEmpty else {
            nextRandomWord()
            return
        }
        lessonWordCursor = (lessonWordCursor + 1) % lesson.words.count
        currentWord = lesson.words[lessonWordCursor]
    }

    func nextDueReviewWord() {
        let due = dueReviewWords
        if let next = due.first(where: { $0.id != currentWord.id }) ?? due.first {
            currentWord = next
        } else {
            nextRandomWord()
        }
    }

    func nextRandomWord() {
        guard !allWords.isEmpty else { return }
        let unmastered = allWords.filter { !masteredIDs.contains($0.id) }
        let pool = unmastered.isEmpty ? allWords : unmastered
        if let picked = pool.randomElement() {
            currentWord = picked
        }
    }

    func selectWord(id: Int) {
        if let found = allWords.first(where: { $0.id == id }) {
            currentWord = found
            for (lIdx, lesson) in lessons.enumerated() {
                if let wIdx = lesson.words.firstIndex(where: { $0.id == id }) {
                    currentLessonIndex = lIdx
                    lessonWordCursor = wIdx
                    writeValue(lIdx, forKey: lessonIndexKey)
                    break
                }
            }
        }
    }

    func wordExists(_ text: String) -> Bool {
        let key = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !key.isEmpty else { return false }
        return allWords.contains { $0.word.lowercased() == key }
    }

    func addCustomWord(word: String, ipa: String, vi: String, ex: String, pos: String, enrollInSRS: Bool = true) {
        let nextID = max(1001, (allWords.map(\.id).max() ?? 1000) + 1)
        let cleanIPA = ipa.trimmingCharacters(in: .whitespacesAndNewlines)
        let formattedIPA = cleanIPA.isEmpty ? "/.../" : (cleanIPA.hasPrefix("/") ? cleanIPA : "/\(cleanIPA)/")
        let item = WordItem(
            id: nextID,
            word: word.trimmingCharacters(in: .whitespacesAndNewlines),
            ipa: formattedIPA,
            vi: vi.trimmingCharacters(in: .whitespacesAndNewlines),
            ex: ex.trimmingCharacters(in: .whitespacesAndNewlines),
            isCustom: true,
            pos: pos
        )
        allWords.append(item)
        saveCustomWords()
        if enrollInSRS {
            wordReviews[item.id] = WordReviewState.initial(wordID: item.id)
            saveReviews()
        }
        currentWord = item
        performAutoBackupIfNeeded(force: false)
        WidgetCenter.shared.reloadAllTimelines()
    }

    func exportBackupData() -> Data? {
        let custom = allWords.filter { $0.isCustom ?? false }
        let backup = LexiNoteBackup(
            masteredIDs: Array(masteredIDs).sorted(),
            wordReviews: Array(wordReviews.values).sorted { $0.wordID < $1.wordID },
            customWords: custom,
            streakCount: streakCount,
            lastStudyDateString: readValue(forKey: lastDateKey) ?? todayKey(),
            currentLessonIndex: currentLessonIndex,
            dailyNewCount: dailyNewCount,
            dailyReviewCount: dailyReviewCount,
            dailyDateString: readValue(forKey: dailyDateKey) ?? todayKey(),
            learnerProfile: learnerProfile
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try? encoder.encode(backup)
    }

    func importBackupData(_ data: Data) -> Result<(mastered: Int, reviews: Int, custom: Int), Error> {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        do {
            let backup = try decoder.decode(LexiNoteBackup.self, from: data)
            guard backup.formatVersion >= 1 && backup.formatVersion <= 2 else {
                return .failure(NSError(
                    domain: "LexiNoteBackup",
                    code: 422,
                    userInfo: [NSLocalizedDescriptionKey: "Phiên bản file sao lưu (v\(backup.formatVersion)) không tương thích với bản app hiện tại."]
                ))
            }
            let builtIn = allWords.filter { !($0.isCustom ?? false) }
            let custom = backup.customWords.map { item -> WordItem in
                var copy = item
                copy.isCustom = true
                return copy
            }
            allWords = builtIn + custom
            saveCustomWords()

            masteredIDs = Set(backup.masteredIDs)
            saveMastered()

            wordReviews = Dictionary(uniqueKeysWithValues: backup.wordReviews.map { ($0.wordID, $0) })
            saveReviews()

            streakCount = max(1, backup.streakCount)
            writeValue(streakCount, forKey: streakKey)
            writeValue(backup.lastStudyDateString, forKey: lastDateKey)

            dailyNewCount = backup.dailyNewCount
            dailyReviewCount = backup.dailyReviewCount
            writeValue(dailyNewCount, forKey: dailyNewKey)
            writeValue(dailyReviewCount, forKey: dailyReviewKey)
            writeValue(backup.dailyDateString, forKey: dailyDateKey)
            refreshDailyCountersIfNeeded()

            if var restoredProfile = backup.learnerProfile {
                _ = Self.migrateLegacyProfile(&restoredProfile)
                learnerProfile = restoredProfile
                saveLearnerProfile()
            }
            selectLesson(at: backup.currentLessonIndex)
            WidgetCenter.shared.reloadAllTimelines()
            return .success((masteredIDs.count, wordReviews.count, custom.count))
        } catch {
            return .failure(error)
        }
    }


    func makeBackupSnapshot() -> LexiNoteBackup {
        let custom = allWords.filter { $0.isCustom ?? false }
        return LexiNoteBackup(
            masteredIDs: Array(masteredIDs).sorted(),
            wordReviews: Array(wordReviews.values).sorted { $0.wordID < $1.wordID },
            customWords: custom,
            streakCount: streakCount,
            lastStudyDateString: readValue(forKey: lastDateKey) ?? todayKey(),
            currentLessonIndex: currentLessonIndex,
            dailyNewCount: dailyNewCount,
            dailyReviewCount: dailyReviewCount,
            dailyDateString: readValue(forKey: dailyDateKey) ?? todayKey(),
            learnerProfile: learnerProfile
        )
    }

    func mergeBackupData(_ remote: LexiNoteBackup) {
        // 1. Custom words union by id
        var builtIn = allWords.filter { !($0.isCustom ?? false) }
        var customMap: [Int: WordItem] = [:]
        for w in allWords where (w.isCustom ?? false) { customMap[w.id] = w }
        for w in remote.customWords {
            var copy = w
            copy.isCustom = true
            customMap[w.id] = copy
        }
        let mergedCustom = customMap.values.sorted { $0.id < $1.id }
        allWords = builtIn + mergedCustom
        saveCustomWords()

        // 2. Word reviews: keep newer lastReviewedAt per wordID
        var mergedReviews = wordReviews
        for r in remote.wordReviews {
            if let local = mergedReviews[r.wordID] {
                if r.lastReviewedAt > local.lastReviewedAt {
                    mergedReviews[r.wordID] = r
                }
            } else {
                mergedReviews[r.wordID] = r
            }
        }
        wordReviews = mergedReviews
        saveReviews()

        // 3. Mastered IDs: union, respecting newer lapsed reviews
        var mergedMastered = masteredIDs.union(Set(remote.masteredIDs))
        for (wid, rev) in mergedReviews where rev.box == 0 && rev.lapses > 0 && rev.reps == 0 {
            mergedMastered.remove(wid)
        }
        masteredIDs = mergedMastered
        saveMastered()

        // 4. Streak & daily counts
        streakCount = max(streakCount, max(1, remote.streakCount))
        writeValue(streakCount, forKey: streakKey)
        let localDate = readValue(forKey: lastDateKey) ?? ""
        if remote.lastStudyDateString > localDate {
            writeValue(remote.lastStudyDateString, forKey: lastDateKey)
        }
        if remote.dailyDateString == todayKey() {
            dailyNewCount = max(dailyNewCount, remote.dailyNewCount)
            dailyReviewCount = max(dailyReviewCount, remote.dailyReviewCount)
            writeValue(dailyNewCount, forKey: dailyNewKey)
            writeValue(dailyReviewCount, forKey: dailyReviewKey)
        }

        // 5. Learner profile (mistakes, notes, dailyHistory)
        if var rProf = remote.learnerProfile {
            _ = Self.migrateLegacyProfile(&rProf)
            _ = Self.migrateLegacyProfile(&learnerProfile)

            var mistakeMap: [String: MistakeRecord] = [:]
            for m in learnerProfile.mistakes {
                let k = (m.code ?? m.pattern).lowercased()
                mistakeMap[k] = m
            }
            for rm in rProf.mistakes {
                let k = (rm.code ?? rm.pattern).lowercased()
                if let lm = mistakeMap[k] {
                    if rm.lastSeenAt > lm.lastSeenAt || rm.resolvedCount > lm.resolvedCount {
                        var combined = rm
                        combined.count = max(lm.count, rm.count)
                        combined.resolvedCount = max(lm.resolvedCount, rm.resolvedCount)
                        mistakeMap[k] = combined
                    }
                } else {
                    mistakeMap[k] = rm
                }
            }
            learnerProfile.mistakes = Array(mistakeMap.values.sorted { $0.lastSeenAt > $1.lastSeenAt }.prefix(20))

            var notes = allCompanionNoteItems()
            var seenNotes = Set(notes.map { $0.text.lowercased() })
            for rn in (rProf.companionNoteItems ?? []) {
                if !seenNotes.contains(rn.text.lowercased()) {
                    seenNotes.insert(rn.text.lowercased())
                    notes.append(rn)
                }
            }
            learnerProfile.companionNoteItems = Array(notes.prefix(12))
            learnerProfile.companionNotes = learnerProfile.companionNoteItems?.map(\.text)

            var histMap: [String: DailyActivityPoint] = [:]
            for h in (learnerProfile.dailyHistory ?? []) { histMap[h.date] = h }
            for rh in (rProf.dailyHistory ?? []) {
                if let lh = histMap[rh.date] {
                    histMap[rh.date] = DailyActivityPoint(
                        date: rh.date,
                        vocabCount: max(lh.vocabCount, rh.vocabCount),
                        chatTurns: max(lh.chatTurns, rh.chatTurns),
                        micTurns: max(lh.micTurns, rh.micTurns),
                        grammarCount: max(lh.grammarCount, rh.grammarCount)
                    )
                } else {
                    histMap[rh.date] = rh
                }
            }
            learnerProfile.dailyHistory = Array(histMap.values.sorted { $0.date < $1.date }.suffix(14))
            saveLearnerProfile()
        }

        WidgetCenter.shared.reloadAllTimelines()
    }

    func cloudSignUp(email: String, password: String) {
        cloudAuth(endpoint: "/auth/v1/signup", email: email, password: password, isSignUp: true)
    }

    func cloudSignIn(email: String, password: String) {
        cloudAuth(endpoint: "/auth/v1/token?grant_type=password", email: email, password: password, isSignUp: false)
    }

    func cloudSignOut() {
        KeychainHelper.save(key: cloudAccessTokenAccount, value: "")
        KeychainHelper.save(key: cloudRefreshTokenAccount, value: "")
        cloudUserID = ""
        cloudEmail = ""
        cloudSyncStatus = "Đã đăng xuất tài khoản Cloud."
        objectWillChange.send()
    }

    private func cloudAuth(endpoint: String, email: String, password: String, isSignUp: Bool) {
        let base = supabaseURL
        let anon = supabaseAnonKey
        let cleanEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !base.isEmpty, !anon.isEmpty else {
            cloudSyncStatus = "Vui lòng nhập Supabase URL và Anon Key trước."
            return
        }
        guard !cleanEmail.isEmpty, password.count >= 6 else {
            cloudSyncStatus = "Email không hợp lệ hoặc mật khẩu dưới 6 ký tự."
            return
        }
        guard let url = URL(string: base + endpoint) else {
            cloudSyncStatus = "Supabase URL không hợp lệ."
            return
        }
        isSyncingCloud = true
        cloudSyncStatus = isSignUp ? "Đang tạo tài khoản..." : "Đang đăng nhập..."

        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 18
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(anon, forHTTPHeaderField: "apikey")
        req.httpBody = try? JSONSerialization.data(withJSONObject: ["email": cleanEmail, "password": password])

        URLSession.shared.dataTask(with: req) { [weak self] data, resp, err in
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.isSyncingCloud = false
                let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
                guard err == nil, let data = data,
                      let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                    self.cloudSyncStatus = "Lỗi kết nối Cloud: \(err?.localizedDescription ?? "Không rõ")"
                    return
                }
                if !(200...299).contains(code) {
                    let msg = (obj["error_description"] as? String) ?? (obj["msg"] as? String) ?? (obj["message"] as? String) ?? "Mã \(code)"
                    self.cloudSyncStatus = "Thất bại: \(msg)"
                    return
                }
                if let access = obj["access_token"] as? String,
                   let user = obj["user"] as? [String: Any],
                   let uid = user["id"] as? String {
                    let refresh = obj["refresh_token"] as? String ?? ""
                    KeychainHelper.save(key: self.cloudAccessTokenAccount, value: access)
                    KeychainHelper.save(key: self.cloudRefreshTokenAccount, value: refresh)
                    self.cloudUserID = uid
                    self.cloudEmail = cleanEmail
                    self.cloudSyncStatus = "Đã đăng nhập! Đang đồng bộ..."
                    self.syncWithCloud()
                } else if isSignUp {
                    self.cloudSyncStatus = "Đã tạo tài khoản! Nếu Supabase bật xác nhận email, hãy kiểm tra hộp thư rồi bấm Đăng nhập."
                } else {
                    self.cloudSyncStatus = "Không nhận được phiên đăng nhập."
                }
            }
        }.resume()
    }

    func syncWithCloud(retriedRefresh: Bool = false) {
        let base = supabaseURL
        let anon = supabaseAnonKey
        let uid = cloudUserID
        guard !base.isEmpty, !anon.isEmpty, !uid.isEmpty,
              let token = KeychainHelper.load(key: cloudAccessTokenAccount), !token.isEmpty else {
            cloudSyncStatus = "Chưa đăng nhập tài khoản Cloud."
            return
        }
        guard let pullURL = URL(string: "\(base)/rest/v1/lexinote_backups?user_id=eq.\(uid)&select=payload,updated_at") else {
            cloudSyncStatus = "URL đồng bộ không hợp lệ."
            return
        }
        isSyncingCloud = true
        cloudSyncStatus = "Đang đồng bộ 2 chiều với Cloud..."

        var getReq = URLRequest(url: pullURL)
        getReq.httpMethod = "GET"
        getReq.timeoutInterval = 18
        getReq.setValue(anon, forHTTPHeaderField: "apikey")
        getReq.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

        URLSession.shared.dataTask(with: getReq) { [weak self] data, resp, err in
            DispatchQueue.main.async {
                guard let self = self else { return }
                let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
                if code == 401 && !retriedRefresh {
                    self.refreshCloudTokenAndRetrySync()
                    return
                }
                guard err == nil, (200...299).contains(code), let data = data else {
                    self.isSyncingCloud = false
                    self.cloudSyncStatus = "Lỗi tải Cloud (mã \(code))."
                    return
                }
                let decoder = JSONDecoder()
                decoder.dateDecodingStrategy = .iso8601
                if let rows = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]],
                   let first = rows.first,
                   let payloadObj = first["payload"],
                   let payloadData = try? JSONSerialization.data(withJSONObject: payloadObj),
                   let remoteBackup = try? decoder.decode(LexiNoteBackup.self, from: payloadData) {
                    self.mergeBackupData(remoteBackup)
                }
                self.pushMergedBackupToCloud(base: base, anon: anon, uid: uid, token: token)
            }
        }.resume()
    }

    private func refreshCloudTokenAndRetrySync() {
        let base = supabaseURL
        let anon = supabaseAnonKey
        guard let refresh = KeychainHelper.load(key: cloudRefreshTokenAccount), !refresh.isEmpty,
              let url = URL(string: "\(base)/auth/v1/token?grant_type=refresh_token") else {
            isSyncingCloud = false
            cloudSyncStatus = "Phiên đăng nhập hết hạn. Vui lòng đăng nhập lại."
            return
        }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(anon, forHTTPHeaderField: "apikey")
        req.httpBody = try? JSONSerialization.data(withJSONObject: ["refresh_token": refresh])
        URLSession.shared.dataTask(with: req) { [weak self] data, resp, _ in
            DispatchQueue.main.async {
                guard let self = self else { return }
                let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
                guard (200...299).contains(code), let data = data,
                      let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let newAccess = obj["access_token"] as? String else {
                    self.isSyncingCloud = false
                    self.cloudSyncStatus = "Phiên đăng nhập hết hạn. Vui lòng đăng nhập lại."
                    return
                }
                KeychainHelper.save(key: self.cloudAccessTokenAccount, value: newAccess)
                if let newRef = obj["refresh_token"] as? String {
                    KeychainHelper.save(key: self.cloudRefreshTokenAccount, value: newRef)
                }
                self.syncWithCloud(retriedRefresh: true)
            }
        }.resume()
    }

    private func pushMergedBackupToCloud(base: String, anon: String, uid: String, token: String) {
        guard let pushURL = URL(string: "\(base)/rest/v1/lexinote_backups?on_conflict=user_id") else {
            isSyncingCloud = false
            return
        }
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let snapData = try? encoder.encode(makeBackupSnapshot()),
              let snapObj = try? JSONSerialization.jsonObject(with: snapData) else {
            isSyncingCloud = false
            cloudSyncStatus = "Không thể đóng gói dữ liệu đồng bộ."
            return
        }
        let isoNow = ISO8601DateFormatter().string(from: Date())
        let row: [String: Any] = ["user_id": uid, "payload": snapObj, "updated_at": isoNow]

        var postReq = URLRequest(url: pushURL)
        postReq.httpMethod = "POST"
        postReq.timeoutInterval = 18
        postReq.setValue("application/json", forHTTPHeaderField: "Content-Type")
        postReq.setValue(anon, forHTTPHeaderField: "apikey")
        postReq.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        postReq.setValue("resolution=merge-duplicates", forHTTPHeaderField: "Prefer")
        postReq.httpBody = try? JSONSerialization.data(withJSONObject: row)

        URLSession.shared.dataTask(with: postReq) { [weak self] _, resp, err in
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.isSyncingCloud = false
                let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
                if err == nil && (200...299).contains(code) {
                    let now = Date()
                    self.cloudLastSyncDate = now
                    self.cloudSyncStatus = "Đồng bộ thành công lúc \(now.formatted(date: .omitted, time: .shortened))!"
                } else {
                    self.cloudSyncStatus = "Lưu Cloud thất bại (mã \(code))."
                }
            }
        }.resume()
    }

    var autoBackupFileURL: URL? {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first?
            .appendingPathComponent("LexiNote_AutoBackup.json")
    }

    var hasLocalAutoBackup: Bool {
        guard let url = autoBackupFileURL else { return false }
        return FileManager.default.fileExists(atPath: url.path)
    }

    func performAutoBackupIfNeeded(force: Bool) {
        guard autoBackupEnabled, let url = autoBackupFileURL else { return }
        if !force && autoBackupFrequency == .daily, let last = lastAutoBackupDate {
            if Calendar.current.isDateInToday(last) { return }
        }
        guard let data = exportBackupData() else { return }
        do {
            try data.write(to: url, options: .atomic)
            let now = Date()
            lastAutoBackupDate = now
            writeValue(now.timeIntervalSince1970, forKey: lastAutoBackupKey)
        } catch {
            // Ignore transient file write errors
        }
    }

    func restoreFromAutoBackup() -> Result<(mastered: Int, reviews: Int, custom: Int), Error> {
        guard let url = autoBackupFileURL,
              let data = try? Data(contentsOf: url) else {
            return .failure(NSError(domain: "LexiNote", code: 404, userInfo: [NSLocalizedDescriptionKey: "Chưa có file sao lưu tự động trên máy."]))
        }
        return importBackupData(data)
    }

    private func saveMastered() {
        writeValue(Array(masteredIDs), forKey: masteredKey)
    }

    private func saveReviews() {
        if let data = try? JSONEncoder().encode(Array(wordReviews.values)) {
            writeValue(data, forKey: reviewsKey)
        }
    }

    func weakWords(limit: Int = 5) -> [WordItem] {
        let weakStates = wordReviews.values
            .filter { $0.lapses > 0 }
            .sorted {
                if $0.lapses != $1.lapses { return $0.lapses > $1.lapses }
                return $0.nextReviewAt < $1.nextReviewAt
            }
        let byID = Dictionary(uniqueKeysWithValues: allWords.map { ($0.id, $0) })
        return weakStates.compactMap { byID[$0.wordID] }.prefix(limit).map { $0 }
    }

    private static func migrateLegacyProfile(_ profile: inout LearnerMemoryProfile) -> Bool {
        var changed = false
        for idx in profile.mistakes.indices {
            if (profile.mistakes[idx].code ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                profile.mistakes[idx].code = "legacy_\(profile.mistakes[idx].id.uuidString.prefix(8).lowercased())"
                changed = true
            }
        }
        if (profile.companionNoteItems?.isEmpty ?? true),
           let legacyNotes = profile.companionNotes, !legacyNotes.isEmpty {
            profile.companionNoteItems = legacyNotes.map {
                CompanionNoteItem(text: $0, source: "Ghi chú cũ", createdAt: Date(), confidence: 1.0)
            }
            changed = true
        }
        return changed
    }

    func saveLearnerProfile() {
        if learnerProfile.manualLevel == nil {
            learnerProfile.lastAutoLevel = effectiveLearnerLevel().level
        }
        if let data = try? JSONEncoder().encode(learnerProfile) {
            UserDefaults.standard.set(data, forKey: learnerProfileKey)
        }
    }

    func effectiveLearnerLevel() -> (level: LearnerLevel, isAuto: Bool) {
        if let manual = learnerProfile.manualLevel {
            return (manual, false)
        }
        let mastered = masteredIDs.count
        let totalReps = wordReviews.values.reduce(0) { $0 + $1.reps }
        let totalLapses = wordReviews.values.reduce(0) { $0 + $1.lapses }
        let accuracy = totalReps + totalLapses > 0 ? Double(totalReps) / Double(totalReps + totalLapses) : 0.0

        let activeMistakeWeight = prioritizedActiveMistakes(limit: 10).reduce(0) { $0 + min($1.count, 3) }
        let totalHistoryTurns = (learnerProfile.dailyHistory ?? []).reduce(0) { $0 + $1.chatTurns + $1.grammarCount }
        let hasPracticeSignal = (totalHistoryTurns + learnerProfile.dailySpeakingTurns + grammarTurnsToday() + learnerProfile.mistakes.count) >= 4

        var computed: LearnerLevel
        if !hasPracticeSignal {
            // Only vocabulary data: cap auto-level at B1 (intermediate)
            if mastered >= 220 && accuracy >= 0.72 {
                computed = .intermediate
            } else if mastered >= 60 {
                computed = .elementary
            } else {
                computed = .beginner
            }
        } else {
            if mastered >= 650 && accuracy >= 0.85 && activeMistakeWeight <= 6 {
                computed = .advanced
            } else if mastered >= 400 && accuracy >= 0.78 && activeMistakeWeight <= 10 {
                computed = .upper
            } else if mastered >= 200 && accuracy >= 0.70 && activeMistakeWeight <= 14 {
                computed = .intermediate
            } else if mastered >= 60 {
                computed = .elementary
            } else {
                computed = .beginner
            }
        }

        // Hysteresis buffer against sudden single-word oscillation
        if let prev = learnerProfile.lastAutoLevel, prev != computed {
            let order: [LearnerLevel] = [.beginner, .elementary, .intermediate, .upper, .advanced]
            if let prevIdx = order.firstIndex(of: prev), let compIdx = order.firstIndex(of: computed), compIdx < prevIdx {
                // Only demote if mastered dropped significantly or mistake weight spiked
                if activeMistakeWeight <= 8 && mastered >= (prevIdx * 150) {
                    computed = prev
                }
            }
        }
        return (computed, true)
    }

    func setManualLevel(_ level: LearnerLevel?) {
        learnerProfile.manualLevel = level
        saveLearnerProfile()
    }

    private func syncTodayHistory() {
        let today = todayKey()
        var history = learnerProfile.dailyHistory ?? []
        let chat = learnerProfile.dailySpeakingDate == today ? learnerProfile.dailySpeakingTurns : 0
        let mic = learnerProfile.dailySpeakingDate == today ? (learnerProfile.dailyMicTurns ?? 0) : 0
        let gram = grammarTurnsToday()
        let vocab = dailyNewCount + dailyReviewCount
        let point = DailyActivityPoint(date: today, vocabCount: vocab, chatTurns: chat, micTurns: mic, grammarCount: gram)
        if let idx = history.firstIndex(where: { $0.date == today }) {
            history[idx] = point
        } else {
            history.append(point)
        }
        if history.count > 14 {
            history = Array(history.suffix(14))
        }
        learnerProfile.dailyHistory = history
    }

    func incrementSpeakingTurns(usedMic: Bool = false) {
        let today = todayKey()
        if learnerProfile.dailySpeakingDate != today {
            learnerProfile.dailySpeakingDate = today
            learnerProfile.dailySpeakingTurns = 0
            learnerProfile.dailyMicTurns = 0
        }
        learnerProfile.dailySpeakingTurns += 1
        if usedMic {
            learnerProfile.dailyMicTurns = (learnerProfile.dailyMicTurns ?? 0) + 1
        }
        syncTodayHistory()
        saveLearnerProfile()
    }

    func incrementGrammarTurns() {
        let today = todayKey()
        if learnerProfile.dailyGrammarDate != today {
            learnerProfile.dailyGrammarDate = today
            learnerProfile.dailyGrammarTurns = 0
        }
        learnerProfile.dailyGrammarTurns = (learnerProfile.dailyGrammarTurns ?? 0) + 1
        syncTodayHistory()
        saveLearnerProfile()
    }

    func grammarTurnsToday() -> Int {
        let today = todayKey()
        return learnerProfile.dailyGrammarDate == today ? (learnerProfile.dailyGrammarTurns ?? 0) : 0
    }

    func allCompanionNoteItems() -> [CompanionNoteItem] {
        if let items = learnerProfile.companionNoteItems, !items.isEmpty {
            return items
        }
        let legacy = learnerProfile.companionNotes ?? []
        return legacy.map { CompanionNoteItem(text: $0, source: "Gia sư AI", createdAt: Date(), confidence: 0.8) }
    }

    func recordCompanionNote(_ raw: String, source: String = "Gia sư AI", confidence: Double = 0.85) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= 140 else { return }
        var items = allCompanionNoteItems()
        let key = trimmed.lowercased()
        if let idx = items.firstIndex(where: { $0.text.lowercased() == key }) {
            items[idx].confidence = max(items[idx].confidence, confidence)
            items[idx].createdAt = Date()
        } else {
            items.insert(CompanionNoteItem(text: trimmed, source: source, createdAt: Date(), confidence: confidence), at: 0)
        }
        if items.count > 12 {
            items = Array(items.prefix(12))
        }
        learnerProfile.companionNoteItems = items
        learnerProfile.companionNotes = items.map(\.text)
        saveLearnerProfile()
    }

    func updateCompanionNote(id: UUID, newText: String) {
        let trimmed = newText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= 140 else { return }
        var items = allCompanionNoteItems()
        guard let idx = items.firstIndex(where: { $0.id == id }) else { return }
        items[idx].text = trimmed
        items[idx].source = "Người học chỉnh sửa"
        items[idx].confidence = 1.0
        learnerProfile.companionNoteItems = items
        learnerProfile.companionNotes = items.map(\.text)
        saveLearnerProfile()
    }

    func deleteCompanionNote(id: UUID) {
        var items = allCompanionNoteItems()
        items.removeAll { $0.id == id }
        learnerProfile.companionNoteItems = items
        learnerProfile.companionNotes = items.map(\.text)
        saveLearnerProfile()
    }

    func deleteCompanionNote(at index: Int) {
        var items = allCompanionNoteItems()
        guard items.indices.contains(index) else { return }
        items.remove(at: index)
        learnerProfile.companionNoteItems = items
        learnerProfile.companionNotes = items.map(\.text)
        saveLearnerProfile()
    }

    func recordAICoachMistake(
        _ note: String,
        category: String = "Ngữ pháp",
        source: String = "Gia sư AI",
        code: String? = nil,
        originalSample: String? = nil,
        correctedSample: String? = nil
    ) {
        let clean = note.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        let normCode = (code ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
            .replacingOccurrences(of: " ", with: "_")

        let matchIndex: Int? = learnerProfile.mistakes.firstIndex { m in
            if !normCode.isEmpty, let mc = m.code?.lowercased(), !mc.isEmpty {
                return mc == normCode
            }
            return m.pattern.lowercased() == clean.lowercased()
        }

        if let mIdx = matchIndex {
            learnerProfile.mistakes[mIdx].count += 1
            learnerProfile.mistakes[mIdx].lastSeenAt = Date()
            learnerProfile.mistakes[mIdx].resolvedCount = 0
            if !normCode.isEmpty { learnerProfile.mistakes[mIdx].code = normCode }
            if let orig = originalSample, !orig.isEmpty { learnerProfile.mistakes[mIdx].originalSample = orig }
            if let corr = correctedSample, !corr.isEmpty { learnerProfile.mistakes[mIdx].correctedSample = corr }
            let updated = learnerProfile.mistakes.remove(at: mIdx)
            learnerProfile.mistakes.insert(updated, at: 0)
        } else {
            learnerProfile.mistakes.insert(
                MistakeRecord(
                    code: normCode.isEmpty ? nil : normCode,
                    pattern: clean,
                    originalSample: originalSample,
                    correctedSample: correctedSample,
                    category: category,
                    source: source
                ),
                at: 0
            )
            if learnerProfile.mistakes.count > 20 {
                // Keep highest-priority unresolved & recurring mistakes instead of blind positional truncation
                learnerProfile.mistakes.sort {
                    if $0.isResolved != $1.isResolved { return !$0.isResolved }
                    if $0.count != $1.count { return $0.count > $1.count }
                    return $0.lastSeenAt > $1.lastSeenAt
                }
                learnerProfile.mistakes = Array(learnerProfile.mistakes.prefix(20))
            }
        }

        // Derive aiCoachMistakes from single source of truth
        aiCoachMistakes = learnerProfile.mistakes.prefix(8).map(\.pattern)
        UserDefaults.standard.set(aiCoachMistakes, forKey: aiMistakesKey)
        saveLearnerProfile()
    }

    func markMistakePracticed(id: UUID, correct: Bool) {
        guard let idx = learnerProfile.mistakes.firstIndex(where: { $0.id == id }) else { return }
        if correct {
            learnerProfile.mistakes[idx].resolvedCount += 1
        } else {
            learnerProfile.mistakes[idx].resolvedCount = 0
            learnerProfile.mistakes[idx].count += 1
            learnerProfile.mistakes[idx].lastSeenAt = Date()
        }
        saveLearnerProfile()
    }

    func deleteMistake(id: UUID) {
        learnerProfile.mistakes.removeAll { $0.id == id }
        aiCoachMistakes = learnerProfile.mistakes.prefix(8).map(\.pattern)
        UserDefaults.standard.set(aiCoachMistakes, forKey: aiMistakesKey)
        saveLearnerProfile()
    }

    func clearLearnerProfile() {
        learnerProfile = LearnerMemoryProfile(dailySpeakingDate: todayKey())
        aiCoachMistakes = []
        UserDefaults.standard.removeObject(forKey: aiMistakesKey)
        saveLearnerProfile()
    }

    func prioritizedActiveMistakes(limit: Int = 5) -> [MistakeRecord] {
        learnerProfile.mistakes
            .filter { !$0.isResolved }
            .sorted {
                if $0.count != $1.count { return $0.count > $1.count }
                return $0.lastSeenAt > $1.lastSeenAt
            }
            .prefix(limit)
            .map { $0 }
    }

    func dailyReportMetrics() -> DailyReportMetrics {
        let lvl = effectiveLearnerLevel()
        let today = todayKey()
        let chatTurns = learnerProfile.dailySpeakingDate == today ? learnerProfile.dailySpeakingTurns : 0
        let micTurns = learnerProfile.dailySpeakingDate == today ? (learnerProfile.dailyMicTurns ?? 0) : 0
        let history = Array((learnerProfile.dailyHistory ?? []).suffix(7).reversed())
        return DailyReportMetrics(
            masteredCount: masteredIDs.count,
            totalWordsCount: allWords.count,
            todayNewCount: dailyNewCount,
            todayReviewCount: dailyReviewCount,
            dailyTarget: dailyTarget,
            streakCount: streakCount,
            dueSRSCount: dueReviewWords.count,
            weakWords: weakWords(limit: 5),
            activeMistakes: prioritizedActiveMistakes(limit: 5),
            chatTurnsToday: chatTurns,
            micTurnsToday: micTurns,
            speakingTurnsToday: chatTurns,
            level: lvl.level,
            isAutoLevel: lvl.isAuto,
            recentHistory: history
        )
    }

    func saveAIChatMessages(_ msgs: [SavedChatMessage]) {
        let trimmed = Array(msgs.suffix(24))
        savedAIChat = trimmed
        if let data = try? JSONEncoder().encode(trimmed) {
            UserDefaults.standard.set(data, forKey: aiChatKey)
        }
    }

    func shouldAutoGreetAIToday() -> Bool {
        let key = todayKey()
        return UserDefaults.standard.string(forKey: aiGreetingDayKey) != key
    }

    func markAIGreetedToday() {
        UserDefaults.standard.set(todayKey(), forKey: aiGreetingDayKey)
    }

    func dailyStudyPlan() -> DailyStudyPlan {
        let dueList = dueReviewWords
        let dueCount = dueList.count
        let weakList = weakWords(limit: 4)
        let lesson = currentLesson
        let lessonTitle = lesson?.title ?? "Bài 1"
        let totalToday = dailyNewCount + dailyReviewCount
        let remainingToday = max(0, dailyTarget - totalToday)

        let dayIndex = (Calendar.current.ordinality(of: .day, in: .year, for: Date()) ?? 1) % 7
        let focusTopics: [(grammar: String, speak: String)] = [
            ("Luyện cặp âm cuối /t/ vs /d/ (Wait – Bed) trong tab Ngữ pháp.", "Nói 3 câu ngắn dùng thì Hiện tại đơn về thói quen buổi sáng."),
            ("Học 3 động từ V1-V2-V3: send–sent–sent, buy–bought–bought, pay–paid–paid.", "Hỏi đáp với Gia sư AI tình huống Hỏi giá & Đặt hàng (5–8 từ/câu)."),
            ("Ôn 3 cách đọc đuôi -ed (/ɪd/, /t/, /d/): wanted, checked, ordered.", "Kể 3 việc bạn đã làm hôm qua dùng thì Quá khứ đơn."),
            ("Luyện cặp âm cuối /s/ vs /z/ (Price – Size) & 6 quy tắc đánh vần.", "Nghe & Đánh vần 5 câu trong tab Luyện tập."),
            ("Ôn khung câu nhờ vả lịch sự: Could you send me...? / Can I check...?", "Đóng vai giao tiếp công sở với Gia sư AI (chủ đề Xin mẫu / Xác nhận lịch)."),
            ("Học 3 động từ V1-V2-V3: make–made–made, get–got–gotten, give–gave–given.", "Luyện đọc 5 câu trong tab Mẫu câu ở tốc độ Chậm rồi Bình thường."),
            ("Ôn Hiện tại hoàn thành (have/has + V3): I have sent the quote.", "Tổng kết tuần: Làm 10 câu Quiz kiểm tra lại các từ đã học.")
        ]
        let topMistake = prioritizedActiveMistakes(limit: 1).first
        let focus: (grammar: String, speak: String)
        if let m = topMistake {
            let sampleHint = (m.correctedSample ?? "").isEmpty ? "" : " (Mẫu: \(m.correctedSample ?? ""))"
            focus = (
                "Ưu tiên sửa lỗi lặp \(m.count) lần: \(m.pattern)\(sampleHint). Mở 'Luyện lỗi' để làm bài tập đúng lỗi này.",
                "Nói 3 câu với Gia sư AI chủ động dùng đúng cấu trúc vừa sửa (\(m.category))."
            )
        } else {
            focus = focusTopics[dayIndex]
        }

        let vocabTask: String
        if dueCount > 0 {
            vocabTask = "Ôn \(min(dueCount, 10)) từ SRS đến hạn (đang có \(dueCount) từ) + học \(max(3, min(remainingToday, 8))) từ ở \(lessonTitle)."
        } else if remainingToday > 0 {
            vocabTask = "Học \(remainingToday) từ mới ở \(lessonTitle) (nghe chậm + nói Micro từng từ)."
        } else {
            vocabTask = "Bạn đã đạt mục tiêu hôm nay (\(totalToday)/\(dailyTarget) từ)! Ôn nhẹ thêm ở \(lessonTitle) nếu muốn."
        }

        let headline: String
        if dueCount > 0 {
            headline = "Ôn \(dueCount) từ SRS • \(lessonTitle)"
        } else {
            headline = "Học \(lessonTitle) • Còn \(remainingToday) từ mục tiêu"
        }

        let priorityWords = weakList.isEmpty ? (dueList.isEmpty ? (lesson?.words ?? []) : dueList) : weakList
        let sampleWords = priorityWords.prefix(4).map { "\($0.word) (\($0.vi))" }.joined(separator: ", ")
        let weakSummary = weakList.isEmpty ? "none" : weakList.map { $0.word }.joined(separator: ", ")
        let activeMistakes = prioritizedActiveMistakes(limit: 3)
        let mistakesSummary = activeMistakes.isEmpty ? "none" : activeMistakes.map { "\($0.pattern) (x\($0.count))" }.joined(separator: "; ")
        let lvl = effectiveLearnerLevel().level

        let notificationBody: String
        if remainingToday == 0 {
            notificationBody = "Tuyệt vời! Hôm nay bạn đã hoàn thành mục tiêu \(dailyTarget) từ (chuỗi \(streakCount) ngày). Mai mình giữ nhịp tiếp nhé!"
        } else if !weakList.isEmpty {
            let wNames = weakList.prefix(3).map { $0.word }.joined(separator: ", ")
            notificationBody = "Hôm nay ôn lại \(wNames) và \(dueCount) từ SRS ở \(lessonTitle) nhé. 15 phút cùng LexiNote để giữ chuỗi \(streakCount) ngày!"
        } else if dueCount > 0 {
            notificationBody = "Hôm nay bạn có \(dueCount) từ cần ôn SRS và \(lessonTitle). Dành 15 phút cùng LexiNote để giữ chuỗi \(streakCount) ngày nhé!"
        } else {
            notificationBody = "Hôm nay học \(lessonTitle): \(focus.grammar) Mở LexiNote để AI gợi ý bài tập nhé!"
        }

        let speakingToday = learnerProfile.dailySpeakingDate == todayKey() ? learnerProfile.dailySpeakingTurns : 0
        let grammarToday = grammarTurnsToday()
        let notesList = allCompanionNoteItems().map(\.text)
        let notesSummary = notesList.isEmpty ? "none" : notesList.prefix(6).joined(separator: "; ")
        let aiContextPrompt = "Companion memory about learner: [\(notesSummary)]. Learner level: \(lvl.shortLabel). Today's progress: new words \(dailyNewCount), reviewed \(dailyReviewCount), total today \(totalToday)/\(dailyTarget) (remaining \(remainingToday) words to reach today's goal), AI speaking turns today: \(speakingToday), grammar quiz answers today: \(grammarToday). Overall stats: mastered \(masteredIDs.count)/\(allWords.count) words, streak \(streakCount) days, SRS due right now: \(dueCount), current lesson: \(lessonTitle). Weak/often-forgotten words: [\(weakSummary)]. Recurring active mistakes: [\(mistakesSummary)]. Sample words today: [\(sampleWords)]. Today's suggested plan: Vocab: \(vocabTask) | Grammar: \(focus.grammar) | Speaking: \(focus.speak)"

        return DailyStudyPlan(
            headline: headline,
            vocabTask: vocabTask,
            grammarTask: focus.grammar,
            speakingTask: focus.speak,
            notificationBody: notificationBody,
            aiContextPrompt: aiContextPrompt,
            weakWords: weakList
        )
    }

    func resetLearningProgress() {
        masteredIDs = []
        wordReviews = [:]
        currentLessonIndex = 0
        lessonWordCursor = 0
        dailyNewCount = 0
        dailyReviewCount = 0
        streakCount = 1

        writeValue([Int](), forKey: masteredKey)
        if let emptyData = try? JSONEncoder().encode([WordReviewState]()) {
            writeValue(emptyData, forKey: reviewsKey)
        }
        writeValue(0, forKey: lessonIndexKey)
        writeValue(0, forKey: dailyNewKey)
        writeValue(0, forKey: dailyReviewKey)
        writeValue(1, forKey: streakKey)
        writeValue(todayKey(), forKey: dailyDateKey)

        learnerProfile.dailySpeakingTurns = 0
        learnerProfile.dailySpeakingDate = todayKey()
        learnerProfile.dailyMicTurns = 0
        learnerProfile.dailyGrammarTurns = 0
        learnerProfile.dailyGrammarDate = todayKey()
        saveLearnerProfile()

        if let firstWord = lessons.first?.words.first ?? allWords.first {
            currentWord = firstWord
        }
        WidgetCenter.shared.reloadAllTimelines()
        performAutoBackupIfNeeded(force: true)
    }

    private func saveCustomWords() {
        let custom = allWords.filter { $0.isCustom ?? false }
        if let data = try? JSONEncoder().encode(custom) {
            writeValue(data, forKey: customKey)
        }
    }
}
