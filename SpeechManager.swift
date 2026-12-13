import Foundation
import AVFoundation
import Speech
import UIKit

final class SpeechSpeaker: NSObject, ObservableObject, AVSpeechSynthesizerDelegate {
    static let shared = SpeechSpeaker()
    private let synthesizer = AVSpeechSynthesizer()
    @Published var isSpeaking: Bool = false

    static let normalRate: Float = 0.48
    static let slowRate: Float = 0.32
    static let defaultVietnameseRate: Float = 0.53

    private var pendingUtteranceCount: Int = 0
    private var completionHandler: (() -> Void)? = nil

    @Published var englishVoiceIdentifier: String {
        didSet { UserDefaults.standard.set(englishVoiceIdentifier, forKey: "lexinote_en_voice_id") }
    }
    @Published var vietnameseVoiceIdentifier: String {
        didSet { UserDefaults.standard.set(vietnameseVoiceIdentifier, forKey: "lexinote_vi_voice_id") }
    }
    @Published var englishRate: Float {
        didSet { UserDefaults.standard.set(englishRate, forKey: "lexinote_en_rate") }
    }
    @Published var vietnameseRate: Float {
        didSet { UserDefaults.standard.set(vietnameseRate, forKey: "lexinote_vi_rate") }
    }
    @Published var adaptiveEnglishRate: Bool {
        didSet { UserDefaults.standard.set(adaptiveEnglishRate, forKey: "lexinote_adaptive_en_rate") }
    }
    @Published var preferredEnglishRegion: String {
        didSet { UserDefaults.standard.set(preferredEnglishRegion, forKey: "lexinote_en_region") }
    }
    @Published var soundEffectsEnabled: Bool {
        didSet { UserDefaults.standard.set(soundEffectsEnabled, forKey: "lexinote_sound_fx") }
    }
    @Published var levelRateOffset: Float = 0.0

    var regionShortLabel: String {
        switch preferredEnglishRegion {
        case "en-GB": return "Anh (UK)"
        case "en-AU": return "Úc (AU)"
        default: return "Mỹ (US)"
        }
    }

    override init() {
        self.englishVoiceIdentifier = UserDefaults.standard.string(forKey: "lexinote_en_voice_id") ?? ""
        self.vietnameseVoiceIdentifier = UserDefaults.standard.string(forKey: "lexinote_vi_voice_id") ?? ""
        let savedEn = UserDefaults.standard.object(forKey: "lexinote_en_rate") as? Float
        self.englishRate = savedEn ?? SpeechSpeaker.normalRate
        let savedVi = UserDefaults.standard.object(forKey: "lexinote_vi_rate") as? Float
        self.vietnameseRate = savedVi ?? SpeechSpeaker.defaultVietnameseRate
        if UserDefaults.standard.object(forKey: "lexinote_adaptive_en_rate") != nil {
            self.adaptiveEnglishRate = UserDefaults.standard.bool(forKey: "lexinote_adaptive_en_rate")
        } else {
            self.adaptiveEnglishRate = true
        }
        self.preferredEnglishRegion = UserDefaults.standard.string(forKey: "lexinote_en_region") ?? "en-US"
        if UserDefaults.standard.object(forKey: "lexinote_sound_fx") != nil {
            self.soundEffectsEnabled = UserDefaults.standard.bool(forKey: "lexinote_sound_fx")
        } else {
            self.soundEffectsEnabled = true
        }
        super.init()
        synthesizer.delegate = self
    }

    static func availableVoices(forPrefix prefix: String) -> [AVSpeechSynthesisVoice] {
        AVSpeechSynthesisVoice.speechVoices()
            .filter { $0.language.lowercased().hasPrefix(prefix.lowercased()) }
            .sorted {
                if $0.quality.rawValue != $1.quality.rawValue {
                    return $0.quality.rawValue > $1.quality.rawValue
                }
                return $0.name < $1.name
            }
    }

    static func voiceDisplayName(_ voice: AVSpeechSynthesisVoice) -> String {
        let tag: String
        switch voice.quality {
        case .premium: tag = " • Cao cấp"
        case .enhanced: tag = " • Nâng cao"
        default: tag = ""
        }
        return "\(voice.name) (\(voice.language))\(tag)"
    }

