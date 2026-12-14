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
    private var speakToken = UUID()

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
            self.aiPronunciationJudgeEnabled = false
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

        speakToken = UUID()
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
        speakToken = UUID()
        completionHandler = nil
        pendingUtteranceCount = 0
        synthesizer.stopSpeaking(at: .immediate)
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didStart utterance: AVSpeechUtterance) {
        let token = speakToken
        DispatchQueue.main.async {
            guard token == self.speakToken else { return }
            self.isSpeaking = true
        }
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        let token = speakToken
        DispatchQueue.main.async {
            guard token == self.speakToken else { return }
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
        let token = speakToken
        DispatchQueue.main.async {
            guard token == self.speakToken else { return }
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

struct WordPronunciationScore: Identifiable, Hashable {
    let id = UUID()
    let word: String
    let score: Int
    let note: String?
}

struct PhonemeScoreItem: Identifiable, Hashable {
    let id = UUID()
    let phoneme: String
    let status: String // "ok", "blur", "wrong"
    let score: Int

    var statusLabel: String {
        switch status {
        case "ok": return "Chuẩn"
        case "blur": return "Hơi mờ"
        default: return "Sai"
        }
    }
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
    @Published var wordScores: [WordPronunciationScore] = []
    @Published var wrongSoundsSummary: String? = nil
    @Published var engineBadge: String? = nil

    private let audioEngine = AVAudioEngine()
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private let speechRecognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
    private var currentTarget: String = ""
    private var isFinalized: Bool = false
    private var minSegmentConfidence: Float = 1.0
    private var lastSegments: [SFTranscriptionSegment] = []
    private var pcmConverter: AVAudioConverter? = nil
    private var pcmTargetFormat: AVAudioFormat? = nil
    private var recordingFile: AVAudioFile? = nil
    private var playbackPlayer: AVAudioPlayer? = nil
    private var lastLevelUpdate: TimeInterval = 0
    private var recordedPCM16: [Int16] = []
    private let pcmLock = NSLock()
    private var resamplePhase: Double = 0
    private var recordedSampleRate: Int = 16000
    private var pcmStride: Int = 3
    private var evaluationToken = UUID()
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
        wordScores = []
        wrongSoundsSummary = nil
        lastSegments = []
        engineBadge = nil
        evaluationToken = UUID()
        aiTask?.cancel()
        aiTask = nil
        pcmLock.lock()
        recordedPCM16.removeAll(keepingCapacity: true)
        resamplePhase = 0
        pcmLock.unlock()
        hasRecordedAudio = false
        minSegmentConfidence = 1.0
        audioLevels = Array(repeating: 0.1, count: 16)
        isFinalized = false

        let geminiKey = (KeychainHelper.load(key: "gemini_api_key_v1") ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let canUseGemini = SpeechSpeaker.shared.aiPronunciationJudgeEnabled && !geminiKey.isEmpty

        SFSpeechRecognizer.requestAuthorization { authStatus in
            DispatchQueue.main.async {
                let speechReady = (authStatus == .authorized) && (self.speechRecognizer?.isAvailable ?? false)
                if !speechReady && !canUseGemini {
                    if authStatus != .authorized {
                        self.feedbackMessage = "Vui lòng cấp quyền Nhận diện giọng nói trong Cài đặt iPhone."
                    } else {
                        self.feedbackMessage = "Micro nhận diện tạm thời không khả dụng (kiểm tra mạng hoặc bật Đọc chính tả trong Cài đặt iPhone)."
                    }
                    return
                }
                AVAudioApplication.requestRecordPermission { granted in
                    DispatchQueue.main.async {
                        guard granted else {
                            self.feedbackMessage = "Vui lòng cấp quyền Micro trong Cài đặt iPhone."
                            return
                        }
                        self.beginAudioSession(useSpeechRecognizer: speechReady)
                    }
                }
            }
        }
    }

    private func beginAudioSession(useSpeechRecognizer: Bool) {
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

        var request: SFSpeechAudioBufferRecognitionRequest? = nil
        if useSpeechRecognizer {
            let r = SFSpeechAudioBufferRecognitionRequest()
            r.shouldReportPartialResults = true
            self.recognitionRequest = r
            request = r
        } else {
            self.recognitionRequest = nil
        }

        let inputNode = audioEngine.inputNode
        let format = inputNode.outputFormat(forBus: 0)
        let inputRate = max(8000.0, format.sampleRate)
        self.recordedSampleRate = 16000
        let targetFmt = AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: 16000, channels: 1, interleaved: false)
        self.pcmTargetFormat = targetFmt
        if let targetFmt = targetFmt {
            self.pcmConverter = AVAudioConverter(from: format, to: targetFmt)
        } else {
            self.pcmConverter = nil
        }

        pcmLock.lock()
        self.recordedPCM16.removeAll(keepingCapacity: true)
        self.resamplePhase = 0
        pcmLock.unlock()
        recordingFile = try? AVAudioFile(forWriting: recordingURL, settings: format.settings)

        inputNode.removeTap(onBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
            request?.append(buffer)
            try? self?.recordingFile?.write(from: buffer)
            guard let self = self else { return }
            let count = Int(buffer.frameLength)
            let maxSamples = 16000 * 15
            if count > 0 {
                var batch: [Int16] = []
                if let converter = self.pcmConverter, let outFmt = self.pcmTargetFormat {
                    let outCap = AVAudioFrameCount(max(64, Int(Double(count) * (16000.0 / inputRate)) + 16))
                    if let outBuf = AVAudioPCMBuffer(pcmFormat: outFmt, frameCapacity: outCap) {
                        var consumed = false
                        var convErr: NSError? = nil
                        let status = converter.convert(to: outBuf, error: &convErr) { _, outStatus in
                            if consumed {
                                outStatus.pointee = .noDataNow
                                return nil
                            }
                            consumed = true
                            outStatus.pointee = .haveData
                            return buffer
                        }
                        if (status == .haveData || status == .inputRanDry),
                           convErr == nil,
                           let ptr = outBuf.int16ChannelData?[0] {
                            let outLen = Int(outBuf.frameLength)
                            batch.reserveCapacity(outLen)
                            for i in 0..<outLen {
                                batch.append(ptr[i])
                            }
                        }
                    }
                }
                if batch.isEmpty, let ch = buffer.floatChannelData?[0] {
                    let ratio = inputRate / 16000.0
                    self.pcmLock.lock()
                    var pos = self.resamplePhase
                    batch.reserveCapacity(Int(Double(count) / ratio) + 2)
                    while pos < Double(count) {
                        let idx0 = min(count - 1, Int(pos))
                        let idx1 = min(count - 1, idx0 + 1)
                        let frac = Float(pos - Double(idx0))
                        let sample = ch[idx0] * (1.0 - frac) + ch[idx1] * frac
                        let clamped = max(-1.0, min(1.0, sample))
                        batch.append(Int16(clamped * 32767.0))
                        pos += ratio
                    }
                    self.resamplePhase = pos - Double(count)
                    self.recordedPCM16.append(contentsOf: batch)
                    if self.recordedPCM16.count > maxSamples {
                        self.recordedPCM16.removeFirst(self.recordedPCM16.count - maxSamples)
                    }
                    self.pcmLock.unlock()
                } else if !batch.isEmpty {
                    self.pcmLock.lock()
                    self.recordedPCM16.append(contentsOf: batch)
                    if self.recordedPCM16.count > maxSamples {
                        self.recordedPCM16.removeFirst(self.recordedPCM16.count - maxSamples)
                    }
                    self.pcmLock.unlock()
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

        if let request = request {
            recognitionTask = speechRecognizer?.recognitionTask(with: request) { [weak self] result, error in
            guard let self else { return }
            DispatchQueue.main.async {
                if let result = result, !self.isFinalized {
                    let text = result.bestTranscription.formattedString.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !text.isEmpty {
                        self.recognizedText = text
                    }
                    self.lastSegments = result.bestTranscription.segments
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
        } else {
            recognitionTask = nil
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
        evaluationToken = UUID()
        let activeToken = evaluationToken

        pcmLock.lock()
        let pcmSnapshot = recordedPCM16
        pcmLock.unlock()

        guard hasDetectedSpeech(pcm: pcmSnapshot) else {
            missingEnding = nil
            aiPhoneticHeard = nil
            aiTipVi = nil
            aiJudged = false
            engineBadge = nil
            wordDiffs = []
            phonemeScores = []
            wordScores = []
            wrongSoundsSummary = nil
            recognizedText = ""
            matchScore = 0
            feedbackMessage = "Chưa nghe thấy giọng nói. Hãy bấm micro và đọc to, rõ nhé!"
            PronunciationFeedbackPlayer.shared.play(.error)
            return
        }

        let geminiKey = (KeychainHelper.load(key: "gemini_api_key_v1") ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let minSamples = max(3200, recordedSampleRate / 5)

        if SpeechSpeaker.shared.aiPronunciationJudgeEnabled,
           !geminiKey.isEmpty,
           pcmSnapshot.count >= minSamples,
           let wavData = buildRecordedWavData(pcm: pcmSnapshot) {
            evaluateWithGeminiAudio(wavData: wavData, apiKey: geminiKey, token: activeToken)
        } else {
            evaluatePronunciation()
        }
    }

    private func hasDetectedSpeech(pcm: [Int16]) -> Bool {
        let minSamples = max(3200, recordedSampleRate / 5)
        guard pcm.count >= minSamples else { return false }
        let frameSize = 320 // 20ms at 16kHz
        var speechFrames = 0
        var maxFrameRMS: Double = 0
        var idx = 0
        while idx + frameSize <= pcm.count {
            var sumSq: Double = 0
            for j in idx..<(idx + frameSize) {
                let v = Double(pcm[j])
                sumSq += v * v
            }
            let rms = sqrt(sumSq / Double(frameSize))
            if rms > maxFrameRMS { maxFrameRMS = rms }
            if rms >= 320.0 { speechFrames += 1 }
            idx += frameSize
        }
        return maxFrameRMS >= 420.0 && speechFrames >= 4
    }

    private func buildRecordedWavData(pcm: [Int16]) -> Data? {
        guard !pcm.isEmpty else { return nil }
        let sampleRate = UInt32(recordedSampleRate)
        let dataSize = UInt32(pcm.count * 2)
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
        pcm.withUnsafeBufferPointer { ptr in
            data.append(ptr)
        }
        return data
    }

    private func buildLayer2Context(target: String) -> (wordScores: [WordPronunciationScore], summary: String) {
        let targetTokens = normalize(target).split(separator: " ").map(String.init)
        let segs = lastSegments
        var scores: [WordPronunciationScore] = []
        var lines: [String] = []

        for (idx, tWord) in targetTokens.enumerated() {
            var matchedSeg: SFTranscriptionSegment? = nil
            if idx < segs.count && normalize(segs[idx].substring) == tWord {
                matchedSeg = segs[idx]
            } else {
                matchedSeg = segs.first(where: { normalize($0.substring) == tWord })
            }
            if let seg = matchedSeg {
                let conf = seg.confidence > 0 ? Int((seg.confidence * 100).rounded()) : 82
                let alts = seg.alternativeSubstrings.prefix(3).joined(separator: ", ")
                let note = conf < 65 ? "độ rõ \(conf)%" : nil
                scores.append(WordPronunciationScore(word: tWord, score: conf, note: note))
                lines.append("\(tWord): matched (conf=\(conf)%, alts=[\(alts)])")
            } else if idx < segs.count {
                let spoken = normalize(segs[idx].substring)
                let sim = Int((similarity(tWord, spoken) * 100).rounded())
                scores.append(WordPronunciationScore(word: tWord, score: max(15, sim - 15), note: "nghe thành '\(segs[idx].substring)'"))
                lines.append("\(tWord): heard='\(segs[idx].substring)' (sim=\(sim)%)")
            } else {
                scores.append(WordPronunciationScore(word: tWord, score: 0, note: "chưa nghe rõ"))
                lines.append("\(tWord): missing")
            }
        }
        let transcript = recognizedText.trimmingCharacters(in: .whitespacesAndNewlines)
        let summary = "Apple Speech transcript='\(transcript)'; words=[\(lines.joined(separator: "; "))]"
        return (scores, summary)
    }

    private func evaluateWithGeminiAudio(wavData: Data, apiKey: String, token: UUID) {
        let target = currentTarget.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !target.isEmpty else {
            evaluatePronunciation()
            return
        }
        let layer2 = buildLayer2Context(target: target)
        isAnalyzingAI = true
        missingEnding = nil
        aiPhoneticHeard = nil
        aiTipVi = nil
        wrongSoundsSummary = nil
        phonemeScores = []
        wordScores = layer2.wordScores
        aiJudged = false
        feedbackMessage = "Đang phân tích 3 lớp (WAV 16kHz + Speech + Gemini AI)..."

        guard let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/gemini-3.5-flash-lite:generateContent") else {
            isAnalyzingAI = false
            evaluatePronunciation()
            return
        }

        let prompt = """
You are a fair, objective native English pronunciation examiner evaluating a Vietnamese learner.
Target English word or phrase: "\(target)"
Layer-2 Speech Recognition reference (NOTE: Apple Speech often auto-corrects mispronounced words into valid words; use it ONLY as a secondary clue and prioritize listening directly to the raw WAV audio):
\(layer2.summary)

Evaluate from the raw WAV audio:
1. Overall score (0-100), per-word scores, and key IPA phonemes classified into 3 honest levels ("ok", "blur", or "wrong").
2. Identify any genuinely mispronounced or dropped sounds (do not invent errors for natural American unreleased stops).
3. Provide a concrete Vietnamese mouth/tongue placement tip if score < 88.
4. If the audio is silent, noise-only, or unintelligible, return score 0, heard "", missing_ending "", wrong_sounds "", ipa_items [], word_scores [].

Return ONLY valid JSON:
{
  "score": <integer 0 to 100>,
  "heard": "<short description of what you actually heard, or empty string>",
  "missing_ending": "<dropped final consonant letter(s) or empty string>",
  "word_scores": [{"word": "<word>", "score": <0..100>}],
  "ipa_items": [{"ipa": "<phoneme without slashes>", "status": "ok|blur|wrong"}],
  "wrong_sounds": "<short Vietnamese summary of wrong/missing sounds, or empty string>",
  "feedback_vi": "<1 short direct Vietnamese sentence>",
  "mouth_tip_vi": "<concrete Vietnamese mouth/tongue placement tip if score < 88, else empty string>"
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
                "maxOutputTokens": 650,
                "responseMimeType": "application/json",
                "thinkingConfig": ["thinkingLevel": "MINIMAL"]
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
                guard let self = self, token == self.evaluationToken else { return }
                if let nsErr = err as NSError?, nsErr.code == NSURLErrorCancelled { return }
                self.isAnalyzingAI = false
                if let http = resp as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                    if self.recognizedText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        self.matchScore = 0
                        if http.statusCode == 401 || http.statusCode == 403 {
                            self.feedbackMessage = "API Key Gemini không hợp lệ (mã \(http.statusCode)). Kiểm tra lại ở Cài đặt."
                        } else if http.statusCode == 429 {
                            self.feedbackMessage = "Gemini đang hết lượt miễn phí trong phút này (429). Đợi vài giây rồi thử lại."
                        } else {
                            self.feedbackMessage = "Lỗi máy chủ Gemini (mã \(http.statusCode)). Vui lòng thử lại."
                        }
                        PronunciationFeedbackPlayer.shared.play(.error)
                    } else {
                        self.evaluatePronunciation()
                    }
                    return
                }
                guard err == nil,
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
                let wrongSounds = (obj["wrong_sounds"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                let fb = (obj["feedback_vi"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                let tip = (obj["mouth_tip_vi"] as? String ?? obj["tip_vi"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)

                let heardLower = heard.lowercased()
                let isSilenceResult = score < 20
                    || heardLower.contains("silence")
                    || heardLower.contains("no speech")
                    || heardLower.contains("unintelligible")
                    || heardLower == "noise"
                    || heardLower == "none"
                    || heardLower == "nothing"

                if isSilenceResult {
                    self.missingEnding = nil
                    self.aiPhoneticHeard = nil
                    self.aiTipVi = tip.isEmpty ? nil : tip
                    self.wrongSoundsSummary = nil
                    self.phonemeScores = []
                    self.wordScores = []
                    self.aiJudged = true
                    self.engineBadge = "3 Lớp · Gemini AI"
                    self.recognizedText = ""
                    self.matchScore = 0
                    self.feedbackMessage = fb.isEmpty ? "Chưa nghe thấy bạn phát âm từ này. Hãy đọc to, rõ gần micro nhé!" : fb
                    PronunciationFeedbackPlayer.shared.play(.error)
                    return
                }

                if let rawWords = obj["word_scores"] as? [[String: Any]], !rawWords.isEmpty {
                    let parsedWords = rawWords.compactMap { item -> WordPronunciationScore? in
                        let w = (item["word"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !w.isEmpty else { return nil }
                        let ws = max(0, min(100, (item["score"] as? Int) ?? Int((item["score"] as? Double) ?? 0)))
                        return WordPronunciationScore(word: w, score: ws, note: nil)
                    }
                    if !parsedWords.isEmpty {
                        self.wordScores = parsedWords
                    }
                }

                if let rawIPA = obj["ipa_items"] as? [[String: Any]], !rawIPA.isEmpty {
                    self.phonemeScores = rawIPA.compactMap { item -> PhonemeScoreItem? in
                        let ph = (item["ipa"] as? String ?? "").replacingOccurrences(of: "/", with: "").trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !ph.isEmpty else { return nil }
                        let st = (item["status"] as? String ?? "ok").lowercased()
                        let normSt = (st == "ok" || st == "blur" || st == "wrong") ? st : "blur"
                        let equivScore = normSt == "ok" ? 90 : (normSt == "blur" ? 65 : 30)
                        return PhonemeScoreItem(phoneme: ph, status: normSt, score: equivScore)
                    }
                }

                self.missingEnding = missing.isEmpty ? nil : missing
                self.wrongSoundsSummary = wrongSounds.isEmpty ? nil : wrongSounds
                self.aiPhoneticHeard = heard.isEmpty ? nil : heard
                self.aiTipVi = tip.isEmpty ? nil : tip
                self.aiJudged = true
                self.engineBadge = "3 Lớp · Gemini AI"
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

    private func evaluatePronunciation() {
        missingEnding = nil
        wordDiffs = []
        phonemeScores = []
        wrongSoundsSummary = nil
        let l2 = buildLayer2Context(target: currentTarget)
        wordScores = l2.wordScores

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
    private var interruptionObserver: NSObjectProtocol?

    deinit {
        silenceTimer?.invalidate()
        if let obs = interruptionObserver {
            NotificationCenter.default.removeObserver(obs)
        }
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

        if interruptionObserver == nil {
            interruptionObserver = NotificationCenter.default.addObserver(
                forName: AVAudioSession.interruptionNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                guard let self = self, self.isRecording else { return }
                self.stopAndCommit()
            }
        }
        audioEngine.prepare()
        do {
            try audioEngine.start()
            isRecording = true
            silenceTimer?.invalidate()
            silenceTimer = Timer.scheduledTimer(withTimeInterval: 4.5, repeats: false) { [weak self] _ in
                self?.stopAndCommit()
            }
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
