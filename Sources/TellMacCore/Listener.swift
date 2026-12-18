// Speech to text for live listening (Part 3, DECISIONS.md D-008, D-009, D-010).
//
// While `tellmac listen` runs the microphone stays on, but audio is only kept for the last half-second
// before the talk key goes down (the microphone needs 150–180 ms to start, which cut off first words)
// and while it is held. Audio is recognized while the key is held, so letting go only finishes the
// last part. Nothing is written to disk.

import AVFoundation
import Foundation
import Speech

public enum ListenerError: Error, CustomStringConvertible {
    case microphoneNotAllowed
    case noMicrophone
    case modelUnavailable(String)

    public var description: String {
        switch self {
        case .microphoneNotAllowed:
            return "this terminal app isn't allowed to use the microphone (System Settings > Privacy & Security > Microphone)"
        case .noMicrophone: return "no microphone found"
        case .modelUnavailable(let s): return "Apple's speech model isn't available (\(s))"
        }
    }
}

/// Recorded audio, handed from the microphone to the recognizer once and not touched again.
public struct AudioClip: @unchecked Sendable {
    public let buffers: [AVAudioPCMBuffer]
    public var seconds: Double { buffers.reduce(0.0) { $0 + Double($1.frameLength) / $1.format.sampleRate } }
}

/// What the recognizer heard: its best guess first, then its alternatives.
public struct Heard: Sendable {
    public let candidates: [String]
    public var best: String { candidates.first ?? "" }
    public init(candidates: [String]) { self.candidates = candidates }
}

@available(macOS 26.0, *)
public final class Listener: @unchecked Sendable {
    public let locale: Locale
    let engine = AVAudioEngine()
    let lock = NSLock()
    /// Format the recognizer wants; known after `prepare`.
    var target: AVAudioFormat?

    // Guarded by `lock`. Touched by the microphone's audio thread.
    var preroll: [AVAudioPCMBuffer] = []
    var prerollFrames = 0
    var utterance: Utterance?
    /// Always-on listening (D-014): a recognizer fed all the time, except while a command is being recorded.
    var continuous: Utterance?
    var continuousTasks: [Task<Void, Never>] = []
    /// Seconds of audio kept before a recording starts: 0.5 for the talk key, more while always-on, so a
    /// command spoken straight after the wake word isn't cut off.
    var keepSeconds: Double = 0.5
    /// Speech level tracking, for noticing when someone stops talking: the room's background level is the
    /// quietest fifth of the last 3 s, so it follows the room up as well as down (T-013).
    var noiseFloor: Float = 0.003
    var recentLevels: [Float] = []
    var lastLoudAt: Double = 0

    /// One press of the talk key: a recognizer fed while the key is held.
    final class Utterance: @unchecked Sendable {
        let analyzer: SpeechAnalyzer
        let input: AsyncStream<AnalyzerInput>.Continuation
        let converter: AVAudioConverter
        let target: AVAudioFormat
        let started: Task<Void, Error>
        let collector: Task<Heard, Error>
        var frames = 0

        init(analyzer: SpeechAnalyzer, input: AsyncStream<AnalyzerInput>.Continuation, converter: AVAudioConverter,
             target: AVAudioFormat, started: Task<Void, Error>, collector: Task<Heard, Error>) {
            self.analyzer = analyzer
            self.input = input
            self.converter = converter
            self.target = target
            self.started = started
            self.collector = collector
        }

        /// Converts one microphone chunk, keeping the resampler's state between chunks.
        func feed(_ buffer: AVAudioPCMBuffer, last: Bool = false) {
            frames += Int(buffer.frameLength)
            let capacity = AVAudioFrameCount(Double(buffer.frameLength) * target.sampleRate / buffer.format.sampleRate) + 512
            guard let out = AVAudioPCMBuffer(pcmFormat: target, frameCapacity: capacity) else { return }
            var given = false
            var error: NSError?
            converter.convert(to: out, error: &error) { _, status in
                if given { status.pointee = last ? .endOfStream : .noDataNow; return nil }
                given = true
                status.pointee = .haveData
                return buffer
            }
            if error == nil, out.frameLength > 0 { input.yield(AnalyzerInput(buffer: out)) }
        }
    }

