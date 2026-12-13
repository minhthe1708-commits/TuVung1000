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
    @Published var aiPronunciationJudgeEnabled: Bool {
        didSet { UserDefaults.standard.set(aiPronunciationJudgeEnabled, forKey: "lexinote_ai_pronunciation") }
    }
    @Published var azurePronunciationEnabled: Bool {
        didSet { UserDefaults.standard.set(azurePronunciationEnabled, forKey: "lexinote_azure_pronunciation") }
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
        if UserDefaults.standard.object(forKey: "lexinote_ai_pronunciation") != nil {
            self.aiPronunciationJudgeEnabled = UserDefaults.standard.bool(forKey: "lexinote_ai_pronunciation")
        } else {
            self.aiPronunciationJudgeEnabled = true
        }
        if UserDefaults.standard.object(forKey: "lexinote_azure_pronunciation") != nil {
            self.azurePronunciationEnabled = UserDefaults.standard.bool(forKey: "lexinote_azure_pronunciation")
        } else {
            self.azurePronunciationEnabled = true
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
            data.append(ptr)
        }
        return data
    }
}

struct SpokenWordDiff: Identifiable {
    let id = UUID()
    let word: String
    let matched: Bool
}

struct PhonemeScoreItem: Identifiable, Hashable {
    let id = UUID()
    let phoneme: String
    let score: Int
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
    @Published var isAnalyzingAI: Bool = false
    @Published var aiPhoneticHeard: String? = nil
    @Published var aiTipVi: String? = nil
    @Published var aiJudged: Bool = false
    @Published var phonemeScores: [PhonemeScoreItem] = []
    @Published var engineBadge: String? = nil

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
    private var recordedPCM16: [Int16] = []
    private var recordedSampleRate: Int = 16000
    private var pcmStride: Int = 3
    private var aiTask: URLSessionDataTask? = nil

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
        aiTask?.cancel()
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
        isAnalyzingAI = false
        aiPhoneticHeard = nil
        aiTipVi = nil
        aiJudged = false
        phonemeScores = []
        engineBadge = nil
        aiTask?.cancel()
        aiTask = nil
        recordedPCM16.removeAll(keepingCapacity: true)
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
        let inputRate = max(8000.0, format.sampleRate)
        self.recordedSampleRate = 16000
        self.recordedPCM16.removeAll(keepingCapacity: true)
        recordingFile = try? AVAudioFile(forWriting: recordingURL, settings: format.settings)