    func effectiveEnglishRate(requestedRate: Float) -> Float {
        guard requestedRate == SpeechSpeaker.normalRate else { return requestedRate }
        let base = englishRate + (adaptiveEnglishRate ? levelRateOffset : 0.0)
        return min(0.62, max(0.36, base))
    }

    private func resolveVoice(for language: String) -> AVSpeechSynthesisVoice? {
        if language.lowercased().hasPrefix("vi") {
            let customVi = vietnameseVoiceIdentifier.isEmpty ? nil : AVSpeechSynthesisVoice(identifier: vietnameseVoiceIdentifier)
            return customVi ?? SpeechSpeaker.availableVoices(forPrefix: "vi").first ?? AVSpeechSynthesisVoice(language: language) ?? AVSpeechSynthesisVoice(language: "vi-VN")
        } else {
            let customEn = englishVoiceIdentifier.isEmpty ? nil : AVSpeechSynthesisVoice(identifier: englishVoiceIdentifier)
            let regionLang = preferredEnglishRegion.isEmpty ? "en-US" : preferredEnglishRegion
            return customEn ?? AVSpeechSynthesisVoice(language: regionLang) ?? AVSpeechSynthesisVoice(language: language) ?? AVSpeechSynthesisVoice(language: "en-US") ?? AVSpeechSynthesisVoice(language: "en-GB")
        }
    }

    private func splitIntoSentences(_ text: String) -> [String] {
        var sentences: [String] = []
        var current = ""
        for ch in text {
            current.append(ch)
            if ch == "." || ch == "!" || ch == "?" || ch == "\n" {
                let s = current.trimmingCharacters(in: .whitespacesAndNewlines)
                if !s.isEmpty { sentences.append(s) }
                current = ""
            }
        }
        let rem = current.trimmingCharacters(in: .whitespacesAndNewlines)
        if !rem.isEmpty { sentences.append(rem) }
        return sentences.isEmpty ? [text] : sentences
    }

    private func splitBilingualSegments(_ sentence: String) -> [(text: String, isEnglish: Bool)] {
        let viChars = CharacterSet(charactersIn: "ăâđêôơưĂÂĐÊÔƠƯàáảãạằắẳẵặầấẩẫậèéẻẽẹềếểễệìíỉĩịòóỏõọồốổỗộờớởỡợùúủũụừứửữựỳýỷỹỵÀÁẢÃẠẰẮẲẴẶẦẤẨẪẬÈÉẺẼẸỀẾỂỄỆÌÍỈĨỊÒÓỎÕỌỒỐỔỖỘỜỚỞỠỢÙÚỦŨỤỪỨỬỮỰỲÝỶỸỴ")
        let tokens = sentence.split(separator: " ", omittingEmptySubsequences: true).map(String.init)
        var segments: [(text: String, isEnglish: Bool)] = []
        var buffer: [String] = []
        var bufferIsEn: Bool? = nil

        for tok in tokens {
            let lettersOnly = tok.unicodeScalars.filter { CharacterSet.letters.contains($0) }
            let hasVi = tok.rangeOfCharacter(from: viChars) != nil
            let isPureAsciiLetters = !hasVi && lettersOnly.count >= 2 && lettersOnly.allSatisfy { $0.isASCII }
            let tokIsEn = isPureAsciiLetters

            if let cur = bufferIsEn, cur == tokIsEn {
                buffer.append(tok)
            } else {
                if !buffer.isEmpty, let cur = bufferIsEn {
                    segments.append((buffer.joined(separator: " "), cur))
                }
                buffer = [tok]
                bufferIsEn = tokIsEn
            }
        }
        if !buffer.isEmpty, let cur = bufferIsEn {
            segments.append((buffer.joined(separator: " "), cur))
        }
        return segments
    }

