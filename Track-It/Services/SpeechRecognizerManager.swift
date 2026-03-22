import AVFoundation
import Foundation
import Speech
import Combine

@MainActor
final class SpeechRecognizerManager: ObservableObject {
    @Published var transcript: String = ""
    @Published var isRecording: Bool = false
    @Published var errorMessage: String?

    private let audioEngine = AVAudioEngine()
    private let speechRecognizer = SFSpeechRecognizer(locale: Locale.current)
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private var silenceTimer: Timer?
    private var lastSpeechDetectedAt: Date?
    private var lastTranscriptSnapshot: String = ""
    private var lastAudioActivityUpdateAt: Date?
    private var lastPublishedTranscriptNormalized: String = ""

    @MainActor deinit {
        silenceTimer?.invalidate()

        if audioEngine.isRunning {
            audioEngine.stop()
            audioEngine.inputNode.removeTap(onBus: 0)
        }

        recognitionRequest?.endAudio()
        recognitionTask?.cancel()
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    func requestPermissionsIfNeeded() async -> Bool {
        let speechGranted = await requestSpeechAuthorization()
        let micGranted = await requestMicrophonePermission()

        if !speechGranted || !micGranted {
            errorMessage = "Speech or microphone permission is not granted."
        } else {
            errorMessage = nil
        }

        return speechGranted && micGranted
    }

    func startRecording() {
        guard !isRecording else { return }
        guard let speechRecognizer, speechRecognizer.isAvailable else {
            errorMessage = "Speech recognizer is currently unavailable."
            return
        }

        do {
            stopRecording()
            try configureAudioSession()
            try startRecognitionPipeline(with: speechRecognizer)
            errorMessage = nil
            isRecording = true
            lastSpeechDetectedAt = Date()
            lastTranscriptSnapshot = ""
            lastAudioActivityUpdateAt = Date()
            startSilenceMonitoring()
        } catch {
            errorMessage = "Unable to start voice capture. Try again."
            stopRecording()
        }
    }

    func stopRecording() {
        silenceTimer?.invalidate()
        silenceTimer = nil

        if audioEngine.isRunning {
            audioEngine.stop()
            audioEngine.inputNode.removeTap(onBus: 0)
        }

        recognitionRequest?.endAudio()
        recognitionTask?.cancel()
        recognitionTask = nil
        recognitionRequest = nil
        lastSpeechDetectedAt = nil
        lastTranscriptSnapshot = ""
        lastAudioActivityUpdateAt = nil
        lastPublishedTranscriptNormalized = ""
        isRecording = false

        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func configureAudioSession() throws {
        let audioSession = AVAudioSession.sharedInstance()
        try audioSession.setCategory(.playAndRecord, mode: .measurement, options: [.duckOthers, .defaultToSpeaker])
        try audioSession.setActive(true, options: .notifyOthersOnDeactivation)
    }

    private func startRecognitionPipeline(with recognizer: SFSpeechRecognizer) throws {
        recognitionRequest = SFSpeechAudioBufferRecognitionRequest()
        guard let recognitionRequest else {
            throw NSError(domain: "Speech", code: -1)
        }

        recognitionRequest.shouldReportPartialResults = true
        recognitionRequest.taskHint = .dictation

        let currentRequest = recognitionRequest

        let inputNode = audioEngine.inputNode
        let format = inputNode.outputFormat(forBus: 0)
        inputNode.removeTap(onBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
            currentRequest.append(buffer)

            guard let self else { return }
            guard Self.hasSpeechEnergy(in: buffer) else { return }

            Task { @MainActor in
                self.markSpeechActivityFromAudio()
            }
        }

        audioEngine.prepare()
        try audioEngine.start()

        recognitionTask = recognizer.recognitionTask(with: recognitionRequest) { [weak self] result, error in
            guard let self else { return }

            Task { @MainActor in
                if let result {
                    let rawTranscript = result.bestTranscription.formattedString
                    let latestTranscript = rawTranscript.trimmingCharacters(in: .whitespacesAndNewlines)
                    let normalizedTranscript = latestTranscript.lowercased()

                    if normalizedTranscript != self.lastPublishedTranscriptNormalized {
                        self.transcript = rawTranscript
                        self.lastPublishedTranscriptNormalized = normalizedTranscript
                    }

                    if !latestTranscript.isEmpty, latestTranscript != self.lastTranscriptSnapshot {
                        self.lastSpeechDetectedAt = Date()
                        self.lastTranscriptSnapshot = latestTranscript
                    }

                    if result.isFinal {
                        self.stopRecording()
                    }
                }

                if error != nil {
                    self.errorMessage = "Voice capture ended."
                    self.stopRecording()
                }
            }
        }
    }

    func clearTranscript() {
        transcript = ""
        lastTranscriptSnapshot = ""
        lastPublishedTranscriptNormalized = ""
    }

    private func markSpeechActivityFromAudio() {
        let now = Date()
        if let lastAudioActivityUpdateAt, now.timeIntervalSince(lastAudioActivityUpdateAt) < 0.2 {
            return
        }

        lastSpeechDetectedAt = now
        lastAudioActivityUpdateAt = now
    }

    private static func hasSpeechEnergy(in buffer: AVAudioPCMBuffer) -> Bool {
        guard let channelData = buffer.floatChannelData else { return false }
        let channel = channelData[0]
        let frameLength = Int(buffer.frameLength)
        guard frameLength > 0 else { return false }

        var sum: Float = 0
        for i in 0..<frameLength {
            let sample = channel[i]
            sum += sample * sample
        }

        let rms = sqrt(sum / Float(frameLength))
        return rms > 0.008
    }

    private func startSilenceMonitoring() {
        silenceTimer?.invalidate()
        silenceTimer = Timer.scheduledTimer(withTimeInterval: 0.4, repeats: true) { [weak self] _ in
            guard let self else { return }
            guard self.isRecording else { return }
            guard let lastSpeechDetectedAt = self.lastSpeechDetectedAt else { return }

            if Date().timeIntervalSince(lastSpeechDetectedAt) >= 3.0 {
                self.errorMessage = "Stopped after 3 seconds of silence."
                self.stopRecording()
            }
        }
    }

    private func requestSpeechAuthorization() async -> Bool {
        await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status == .authorized)
            }
        }
    }

    private func requestMicrophonePermission() async -> Bool {
        await withCheckedContinuation { continuation in
            AVAudioSession.sharedInstance().requestRecordPermission { granted in
                continuation.resume(returning: granted)
            }
        }
    }
}

