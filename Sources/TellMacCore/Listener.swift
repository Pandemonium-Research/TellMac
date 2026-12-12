// Speech to text for live listening (Part 3, DECISIONS.md D-008 and D-009): the microphone is
// recorded while the talk key is held, then the clip is transcribed with Apple's SpeechTranscriber.
// The audio stays in memory and is dropped after transcription.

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

@available(macOS 26.0, *)
public final class Listener: @unchecked Sendable {
    public let locale: Locale
    let engine = AVAudioEngine()
    let lock = NSLock()
    var buffers: [AVAudioPCMBuffer] = []
    var recording = false
    var tapInstalled = false

    public init(locale: Locale = Locale(identifier: "en_IN")) { self.locale = locale }

    /// Microphone permission, the speech model, and one warm-up transcription so the first command is fast.
    public func prepare(microphone: Bool = true) async throws {
        if microphone {
            switch AVCaptureDevice.authorizationStatus(for: .audio) {
            case .authorized: break
            case .notDetermined:
                guard await AVCaptureDevice.requestAccess(for: .audio) else { throw ListenerError.microphoneNotAllowed }
            default: throw ListenerError.microphoneNotAllowed
            }
        }
        let transcriber = SpeechTranscriber(locale: locale, preset: .transcription)
        // Apple tracks models per app: reserve the language, then install only if needed (F-011).
        _ = try? await AssetInventory.reserve(locale: locale)
        if await AssetInventory.status(forModules: [transcriber]) != .installed,
           let request = try await AssetInventory.assetInstallationRequest(supporting: [transcriber]) {
            try await request.downloadAndInstall()
        }
        let status = await AssetInventory.status(forModules: [transcriber])
        guard status == .installed else { throw ListenerError.modelUnavailable("\(status)") }
        // Warm up with half a second of silence in the microphone's own format, so the first command is fast.
        let micFormat = microphone ? engine.inputNode.outputFormat(forBus: 0) : AVAudioFormat(standardFormatWithSampleRate: 16000, channels: 1)!
        let frames = AVAudioFrameCount(max(micFormat.sampleRate, 16000) / 2)
        if micFormat.sampleRate > 0, let silence = AVAudioPCMBuffer(pcmFormat: micFormat, frameCapacity: frames) {
            silence.frameLength = frames
            _ = try await transcribe(AudioClip(buffers: [silence]))
        }
    }

    /// Starts keeping microphone audio.
    public func start() throws {
        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0 else { throw ListenerError.noMicrophone }
        if !tapInstalled {
            input.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
                guard let self, let copy = Listener.copy(buffer) else { return }
                self.lock.lock()
                if self.recording { self.buffers.append(copy) }
                self.lock.unlock()
            }
            tapInstalled = true
            engine.prepare()
        }
        lock.lock(); buffers = []; recording = true; lock.unlock()
        try engine.start()
    }

    /// Stops the microphone and returns what was recorded.
    public func stop() -> AudioClip {
        engine.pause()
        lock.lock(); recording = false; let taken = buffers; buffers = []; lock.unlock()
        return AudioClip(buffers: taken)
    }

    /// Transcribes recorded audio with a fresh SpeechTranscriber (63 ms median for a command, F-011).
    public func transcribe(_ clip: AudioClip) async throws -> String {
        let transcriber = SpeechTranscriber(locale: locale, preset: .transcription)
        let analyzer = SpeechAnalyzer(modules: [transcriber])
        guard let target = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: [transcriber]) else {
            throw ListenerError.modelUnavailable("no audio format")
        }
        // Join the microphone's small chunks and convert once: a converter per chunk was slow (about
        // 300 ms per command) and reset the resampler at every chunk boundary (T-009).
        let (stream, input) = AsyncStream<AnalyzerInput>.makeStream()
        if let joined = Listener.join(clip.buffers), let converted = Listener.convert(joined, to: target) {
            input.yield(AnalyzerInput(buffer: converted))
        }
        input.finish()
        let collector = Task { () -> String in
            var finals: [String] = [], last = ""
            for try await result in transcriber.results {
                let text = String(result.text.characters)
                if result.isFinal { finals.append(text) } else { last = text }
            }
            return (finals.isEmpty ? last : finals.joined(separator: " ")).trimmingCharacters(in: .whitespaces)
        }
        if let end = try await analyzer.analyzeSequence(stream) {
            try await analyzer.finalizeAndFinish(through: end)
        } else {
            await analyzer.cancelAndFinishNow()
        }
        return try await collector.value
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