    func speak(_ text: String, rate: Float = SpeechSpeaker.normalRate, language: String = "en-US", onComplete: (() -> Void)? = nil) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            onComplete?()
            return
        }

        completionHandler = nil
        pendingUtteranceCount = 0
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }

        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default, options: [.duckOthers])
        try? session.overrideOutputAudioPort(.speaker)
        try? session.setActive(true)

        let isViPrimary = language.lowercased().hasPrefix("vi")
        let sentences = splitIntoSentences(trimmed)
        var utterances: [AVSpeechUtterance] = []

        for (sIdx, sentence) in sentences.enumerated() {
            let isLastSentence = (sIdx == sentences.count - 1)
            let u = AVSpeechUtterance(string: sentence)
            if isViPrimary {
                u.voice = resolveVoice(for: "vi-VN")
                u.rate = (rate == SpeechSpeaker.normalRate) ? vietnameseRate : rate
                u.pitchMultiplier = 1.0
                if !isLastSentence {
                    u.postUtteranceDelay = 0.08
                }
            } else {
                u.voice = resolveVoice(for: language)
                u.rate = effectiveEnglishRate(requestedRate: rate)
                u.pitchMultiplier = 1.02
                if !isLastSentence {
                    u.postUtteranceDelay = 0.14
                }
            }
            utterances.append(u)
        }

        guard !utterances.isEmpty else {
            onComplete?()
            return
        }

        completionHandler = onComplete
        pendingUtteranceCount = utterances.count
        for u in utterances {
            synthesizer.speak(u)
        }
    }

    func stop() {
        completionHandler = nil
        pendingUtteranceCount = 0
        synthesizer.stopSpeaking(at: .immediate)
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didStart utterance: AVSpeechUtterance) {
        DispatchQueue.main.async { self.isSpeaking = true }
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        DispatchQueue.main.async {
            self.pendingUtteranceCount = max(0, self.pendingUtteranceCount - 1)
            if self.pendingUtteranceCount == 0 {
                self.isSpeaking = false
                let cb = self.completionHandler
                self.completionHandler = nil
                cb?()
            }
        }
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        DispatchQueue.main.async {
            self.pendingUtteranceCount = 0
            self.isSpeaking = false
            self.completionHandler = nil
        }
    }
}

enum PronunciationSoundType {
    case success
    case warning
    case error
}

final class PronunciationFeedbackPlayer {
    static let shared = PronunciationFeedbackPlayer()
    private var player: AVAudioPlayer?

    func play(_ type: PronunciationSoundType) {
        let gen = UINotificationFeedbackGenerator()
        switch type {
        case .success: gen.notificationOccurred(.success)
        case .warning: gen.notificationOccurred(.warning)
        case .error: gen.notificationOccurred(.error)
        }

        guard SpeechSpeaker.shared.soundEffectsEnabled else { return }

        let notes: [(freq: Double, dur: Double)]
        switch type {
        case .success:
            notes = [(523.25, 0.10), (659.25, 0.14)] // C5 -> E5 sáng rõ
        case .warning:
            notes = [(440.00, 0.10), (392.00, 0.13)] // A4 -> G4 nhắc nhẹ
        case .error:
            notes = [(329.63, 0.11), (261.63, 0.15)] // E4 -> C4 trầm nhẹ
        }
        guard let wav = buildWavData(notes: notes) else { return }
        do {
            let p = try AVAudioPlayer(data: wav)
            p.volume = 0.65
            p.prepareToPlay()
            p.play()
            self.player = p
        } catch {}
    }

    private func buildWavData(notes: [(freq: Double, dur: Double)]) -> Data? {
        let sampleRate = 22050
        var samples: [Int16] = []
        for (freq, dur) in notes {
            let count = Int(Double(sampleRate) * dur)
            for i in 0..<count {
                let t = Double(i) / Double(sampleRate)
                let env = min(1.0, Double(i) / 180.0) * min(1.0, Double(count - i) / 360.0)
                let val = sin(2.0 * Double.pi * freq * t) * env * 0.45
                samples.append(Int16(max(-32767, min(32767, val * 32767.0))))
            }
        }
        let dataSize = samples.count * 2
        var data = Data()
        func appendUInt32(_ v: UInt32) {
            var le = v.littleEndian
            data.append(Data(bytes: &le, count: 4))
        }
        func appendUInt16(_ v: UInt16) {
            var le = v.littleEndian
            data.append(Data(bytes: &le, count: 2))
        }
        data.append("RIFF".data(using: .ascii)!)
        appendUInt32(UInt32(36 + dataSize))
        data.append("WAVE".data(using: .ascii)!)
        data.append("fmt ".data(using: .ascii)!)
        appendUInt32(16)
        appendUInt16(1) // PCM
        appendUInt16(1) // Mono
        appendUInt32(UInt32(sampleRate))
        appendUInt32(UInt32(sampleRate * 2))
        appendUInt16(2)
        appendUInt16(16)
        data.append("data".data(using: .ascii)!)
        appendUInt32(UInt32(dataSize))
        samples.withUnsafeBufferPointer { ptr in
            data.append(UnsafeBufferPointer(start: UnsafeRawPointer(ptr.baseAddress!).assumingMemoryBound(to: UInt8.self), count: dataSize))
        }
        return data
    }
}