        inputNode.removeTap(onBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
            request.append(buffer)
            try? self?.recordingFile?.write(from: buffer)
            if let self = self, let ch = buffer.floatChannelData?[0] {
                let count = Int(buffer.frameLength)
                let maxSamples = 16000 * 12
                if count > 0 && self.recordedPCM16.count < maxSamples {
                    let ratio = inputRate / 16000.0
                    let outCount = Int(Double(count) / ratio)
                    var j = 0
                    while j < outCount && self.recordedPCM16.count < maxSamples {
                        let srcPos = Double(j) * ratio
                        let idx0 = min(count - 1, Int(srcPos))
                        let idx1 = min(count - 1, idx0 + 1)
                        let frac = Float(srcPos - Double(idx0))
                        let sample = ch[idx0] * (1.0 - frac) + ch[idx1] * frac
                        let clamped = max(-1.0, min(1.0, sample))
                        self.recordedPCM16.append(Int16(clamped * 32767.0))
                        j += 1
                    }
                }
            }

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
        let azureKey = (KeychainHelper.load(key: "azure_speech_key_v1") ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let azureRegion = (UserDefaults.standard.string(forKey: "lexinote_azure_region") ?? "southeastasia").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let geminiKey = (KeychainHelper.load(key: "gemini_api_key_v1") ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let minSamples = max(3200, recordedSampleRate / 5)

        if SpeechSpeaker.shared.azurePronunciationEnabled,
           !azureKey.isEmpty,
           recordedPCM16.count >= minSamples,
           let wavData = buildRecordedWavData() {
            evaluateWithAzure(
                wavData: wavData,
                azureKey: azureKey,
                region: azureRegion.isEmpty ? "southeastasia" : azureRegion,
                fallbackGeminiKey: geminiKey
            )
        } else if SpeechSpeaker.shared.aiPronunciationJudgeEnabled,
                  !geminiKey.isEmpty,
                  recordedPCM16.count >= minSamples,
                  let wavData = buildRecordedWavData() {
            evaluateWithGeminiAudio(wavData: wavData, apiKey: geminiKey)
        } else {
            evaluatePronunciation()
        }
    }

    private func buildRecordedWavData() -> Data? {
        guard !recordedPCM16.isEmpty else { return nil }
        let sampleRate = UInt32(recordedSampleRate)
        let dataSize = UInt32(recordedPCM16.count * 2)
        var data = Data(capacity: 44 + Int(dataSize))
        func appendU32(_ v: UInt32) {
            var le = v.littleEndian
            withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
        }
        func appendU16(_ v: UInt16) {
            var le = v.littleEndian
            withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
        }
        data.append(contentsOf: [0x52, 0x49, 0x46, 0x46])
        appendU32(36 + dataSize)
        data.append(contentsOf: [0x57, 0x41, 0x56, 0x45])
        data.append(contentsOf: [0x66, 0x6D, 0x74, 0x20])
        appendU32(16)
        appendU16(1)
        appendU16(1)
        appendU32(sampleRate)
        appendU32(sampleRate * 2)
        appendU16(2)
        appendU16(16)
        data.append(contentsOf: [0x64, 0x61, 0x74, 0x61])
        appendU32(dataSize)
        recordedPCM16.withUnsafeBufferPointer { ptr in
            data.append(ptr)
        }
        return data
    }

    private func evaluateWithAzure(wavData: Data, azureKey: String, region: String, fallbackGeminiKey: String) {
        let target = currentTarget.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !target.isEmpty else {
            evaluatePronunciation()
            return
        }
        isAnalyzingAI = true
        missingEnding = nil
        aiPhoneticHeard = nil
        aiTipVi = nil
        aiJudged = false
        phonemeScores = []
        engineBadge = nil
        feedbackMessage = "Azure đang phân tích từng âm vị..."

        let safeRegion = region.replacingOccurrences(of: " ", with: "")
        guard let url = URL(string: "https://\(safeRegion).stt.speech.microsoft.com/speech/recognition/conversation/cognitiveservices/v1?language=en-US&format=detailed") else {
            isAnalyzingAI = false
            fallbackAfterAzure(wavData: wavData, geminiKey: fallbackGeminiKey)
            return
        }

        let configObj: [String: Any] = [
            "ReferenceText": target,
            "GradingSystem": "HundredMark",
            "Granularity": "Phoneme",
            "Dimension": "Comprehensive",
            "EnableMiscue": true
        ]
        guard let configData = try? JSONSerialization.data(withJSONObject: configObj) else {
            isAnalyzingAI = false
            fallbackAfterAzure(wavData: wavData, geminiKey: fallbackGeminiKey)
            return
        }
        let configB64 = configData.base64EncodedString()

        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 15
        req.setValue(azureKey, forHTTPHeaderField: "Ocp-Apim-Subscription-Key")
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.setValue("audio/wav; codecs=audio/pcm; samplerate=16000", forHTTPHeaderField: "Content-Type")
        req.setValue(configB64, forHTTPHeaderField: "Pronunciation-Assessment")
        req.httpBody = wavData

        aiTask?.cancel()
        let task = URLSession.shared.dataTask(with: req) { [weak self] data, resp, err in
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.isAnalyzingAI = false
                guard err == nil,
                      let http = resp as? HTTPURLResponse,
                      (200...299).contains(http.statusCode),
                      let data = data,
                      let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                    self.fallbackAfterAzure(wavData: wavData, geminiKey: fallbackGeminiKey)
                    return
                }

                let status = root["RecognitionStatus"] as? String ?? ""
                guard status == "Success",
                      let nbest = root["NBest"] as? [[String: Any]],
                      let top = nbest.first else {
                    self.matchScore = 0
                    self.engineBadge = "Azure Âm Vị"
                    self.aiJudged = true
                    self.feedbackMessage = "Azure chưa nghe rõ từ nào (\(status)). Hãy đọc to, rõ gần micro nhé!"
                    PronunciationFeedbackPlayer.shared.play(.error)
                    return
                }

                let display = (top["Display"] as? String ?? root["DisplayText"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                let pa = (top["PronunciationAssessment"] as? [String: Any]) ?? top
                let rawAcc = (pa["AccuracyScore"] as? Double) ?? Double(pa["AccuracyScore"] as? Int ?? 0)
                let rawPron = (pa["PronScore"] as? Double) ?? rawAcc
                var score = Int((rawPron > 0 ? rawPron : rawAcc).rounded())
                score = max(0, min(100, score))

                var collectedPhonemes: [PhonemeScoreItem] = []
                var wordDiffList: [SpokenWordDiff] = []
                var droppedEndingPhoneme: String? = nil

                if let words = top["Words"] as? [[String: Any]] {
                    for w in words {
                        let wText = w["Word"] as? String ?? ""
                        let wPA = (w["PronunciationAssessment"] as? [String: Any]) ?? w
                        let wErr = wPA["ErrorType"] as? String ?? "None"
                        let wAcc = (wPA["AccuracyScore"] as? Double) ?? Double(wPA["AccuracyScore"] as? Int ?? 0)
                        wordDiffList.append(SpokenWordDiff(word: wText, matched: wErr == "None" && wAcc >= 75))

                        if let phs = w["Phonemes"] as? [[String: Any]] {
                            for p in phs {
                                let ph = p["Phoneme"] as? String ?? ""
                                let pPA = (p["PronunciationAssessment"] as? [String: Any]) ?? p
                                let pAcc = Int(((pPA["AccuracyScore"] as? Double) ?? Double(pPA["AccuracyScore"] as? Int ?? 0)).rounded())
                                if !ph.isEmpty {
                                    collectedPhonemes.append(PhonemeScoreItem(phoneme: ph, score: max(0, min(100, pAcc))))
                                }
                            }
                        }
                    }

                    if words.count == 1, let lastPh = collectedPhonemes.last, lastPh.score < 62 {
                        droppedEndingPhoneme = lastPh.phoneme
                        score = min(score, 68)
                    }
                }

                self.phonemeScores = collectedPhonemes
                if wordDiffList.count > 1 {
                    self.wordDiffs = wordDiffList
                }
                self.engineBadge = "Azure Âm Vị"
                self.aiJudged = true
                if !display.isEmpty {
                    self.recognizedText = display
                    self.aiPhoneticHeard = display
                }

                if let dropPh = droppedEndingPhoneme {
                    let targetLast = target.last.map(String.init) ?? dropPh
                    self.missingEnding = targetLast
                    self.matchScore = Double(score) / 100.0
                    self.feedbackMessage = "Âm cuối /\(dropPh)/ quá mờ hoặc bị nuốt (đạt \(collectedPhonemes.last?.score ?? 0)%). Hãy bật rõ âm cuối nhé!"
                    self.aiTipVi = "Tập trung bật rõ âm /\(dropPh)/ ở cuối từ '\(target)' rồi thử lại."
                    PronunciationFeedbackPlayer.shared.play(.warning)
                } else {
                    self.matchScore = Double(score) / 100.0
                    if score >= 85 {
                        self.feedbackMessage = "Chuẩn xác! Azure chấm đạt \(score)%."
                        PronunciationFeedbackPlayer.shared.play(.success)
                    } else if score >= 60 {
                        let weakPhs = collectedPhonemes.filter { $0.score < 68 }.map { "/\($0.phoneme)/ (\($0.score)%)" }.joined(separator: ", ")
                        self.feedbackMessage = weakPhs.isEmpty
                            ? "Gần đúng (\(score)%). Hãy đọc rõ và dứt khoát hơn nhé."
                            : "Gần đúng (\(score)%)! Cần cải thiện âm: \(weakPhs)."
                        PronunciationFeedbackPlayer.shared.play(.warning)
                    } else {
                        self.feedbackMessage = "Chưa đạt (\(score)%). Bấm 'Nghe chậm' rồi đọc theo từng âm vị nhé."
                        PronunciationFeedbackPlayer.shared.play(.error)
                    }
                }
            }
        }
        self.aiTask = task
        task.resume()
    }

    private func fallbackAfterAzure(wavData: Data, geminiKey: String) {
        if SpeechSpeaker.shared.aiPronunciationJudgeEnabled, !geminiKey.isEmpty {
            evaluateWithGeminiAudio(wavData: wavData, apiKey: geminiKey)
        } else {
            evaluatePronunciation()
        }
    }

    private func evaluateWithGeminiAudio(wavData: Data, apiKey: String) {
        let target = currentTarget.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !target.isEmpty else {
            evaluatePronunciation()
            return
        }
        isAnalyzingAI = true
        missingEnding = nil
        aiPhoneticHeard = nil
        aiTipVi = nil
        aiJudged = false
        feedbackMessage = "AI đang nghe kỹ từng âm (kể cả âm cuối)..."

        guard let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/gemini-3.5-flash-lite:generateContent") else {
            isAnalyzingAI = false
            evaluatePronunciation()
            return
        }

        let prompt = """
You are a strict native English pronunciation examiner evaluating a Vietnamese learner.
Target English word or phrase: "\(target)"

Listen carefully to the raw audio recording. Do NOT assume the speaker pronounced the target word correctly just because it sounds similar.
Check strictly for:
1. Dropped or missing final consonants (e.g., /t/ in "night", /d/ in "and", /s/ or /z/ in plurals, /ed/, /k/, /p/, /f/, /v/, /n/, /l/). If the speaker says "nigh" without a clear /t/ release for "night", you MUST penalize score <= 65 and set "missing_ending" to "t".
2. Vowel accuracy, consonant clusters, and syllable stress.
3. If the audio is silent, noise-only, or unintelligible, return score 0.

Return ONLY valid JSON with these exact keys:
{
  "score": <integer 0 to 100>,
  "heard": "<short phonetic/text description of what you actually heard, e.g. 'nigh (thiếu âm /t/)'>",
  "missing_ending": "<exact dropped ending letter(s) like t, d, s, ed, k, p, or empty string>",
  "feedback_vi": "<1 short direct Vietnamese sentence explaining what was right or wrong>",
  "tip_vi": "<1 short concrete Vietnamese mouth/tongue tip if score < 85, else empty string>"
}
"""

        let body: [String: Any] = [
            "contents": [[
                "parts": [
                    ["text": prompt],
                    ["inline_data": [
                        "mime_type": "audio/wav",
                        "data": wavData.base64EncodedString()
                    ]]
                ]
            ]],
            "generationConfig": [
                "temperature": 0.1,
                "maxOutputTokens": 320,
                "responseMimeType": "application/json"
            ]
        ]

        guard let httpBody = try? JSONSerialization.data(withJSONObject: body) else {
            isAnalyzingAI = false
            evaluatePronunciation()
            return
        }

        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 18
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(apiKey, forHTTPHeaderField: "x-goog-api-key")
        req.httpBody = httpBody

        aiTask?.cancel()
        let task = URLSession.shared.dataTask(with: req) { [weak self] data, resp, err in
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.isAnalyzingAI = false
                guard err == nil,
                      let http = resp as? HTTPURLResponse,
                      (200...299).contains(http.statusCode),
                      let data = data,
                      let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let candidates = root["candidates"] as? [[String: Any]],
                      let content = candidates.first?["content"] as? [String: Any],
                      let parts = content["parts"] as? [[String: Any]],
                      let rawText = parts.compactMap({ $0["text"] as? String }).first else {
                    self.evaluatePronunciation()
                    return
                }

                let cleaned = rawText
                    .replacingOccurrences(of: "```json", with: "")
                    .replacingOccurrences(of: "```", with: "")
                    .trimmingCharacters(in: .whitespacesAndNewlines)

                guard let jsonData = cleaned.data(using: .utf8),
                      let obj = try? JSONSerialization.jsonObject(with: jsonData) as? [String: Any] else {
                    self.evaluatePronunciation()
                    return
                }

                var score = (obj["score"] as? Int) ?? Int((obj["score"] as? Double) ?? 0)
                score = max(0, min(100, score))
                let heard = (obj["heard"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                let missing = (obj["missing_ending"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                let fb = (obj["feedback_vi"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                let tip = (obj["tip_vi"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)

                var finalMissing = missing
                if finalMissing.isEmpty,
                   target.split(separator: " ").count == 1,
                   let acoustic = self.checkAcousticEndingBurst(for: target),
                   !acoustic.hasBurst {
                    finalMissing = acoustic.missingChar
                    score = min(score, 68)
                }

                self.missingEnding = finalMissing.isEmpty ? nil : finalMissing
                self.aiPhoneticHeard = heard.isEmpty ? nil : heard
                self.aiTipVi = tip.isEmpty ? nil : tip
                self.aiJudged = true
                self.engineBadge = "AI Gemini"
                self.matchScore = Double(score) / 100.0
                if !heard.isEmpty {
                    self.recognizedText = heard
                }
                self.feedbackMessage = fb.isEmpty
                    ? (score >= 85 ? "Chuẩn xác! AI nghe rất rõ âm." : "Chưa đạt chuẩn (\(score)%). Hãy nghe chậm và đọc rõ âm cuối nhé.")
                    : fb

                if score >= 85 {
                    PronunciationFeedbackPlayer.shared.play(.success)
                } else if score >= 55 {
                    PronunciationFeedbackPlayer.shared.play(.warning)
                } else {
                    PronunciationFeedbackPlayer.shared.play(.error)
                }
            }
        }
        self.aiTask = task
        task.resume()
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

    /// On-device acoustic check for unvoiced stop/fricative endings (/t/, /k/, /p/, /s/, /f/, /sh/, /ch/).
    /// Works 100% offline without any API key or Visa card.
    private func checkAcousticEndingBurst(for targetWord: String) -> (hasBurst: Bool, missingChar: String)? {
        let lower = targetWord.lowercased().trimmingCharacters(in: .punctuationCharacters)
        guard lower.count >= 2 else { return nil }
        let unvoicedEndings: [(suffix: String, label: String)] = [
            ("ch", "ch"), ("sh", "sh"), ("th", "th"), ("ck", "k"),
            ("t", "t"), ("k", "k"), ("p", "p"), ("s", "s"), ("f", "f"), ("x", "x")
        ]
        var matchedLabel: String? = nil
        for item in unvoicedEndings {
            if lower.hasSuffix(item.suffix) {
                // Skip silent final 'e' cases handled separately; here word literally ends with consonant
                matchedLabel = item.label
                break
            }
        }
        guard let endingLabel = matchedLabel else { return nil }
        // Need at least 0.25s of 16kHz PCM16 audio
        guard recordedPCM16.count >= 4000 else { return nil }

        // Trim leading/trailing silence above ~ -38 dBFS (threshold ~400)
        var startIdx = 0
        while startIdx < recordedPCM16.count && abs(Int(recordedPCM16[startIdx])) < 400 {
            startIdx += 1
        }
        var endIdx = recordedPCM16.count - 1
        while endIdx > startIdx && abs(Int(recordedPCM16[endIdx])) < 350 {
            endIdx -= 1
        }
        let activeLen = endIdx - startIdx + 1
        guard activeLen >= 2400 else { return nil }

        // Measure peak RMS in the main body of the word
        let tailWindow = min(2880, activeLen / 2) // last ~180ms
        let tailStart = endIdx - tailWindow + 1
        var bodyMaxSq: Double = 1.0
        for i in startIdx..<tailStart {
            let v = Double(recordedPCM16[i])
            if v * v > bodyMaxSq { bodyMaxSq = v * v }
        }
        let bodyPeak = sqrt(bodyMaxSq)

        // Scan 10ms (160-sample) frames in the trailing 180ms for high-frequency consonant burst/frication
        let frameSize = 160
        var detectedHighFreqBurst = false
        var idx = tailStart
        while idx + frameSize <= endIdx + 1 {
            var sumSq: Double = 0
            var crossings = 0
            var prev = recordedPCM16[idx]
            for j in idx..<(idx + frameSize) {
                let s = recordedPCM16[j]
                let sd = Double(s)
                sumSq += sd * sd
                if (s >= 0 && prev < 0) || (s < 0 && prev >= 0) {
                    crossings += 1
                }
                prev = s
            }
            let rms = sqrt(sumSq / Double(frameSize))
            let zcr = Double(crossings) / Double(frameSize - 1)
            // Unvoiced /t, k, p, s, sh, ch, f/ has high ZCR (>= 0.20) and noticeable energy
            if zcr >= 0.20 && rms >= max(160.0, bodyPeak * 0.032) {
                detectedHighFreqBurst = true
                break
            }
            idx += frameSize / 2
        }

        return (detectedHighFreqBurst, endingLabel)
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
                if let acoustic = checkAcousticEndingBurst(for: targetWord), !acoustic.hasBurst {
                    missingEnding = acoustic.missingChar
                    matchScore = 0.66
                    engineBadge = "Phân tích Sóng âm"
                    aiJudged = true
                    aiTipVi = "Máy chưa thấy tiếng bật/xì ở cuối từ '\(targetWord)'. Đặt đầu lưỡi/môi đúng vị trí rồi bật nhẹ âm '-\(acoustic.missingChar)' ở cuối nhé."
                    feedbackMessage = "Nghi ngờ nuốt âm cuối '-\(acoustic.missingChar)'! Hãy bật rõ âm cuối nhé."
                    PronunciationFeedbackPlayer.shared.play(.warning)
                    return
                }
                if minSegmentConfidence > 0 && minSegmentConfidence < 0.55 {
                    let confPct = Int(minSegmentConfidence * 100)
                    matchScore = Double(max(0.68, minSegmentConfidence))
                    feedbackMessage = "Nghe hơi mờ (độ rõ \(confPct)%). Hãy đọc dứt khoát và bật rõ âm cuối nhé!"
                    PronunciationFeedbackPlayer.shared.play(.warning)
                } else {
                    matchScore = 1.0
                    feedbackMessage = isHomophone
                        ? "Chuẩn âm! (Máy nghe thành từ đồng âm '\(recognizedText)')."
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
                feedbackMessage = "Thiếu âm cuối '-\(dropped)'! Máy nghe thành '\(recognizedText)'. Hãy bật rõ âm cuối nhé."
                PronunciationFeedbackPlayer.shared.play(.warning)
                return
            }

            if let lastTarget = targetWord.last,
               spokenWord.last != lastTarget,
               "tdkpszfve".contains(lastTarget),
               rawSim >= 0.65 {
                missingEnding = String(lastTarget)
                matchScore = min(0.74, rawSim - 0.12)
                feedbackMessage = "Chú ý âm cuối '-\(lastTarget)'! Máy nghe thành '\(recognizedText)'."
                PronunciationFeedbackPlayer.shared.play(.warning)
                return
            }

            // Cap score below 0.85 whenever spoken != target
            let capped = min(0.82, rawSim)
            matchScore = capped
            if capped >= 0.55 {
                feedbackMessage = "Gần đúng! Máy nghe: '\(recognizedText)'. Bấm Nghe chậm rồi đọc lại nhé."
                PronunciationFeedbackPlayer.shared.play(.warning)
            } else {
                feedbackMessage = "Chưa khớp (Máy nghe: '\(recognizedText)'). Thử nghe chậm (0.32x) và đọc lại nhé!"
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
            feedbackMessage = "Máy nghe được: '\(recognizedText)'. Bấm 'Nghe chậm' rồi đọc theo từng cụm nhé."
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