    public init(locale: Locale = Locale(identifier: "en_IN")) { self.locale = locale }

    /// With `live`, the recognizer also reports its running guess while you speak (for the pill's live words);
    /// the final text and its alternatives are the same either way.
    func makeTranscriber(live: Bool = false) -> SpeechTranscriber {
        guard live else { return SpeechTranscriber(locale: locale, preset: .transcriptionWithAlternatives) }
        return SpeechTranscriber(locale: locale, transcriptionOptions: [],
                                 reportingOptions: [.alternativeTranscriptions, .volatileResults], attributeOptions: [])
    }

    /// Microphone permission, the speech model, and one warm-up recognition so the first command is fast.
    /// `progress` hears how far a download of Apple's speech model has got (0…1), for TellMac.app's setup.
    public func prepare(microphone: Bool = true, progress: (@Sendable (Double) -> Void)? = nil) async throws {
        if microphone {
            switch AVCaptureDevice.authorizationStatus(for: .audio) {
            case .authorized: break
            case .notDetermined:
                guard await AVCaptureDevice.requestAccess(for: .audio) else { throw ListenerError.microphoneNotAllowed }
            default: throw ListenerError.microphoneNotAllowed
            }
        }
        let transcriber = makeTranscriber()
        // Apple tracks models per app: reserve the language, then install only if needed (F-011).
        _ = try? await AssetInventory.reserve(locale: locale)
        if await AssetInventory.status(forModules: [transcriber]) != .installed,
           let request = try await AssetInventory.assetInstallationRequest(supporting: [transcriber]) {
            let watcher = progress.map { report in
                Task {
                    while !Task.isCancelled {
                        report(request.progress.fractionCompleted)
                        try? await Task.sleep(for: .milliseconds(200))
                    }
                }
            }
            defer { watcher?.cancel() }
            try await request.downloadAndInstall()
        }
        let status = await AssetInventory.status(forModules: [transcriber])
        guard status == .installed else { throw ListenerError.modelUnavailable("\(status)") }
        guard let format = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: [transcriber]) else {
            throw ListenerError.modelUnavailable("no audio format")
        }
        target = format
        let silenceFormat = AVAudioFormat(standardFormatWithSampleRate: 16000, channels: 1)!
        if let silence = AVAudioPCMBuffer(pcmFormat: silenceFormat, frameCapacity: 8000) {
            silence.frameLength = 8000
            _ = try await transcribe(AudioClip(buffers: [silence]))
        }
    }

    /// Turns the microphone on for the whole session, keeping only the last half-second until a press.
    public func startMicrophone() throws {
        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0 else { throw ListenerError.noMicrophone }
        let rate = format.sampleRate
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
            guard let self, let copy = Listener.copy(buffer) else { return }
            let level = Listener.rms(copy)
            self.lock.lock()
            defer { self.lock.unlock() }
            // Loud means clearly above the room's background.
            self.recentLevels.append(level)
            let window = Int(rate * 3 / Double(max(copy.frameLength, 1)))
            if self.recentLevels.count > window { self.recentLevels.removeFirst(self.recentLevels.count - window) }
            if self.recentLevels.count >= 10 {
                let sorted = self.recentLevels.sorted()
                self.noiseFloor = max(sorted[sorted.count / 5], 0.0005)
            }
            if level > max(self.noiseFloor * 3.2, 0.004) { self.lastLoudAt = ProcessInfo.processInfo.systemUptime }
            let keep = Int(rate * self.keepSeconds)
            if let u = self.utterance {
                u.feed(copy)
            } else {
                self.continuous?.feed(copy)
                self.preroll.append(copy)
                self.prerollFrames += Int(copy.frameLength)
                while self.prerollFrames - Int(self.preroll[0].frameLength) >= keep {
                    self.prerollFrames -= Int(self.preroll.removeFirst().frameLength)
                }
            }
        }
        engine.prepare()
        try engine.start()
    }

    /// Turns the microphone off (TellMac.app's Pause, D-023), so macOS's microphone indicator goes away.
    /// `startMicrophone()` turns it on again.
    public func stopMicrophone() {
        stopContinuous()
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        lock.lock()
        preroll.removeAll()
        prerollFrames = 0
        recentLevels.removeAll()
        lock.unlock()
    }

    /// Key down: start a recognizer and feed it the half-second before the press, then live audio.
    /// `onWords` gets the words heard so far, as they come (the pill's live words, D-017).
    public func begin(prerollSeconds: Double = 0.5, onWords: (@Sendable (String) -> Void)? = nil) throws {
        guard let target else { throw ListenerError.modelUnavailable("not prepared") }
        let micFormat = engine.inputNode.outputFormat(forBus: 0)
        guard let converter = AVAudioConverter(from: micFormat, to: target) else { throw ListenerError.noMicrophone }
        let transcriber = makeTranscriber(live: onWords != nil)
        let analyzer = SpeechAnalyzer(modules: [transcriber])
        let (stream, input) = AsyncStream<AnalyzerInput>.makeStream()
        let started = Task { try await analyzer.start(inputSequence: stream) }
        let collector = Task { try await Listener.collect(transcriber, onWords: onWords) }
        let u = Utterance(analyzer: analyzer, input: input, converter: converter, target: target, started: started, collector: collector)
        lock.lock()
        // Only the last `prerollSeconds` of what was kept.
        var frames = 0, first = preroll.count
        let want = Int(micFormat.sampleRate * prerollSeconds)
        while first > 0, frames < want { first -= 1; frames += Int(preroll[first].frameLength) }
        for b in preroll[first...] { u.feed(b) }
        preroll = []
        prerollFrames = 0
        utterance = u
        lock.unlock()
    }

    /// Key up: finish recognizing. Returns what was heard and how many seconds were recognized.
    public func end() async throws -> (Heard, Double) {
        let micFormat = engine.inputNode.outputFormat(forBus: 0)
        guard let u = takeUtterance(flushing: micFormat) else { return (Heard(candidates: []), 0) }
        let seconds = Double(u.frames) / micFormat.sampleRate
        u.input.finish()
        try await u.started.value
        try await u.analyzer.finalizeAndFinishThroughEndOfInput()
        return (try await u.collector.value, seconds)
    }

    /// Stops feeding the current utterance and flushes what the resampler still holds.
    func takeUtterance(flushing format: AVAudioFormat) -> Utterance? {
        lock.lock()
        defer { lock.unlock() }
        let u = utterance
        utterance = nil
        if let u, let empty = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 1) { u.feed(empty, last: true) }
        return u
    }

    // MARK: Always-on (D-014)

    /// Starts recognizing everything the microphone hears, passing the recognizer's running text (its
    /// best guess so far, updated as speech comes in) to `onText`, to spot a wake word quickly. Nothing
    /// is kept or written anywhere.
    public func startContinuous(onText: @escaping @Sendable (String) -> Void) throws {
        guard let target else { throw ListenerError.modelUnavailable("not prepared") }
        let micFormat = engine.inputNode.outputFormat(forBus: 0)
        guard let converter = AVAudioConverter(from: micFormat, to: target) else { throw ListenerError.noMicrophone }
        let transcriber = SpeechTranscriber(locale: locale, transcriptionOptions: [],
                                            reportingOptions: [.volatileResults, .fastResults], attributeOptions: [])
        let analyzer = SpeechAnalyzer(modules: [transcriber])
        let (stream, input) = AsyncStream<AnalyzerInput>.makeStream()
        let started = Task { try await analyzer.start(inputSequence: stream) }
        let results = Task {
            do {
                for try await result in transcriber.results {
                    let text = String(result.text.characters).trimmingCharacters(in: .whitespaces)
                    if !text.isEmpty { onText(text) }
                }
            } catch {}
        }
        let u = Utterance(analyzer: analyzer, input: input, converter: converter, target: target, started: started,
                          collector: Task { Heard(candidates: []) })
        setContinuous(u, tasks: [results, Task { _ = try? await started.value }])
    }

    public func stopContinuous() {
        guard let (u, tasks) = takeContinuous() else { return }
        u.input.finish()
        Task {
            await u.analyzer.cancelAndFinishNow()
            for t in tasks { t.cancel() }
        }
    }

    public var isContinuous: Bool { lock.lock(); defer { lock.unlock() }; return continuous != nil }

    /// Seconds since the microphone last heard speech-level sound.
    public var secondsSinceSpeech: Double {
        lock.lock(); defer { lock.unlock() }
        return ProcessInfo.processInfo.systemUptime - lastLoudAt
    }

    /// How loud the microphone is now compared with the room: 0 at the room's level, 1 at about 20 times it
    /// (loud speech), on a log scale. For the panel's wave (D-017).
    public var loudness: Float {
        lock.lock(); defer { lock.unlock() }
        guard let level = recentLevels.last else { return 0 }
        let ratio = level / max(noiseFloor, 0.0005)
        return max(0, min(1, log10(max(ratio, 1)) / log10(20)))
    }

    /// How much audio to keep before a recording starts (see `keepSeconds`).
    public func setKeepSeconds(_ seconds: Double) { lock.lock(); keepSeconds = seconds; lock.unlock() }

    static func rms(_ buffer: AVAudioPCMBuffer) -> Float {
        let n = Int(buffer.frameLength)
        guard n > 0 else { return 0 }
        var sum: Float = 0
        if let d = buffer.floatChannelData?[0] { for i in 0..<n { sum += d[i] * d[i] } }
        else if let d = buffer.int16ChannelData?[0] { for i in 0..<n { let v = Float(d[i]) / 32768; sum += v * v } }
        return (sum / Float(n)).squareRoot()
    }

    func setContinuous(_ u: Utterance, tasks: [Task<Void, Never>]) {
        lock.lock(); defer { lock.unlock() }
        continuous = u
        continuousTasks = tasks
    }

    func takeContinuous() -> (Utterance, [Task<Void, Never>])? {
        lock.lock(); defer { lock.unlock() }
        guard let u = continuous else { return nil }
        let tasks = continuousTasks
        continuous = nil
        continuousTasks = []
        return (u, tasks)
    }

    /// Recognizes a whole clip at once (files, tests). With `onWords`, through the live recognizer, as the pill's
    /// live words use it.
    public func transcribe(_ clip: AudioClip, onWords: (@Sendable (String) -> Void)? = nil) async throws -> Heard {
        let transcriber = makeTranscriber(live: onWords != nil)
        let analyzer = SpeechAnalyzer(modules: [transcriber])
        guard let target = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: [transcriber]) else {
            throw ListenerError.modelUnavailable("no audio format")
        }
        let (stream, input) = AsyncStream<AnalyzerInput>.makeStream()
        if let joined = Listener.join(clip.buffers), let converted = Listener.convert(joined, to: target) {
            input.yield(AnalyzerInput(buffer: converted))
        }
        input.finish()
        let collector = Task { try await Listener.collect(transcriber, onWords: onWords) }
        if let end = try await analyzer.analyzeSequence(stream) {
            try await analyzer.finalizeAndFinish(through: end)
        } else {
            await analyzer.cancelAndFinishNow()
        }
        return try await collector.value
    }

    /// The best text, then the recognizer's alternatives when the command was one stretch of speech.
    static func collect(_ transcriber: SpeechTranscriber, onWords: (@Sendable (String) -> Void)? = nil) async throws -> Heard {
        var finals: [(String, [String])] = []
        var last = ""
        for try await result in transcriber.results {
            let text = String(result.text.characters).trimmingCharacters(in: .whitespaces)
            if result.isFinal {
                finals.append((text, result.alternatives.map { String($0.characters).trimmingCharacters(in: .whitespaces) }))
                last = ""
            } else {
                last = text
            }
            // Everything so far: the finished stretches, then the one still being heard.
            if let onWords {
                onWords((finals.map(\.0) + [last]).joined(separator: " ").trimmingCharacters(in: .whitespaces))
            }
        }
        let best = finals.isEmpty ? last : finals.map(\.0).joined(separator: " ").trimmingCharacters(in: .whitespaces)
        var candidates = best.isEmpty ? [] : [best]
        if finals.count == 1 {
            for alt in finals[0].1 where !alt.isEmpty && !candidates.contains(alt) { candidates.append(alt) }
        }
        return Heard(candidates: candidates)
    }

    /// Reads an audio file into buffers, for testing the same path without a microphone.
    public static func read(_ url: URL) throws -> AudioClip {
        let file = try AVAudioFile(forReading: url)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length)) else { return AudioClip(buffers: []) }
        try file.read(into: buffer)
        return AudioClip(buffers: [buffer])
    }

    /// One buffer holding all the given buffers, which share a format.
    static func join(_ buffers: [AVAudioPCMBuffer]) -> AVAudioPCMBuffer? {
        guard let first = buffers.first else { return nil }
        if buffers.count == 1 { return first }
        let total = buffers.reduce(0) { $0 + Int($1.frameLength) }
        guard let out = AVAudioPCMBuffer(pcmFormat: first.format, frameCapacity: AVAudioFrameCount(total)) else { return nil }
        let channels = Int(first.format.channelCount)
        var offset = 0
        for b in buffers where b.format == first.format {
            let n = Int(b.frameLength)
            if let src = b.floatChannelData, let dst = out.floatChannelData {
                for c in 0..<channels { (dst[c] + offset).update(from: src[c], count: n) }
            } else if let src = b.int16ChannelData, let dst = out.int16ChannelData {
                for c in 0..<channels { (dst[c] + offset).update(from: src[c], count: n) }
            }
            offset += n
        }
        out.frameLength = AVAudioFrameCount(offset)
        return out
    }

    static func copy(_ buffer: AVAudioPCMBuffer) -> AVAudioPCMBuffer? {
        guard let out = AVAudioPCMBuffer(pcmFormat: buffer.format, frameCapacity: buffer.frameLength) else { return nil }
        out.frameLength = buffer.frameLength
        let channels = Int(buffer.format.channelCount), frames = Int(buffer.frameLength)
        if let src = buffer.floatChannelData, let dst = out.floatChannelData {
            for c in 0..<channels { dst[c].update(from: src[c], count: frames) }
        } else if let src = buffer.int16ChannelData, let dst = out.int16ChannelData {
            for c in 0..<channels { dst[c].update(from: src[c], count: frames) }
        } else {
            return nil
        }
        return out
    }

    static func convert(_ buffer: AVAudioPCMBuffer, to format: AVAudioFormat) -> AVAudioPCMBuffer? {
        if buffer.format == format { return buffer }
        guard let converter = AVAudioConverter(from: buffer.format, to: format) else { return nil }
        let capacity = AVAudioFrameCount(Double(buffer.frameLength) * format.sampleRate / buffer.format.sampleRate) + 256
        guard let out = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: capacity) else { return nil }
        var given = false
        var error: NSError?
        converter.convert(to: out, error: &error) { _, status in
            if given { status.pointee = .endOfStream; return nil }
            given = true
            status.pointee = .haveData
            return buffer
        }
        return error == nil ? out : nil
    }
}