struct SpokenWordDiff: Identifiable {
    let id = UUID()
    let word: String
    let matched: Bool
}

final class PronunciationChecker: NSObject, ObservableObject, AVAudioPlayerDelegate {
    @Published var isRecording: Bool = false
    @Published var recognizedText: String = ""
    @Published var feedbackMessage: String = ""
    @Published var matchScore: Double? = nil
    @Published var audioLevels: [Float] = Array(repeating: 0.1, count: 16)
    @Published var hasRecordedAudio: Bool = false
    @Published var isPlayingRecording: Bool = false
    @Published var missingEnding: String? = nil
    @Published var wordDiffs: [SpokenWordDiff] = []

    private let audioEngine = AVAudioEngine()
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private let speechRecognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
    private var currentTarget: String = ""
    private var isFinalized: Bool = false
    private var minSegmentConfidence: Float = 1.0
    private var recordingFile: AVAudioFile? = nil
    private var playbackPlayer: AVAudioPlayer? = nil
    private var lastLevelUpdate: TimeInterval = 0

    private var recordingURL: URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("lexinote_last_rec.caf")
    }

    deinit {
        if audioEngine.isRunning {
            audioEngine.stop()
            audioEngine.inputNode.removeTap(onBus: 0)
        }
        recognitionRequest?.endAudio()
        recognitionTask?.cancel()
        recordingFile = nil
        playbackPlayer?.stop()
    }

    private static let homophones: [String: Set<String>] = [
        "buy": ["by", "bye"], "by": ["buy", "bye"], "bye": ["buy", "by"],
        "right": ["write"], "write": ["right"],
        "sea": ["see"], "see": ["sea"],
        "hear": ["here"], "here": ["hear"],
        "know": ["no"], "no": ["know"],
        "hour": ["our"], "our": ["hour"],
        "two": ["too", "to"], "too": ["two", "to"], "to": ["two", "too"],
        "meet": ["meat"], "meat": ["meet"],
        "week": ["weak"], "weak": ["week"],
        "wait": ["weight"], "weight": ["wait"],
        "wear": ["where"], "where": ["wear"],
        "sale": ["sail"], "sail": ["sale"],
        "mail": ["male"], "male": ["mail"],
        "pair": ["pear"], "pear": ["pair"],
        "piece": ["peace"], "peace": ["piece"],
        "break": ["brake"], "brake": ["break"],
        "son": ["sun"], "sun": ["son"],
        "one": ["won"], "won": ["one"],
        "for": ["four"], "four": ["for"],
        "new": ["knew"], "knew": ["new"],
        "red": ["read"], "read": ["red"],
        "eye": ["i"], "i": ["eye"]
    ]

    func startRecording(targetWord: String) {
        if isRecording {
            stopAndEvaluate()
            return
        }

        stopPlayback()
        SpeechSpeaker.shared.stop()
        currentTarget = targetWord
        recognizedText = ""
        feedbackMessage = ""
        matchScore = nil
        missingEnding = nil
        wordDiffs = []
        hasRecordedAudio = false
        minSegmentConfidence = 1.0
        audioLevels = Array(repeating: 0.1, count: 16)
        isFinalized = false

        SFSpeechRecognizer.requestAuthorization { authStatus in
            DispatchQueue.main.async {
                guard authStatus == .authorized else {
                    self.feedbackMessage = "Vui lòng cấp quyền Nhận diện giọng nói trong Cài đặt iPhone."
                    return
                }
                guard let recognizer = self.speechRecognizer, recognizer.isAvailable else {
                    self.feedbackMessage = "Micro nhận diện tạm thời không khả dụng (kiểm tra mạng hoặc bật Đọc chính tả trong Cài đặt iPhone)."
                    return
                }
                AVAudioApplication.requestRecordPermission { granted in
                    DispatchQueue.main.async {
                        guard granted else {
                            self.feedbackMessage = "Vui lòng cấp quyền Micro trong Cài đặt iPhone."
                            return
                        }
                        self.beginAudioSession()
                    }
                }
            }
        }
    }

    private func beginAudioSession() {
        recognitionTask?.cancel()
        recognitionTask = nil
        try? FileManager.default.removeItem(at: recordingURL)

        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playAndRecord, mode: .measurement, options: [.duckOthers, .defaultToSpeaker])
            try session.setActive(true, options: .notifyOthersOnDeactivation)
        } catch {
            feedbackMessage = "Không thể mở Micro: \(error.localizedDescription)"
            return
        }

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        self.recognitionRequest = request

        let inputNode = audioEngine.inputNode
        let format = inputNode.outputFormat(forBus: 0)
        recordingFile = try? AVAudioFile(forWriting: recordingURL, settings: format.settings)

        inputNode.removeTap(onBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
            request.append(buffer)
            try? self?.recordingFile?.write(from: buffer)

            let now = Date().timeIntervalSinceReferenceDate
            guard let self = self, now - self.lastLevelUpdate >= 0.07 else { return }
            self.lastLevelUpdate = now
            let level = self.computeRMSLevel(buffer: buffer)
            DispatchQueue.main.async {
                guard self.isRecording else { return }
                var next = Array(self.audioLevels.dropFirst())
                next.append(level)
                self.audioLevels = next
            }
        }

        audioEngine.prepare()
        do {
            try audioEngine.start()
            isRecording = true
        } catch {
            recordingFile = nil
            feedbackMessage = "Lỗi khởi động ghi âm."
            restoreSpeakerSession()
            return
        }

        recognitionTask = speechRecognizer?.recognitionTask(with: request) { [weak self] result, error in
            guard let self else { return }
            DispatchQueue.main.async {
                if let result = result, !self.isFinalized {
                    let text = result.bestTranscription.formattedString.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !text.isEmpty {
                        self.recognizedText = text
                    }
                    let confs = result.bestTranscription.segments.map(\.confidence).filter { $0 > 0 }
                    if let minC = confs.min() {
                        self.minSegmentConfidence = minC
                    }
                    if result.isFinal {
                        self.stopAndEvaluate()
                    }
                } else if error != nil, self.isRecording, !self.isFinalized {
                    self.stopAndEvaluate()
                }
            }
        }
    }

    private func computeRMSLevel(buffer: AVAudioPCMBuffer) -> Float {
        guard let channelData = buffer.floatChannelData else { return 0.1 }
        let frameLength = Int(buffer.frameLength)
        guard frameLength > 0 else { return 0.1 }
        let samples = channelData[0]
        var sum: Float = 0
        for i in 0..<frameLength {
            let s = samples[i]
            sum += s * s
        }
        let rms = sqrt(sum / Float(frameLength))
        let scaled = min(1.0, max(0.08, rms * 11.0))
        return scaled
    }

    func stopAndEvaluate() {
        guard !isFinalized else { return }
        isFinalized = true
        if audioEngine.isRunning {
            audioEngine.stop()
            audioEngine.inputNode.removeTap(onBus: 0)
        }
        recordingFile = nil
        recognitionRequest?.endAudio()
        recognitionRequest = nil
        recognitionTask?.cancel()
        recognitionTask = nil
        isRecording = false
        audioLevels = Array(repeating: 0.1, count: 16)
        hasRecordedAudio = FileManager.default.fileExists(atPath: recordingURL.path)
        restoreSpeakerSession()
        evaluatePronunciation()
    }

    func playLastRecording() {
        if isPlayingRecording {
            stopPlayback()
            return
        }
        guard FileManager.default.fileExists(atPath: recordingURL.path) else { return }
        SpeechSpeaker.shared.stop()
        restoreSpeakerSession()
        do {
            let p = try AVAudioPlayer(contentsOf: recordingURL)
            p.delegate = self
            p.volume = 1.0
            p.prepareToPlay()
            p.play()
            playbackPlayer = p
            isPlayingRecording = true
        } catch {
            isPlayingRecording = false
        }
    }

    func stopPlayback() {
        playbackPlayer?.stop()
        playbackPlayer = nil
        isPlayingRecording = false
    }

    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        DispatchQueue.main.async {
            self.isPlayingRecording = false
        }
    }

    private func restoreSpeakerSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default, options: [.duckOthers])
        try? session.overrideOutputAudioPort(.speaker)
        try? session.setActive(true)
    }

    private func evaluatePronunciation() {
        missingEnding = nil
        wordDiffs = []

        let targetNorm = normalize(currentTarget)
        let spokenNorm = normalize(recognizedText)
        guard !spokenNorm.isEmpty else {
            matchScore = 0
            feedbackMessage = "Chưa nghe rõ giọng bạn (hoặc mạng đang yếu). Hãy bấm thử lại nhé!"
            PronunciationFeedbackPlayer.shared.play(.error)
            return
        }

        let targetTokens = targetNorm.split(separator: " ").map(String.init)
        let spokenTokens = spokenNorm.split(separator: " ").map(String.init)

        // Single-word strict evaluation
        if targetTokens.count == 1 {
            let targetWord = targetTokens[0]
            let spokenWord = spokenTokens.first ?? ""
            let isHomophone = (spokenTokens.count == 1) && (Self.homophones[targetWord]?.contains(spokenWord) ?? false)

            if spokenNorm == targetWord || isHomophone {
                if minSegmentConfidence > 0 && minSegmentConfidence < 0.55 {
                    let confPct = Int(minSegmentConfidence * 100)
                    matchScore = Double(max(0.68, minSegmentConfidence))
                    feedbackMessage = "Nghe hơi mờ (độ rõ \(confPct)%). Hãy đọc dứt khoát và bật rõ âm cuối nhé!"
                    PronunciationFeedbackPlayer.shared.play(.warning)
                } else {
                    matchScore = 1.0
                    feedbackMessage = isHomophone
                        ? "Chuẩn âm! (Máy nghe thành từ đồng âm "\(recognizedText)")."
                        : "Chuẩn xác! Phát âm rất rõ ràng."
                    PronunciationFeedbackPlayer.shared.play(.success)
                }
                return
            }

            // Detect dropped ending sounds (-s, -es, -ed, -t, -d, -k, -p, -z, -f, -v)
            let rawSim = similarity(targetWord, spokenWord)
            if targetWord.hasPrefix(spokenWord), targetWord.count > spokenWord.count, (targetWord.count - spokenWord.count) <= 2 {
                let dropped = String(targetWord.dropFirst(spokenWord.count))
                missingEnding = dropped
                matchScore = min(0.74, max(0.55, rawSim - 0.16))
                feedbackMessage = "Thiếu âm cuối '-\(dropped)'! Máy nghe thành "\(recognizedText)". Hãy bật rõ âm cuối nhé."
                PronunciationFeedbackPlayer.shared.play(.warning)
                return
            }

            if let lastTarget = targetWord.last,
               spokenWord.last != lastTarget,
               "tdkpszfve".contains(lastTarget),
               rawSim >= 0.65 {
                missingEnding = String(lastTarget)
                matchScore = min(0.74, rawSim - 0.12)
                feedbackMessage = "Chú ý âm cuối '-\(lastTarget)'! Máy nghe thành "\(recognizedText)"."
                PronunciationFeedbackPlayer.shared.play(.warning)
                return
            }

            // Cap score below 0.85 whenever spoken != target
            let capped = min(0.82, rawSim)
            matchScore = capped
            if capped >= 0.55 {
                feedbackMessage = "Gần đúng! Máy nghe: "\(recognizedText)". Bấm Nghe chậm rồi đọc lại nhé."
                PronunciationFeedbackPlayer.shared.play(.warning)
            } else {
                feedbackMessage = "Chưa khớp (Máy nghe: "\(recognizedText)"). Thử nghe chậm (0.32x) và đọc lại nhé!"
                PronunciationFeedbackPlayer.shared.play(.error)
            }
            return
        }

        // Multi-word evaluation with word-by-word diff
        let diffs = targetTokens.map { tok in
            SpokenWordDiff(word: tok, matched: spokenTokens.contains(tok))
        }
        wordDiffs = diffs
        let matchedCount = diffs.filter(\.matched).count
        let ratio = Double(matchedCount) / Double(max(1, targetTokens.count))
        let charSim = similarity(targetNorm, spokenNorm)
        let finalScore = (0.72 * ratio) + (0.28 * charSim)
        matchScore = finalScore

        if finalScore >= 0.85 && matchedCount == targetTokens.count {
            feedbackMessage = "Tuyệt vời! Bạn đọc cả câu rất chuẩn (\(Int(finalScore * 100))%)."
            PronunciationFeedbackPlayer.shared.play(.success)
        } else if finalScore >= 0.55 {
            let missing = diffs.filter { !$0.matched }.prefix(3).map(\.word).joined(separator: ", ")
            feedbackMessage = missing.isEmpty
                ? "Khá tốt (\(Int(finalScore * 100))%)! Hãy đọc rõ thêm chút nữa nhé."
                : "Khá tốt (\(Int(finalScore * 100))%)! Chú ý các từ: \(missing)."
            PronunciationFeedbackPlayer.shared.play(.warning)
        } else {
            feedbackMessage = "Máy nghe được: "\(recognizedText)". Bấm 'Nghe chậm' rồi đọc theo từng cụm nhé."
            PronunciationFeedbackPlayer.shared.play(.error)
        }
    }

    private func normalize(_ s: String) -> String {
        var text = s.lowercased()
            .replacingOccurrences(of: "’", with: "'")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        let contractions: [(String, String)] = [
            ("i'm", "i am"), ("you're", "you are"), ("we're", "we are"), ("they're", "they are"),
            ("he's", "he is"), ("she's", "she is"), ("it's", "it is"), ("that's", "that is"),
            ("don't", "do not"), ("doesn't", "does not"), ("didn't", "did not"),
            ("can't", "cannot"), ("won't", "will not"), ("i'll", "i will"), ("we'll", "we will"),
            ("i'd", "i would"), ("let's", "let us")
        ]
        for (c, full) in contractions {
            text = text.replacingOccurrences(of: c, with: full)
        }

        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_US")
        formatter.numberStyle = .spellOut
        let cleaned = text.components(separatedBy: CharacterSet.alphanumerics.union(.whitespaces).inverted).joined(separator: " ")
        let mapped = cleaned.split(separator: " ").map { tok -> String in
            let w = String(tok)
            if let num = Int(w), let spelled = formatter.string(from: NSNumber(value: num)) {
                return spelled.replacingOccurrences(of: "-", with: " ")
            }
            return w
        }
        return mapped.joined(separator: " ")
    }

    private func similarity(_ a: String, _ b: String) -> Double {
        if a == b { return 1.0 }
        let aArr = Array(a), bArr = Array(b)
        if aArr.isEmpty || bArr.isEmpty { return 0 }
        var dp = Array(repeating: Array(repeating: 0, count: bArr.count + 1), count: aArr.count + 1)
        for i in 0...aArr.count { dp[i][0] = i }
        for j in 0...bArr.count { dp[0][j] = j }
        for i in 1...aArr.count {
            for j in 1...bArr.count {
                dp[i][j] = aArr[i - 1] == bArr[j - 1]
                    ? dp[i - 1][j - 1]
                    : min(dp[i - 1][j - 1], dp[i - 1][j], dp[i][j - 1]) + 1
            }
        }
        return max(0, 1.0 - Double(dp[aArr.count][bArr.count]) / Double(max(aArr.count, bArr.count)))
    }
}

final class VoiceInputManager: ObservableObject {
    @Published var isRecording: Bool = false
    @Published var transcript: String = ""
    @Published var errorMessage: String? = nil
    @Published var inputLanguage: String = "en-US"

    private let audioEngine = AVAudioEngine()
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private var activeRecognizer: SFSpeechRecognizer? {
        SFSpeechRecognizer(locale: Locale(identifier: inputLanguage)) ?? SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
    }

    func toggleLanguage() {
        inputLanguage = (inputLanguage == "en-US") ? "vi-VN" : "en-US"
    }
    private var silenceTimer: Timer?
    private var onFinalResult: ((String) -> Void)?
    private var didEmitResult: Bool = false

    deinit {
        silenceTimer?.invalidate()
        if audioEngine.isRunning {
            audioEngine.stop()
            audioEngine.inputNode.removeTap(onBus: 0)
        }
        recognitionRequest?.endAudio()
        recognitionTask?.cancel()
    }

    func start(onFinal: @escaping (String) -> Void) {
        if isRecording {
            stopAndCommit()
            return
        }
        SpeechSpeaker.shared.stop()
        self.onFinalResult = onFinal
        self.transcript = ""
        self.errorMessage = nil
        self.didEmitResult = false

        SFSpeechRecognizer.requestAuthorization { status in
            DispatchQueue.main.async {
                guard status == .authorized else {
                    self.errorMessage = "Chưa bật quyền Nhận diện giọng nói."
                    return
                }
                guard let recognizer = self.activeRecognizer, recognizer.isAvailable else {
                    self.errorMessage = "Micro nhận diện cần kết nối mạng hoặc bật Đọc chính tả (Dictation)."
                    return
                }
                AVAudioApplication.requestRecordPermission { granted in
                    DispatchQueue.main.async {
                        guard granted else {
                            self.errorMessage = "Chưa bật quyền Micro."
                            return
                        }
                        self.beginSession()
                    }
                }
            }
        }
    }

    private func beginSession() {
        recognitionTask?.cancel()
        recognitionTask = nil

        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playAndRecord, mode: .measurement, options: [.duckOthers, .defaultToSpeaker])
            try session.setActive(true, options: .notifyOthersOnDeactivation)
        } catch {
            errorMessage = "Không thể mở Micro."
            return
        }

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        self.recognitionRequest = request

        let inputNode = audioEngine.inputNode
        let format = inputNode.outputFormat(forBus: 0)
        inputNode.removeTap(onBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
            request.append(buffer)
        }

        audioEngine.prepare()
        do {
            try audioEngine.start()
            isRecording = true
        } catch {
            errorMessage = "Không thể khởi động Micro."
            restoreSpeakerSession()
            return
        }

        recognitionTask = activeRecognizer?.recognitionTask(with: request) { [weak self] result, error in
            guard let self else { return }
            DispatchQueue.main.async {
                if let result = result, self.isRecording, !self.didEmitResult {
                    let text = result.bestTranscription.formattedString.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !text.isEmpty {
                        self.transcript = text
                    }
                    self.resetSilenceTimer()
                    if result.isFinal {
                        self.stopAndCommit()
                    }
                } else if error != nil, self.isRecording, !self.didEmitResult {
                    self.stopAndCommit()
                }
            }
        }
    }

    private func resetSilenceTimer() {
        silenceTimer?.invalidate()
        silenceTimer = Timer.scheduledTimer(withTimeInterval: 1.15, repeats: false) { [weak self] _ in
            self?.stopAndCommit()
        }
    }

    func stopAndCommit() {
        guard !didEmitResult else { return }
        didEmitResult = true
        silenceTimer?.invalidate()
        silenceTimer = nil
        if audioEngine.isRunning {
            audioEngine.stop()
            audioEngine.inputNode.removeTap(onBus: 0)
        }
        recognitionRequest?.endAudio()
        recognitionRequest = nil
        recognitionTask?.cancel()
        recognitionTask = nil
        isRecording = false
        restoreSpeakerSession()

        let final = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        if !final.isEmpty {
            onFinalResult?(final)
        }
        onFinalResult = nil
    }

    private func restoreSpeakerSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default, options: [.duckOthers])
        try? session.overrideOutputAudioPort(.speaker)
        try? session.setActive(true)
    }
}
