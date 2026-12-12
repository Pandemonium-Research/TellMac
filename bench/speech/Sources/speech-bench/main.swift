// speech-bench: compares speech engines on TellMac's own commands (TESTS.md T-008, DECISIONS.md D-005).
//
//   speech-bench run --engine <name> --set <folder> [--limit N]   transcribe, match, score; one engine per process
//   speech-bench summary <results folder>                         a table of every results file
//   speech-bench record [--out <folder>]                          record your own voice (run it in Terminal)
//
// A set is a folder with manifest.tsv lines: file <tab> command id <tab> the sentence said.
// Models are kept in ~/Library/Caches/TellMac/models. Results go to ~/Library/Caches/TellMac/speech-tests/results.

import AVFoundation
import FluidAudio
import Foundation
import Speech
import TellMacCore
import WhisperKit

let home = FileManager.default.homeDirectoryForCurrentUser
let modelsDir = home.appendingPathComponent("Library/Caches/TellMac/models")
let testsDir = home.appendingPathComponent("Library/Caches/TellMac/speech-tests")

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(1)
}

func now() -> Double { Double(DispatchTime.now().uptimeNanoseconds) / 1e6 }  // milliseconds

func peakMemoryMB() -> Double {
    var usage = rusage()
    getrusage(RUSAGE_SELF, &usage)
    return Double(usage.ru_maxrss) / 1_048_576  // bytes on macOS
}

func folderSizeMB(_ url: URL) -> Double {
    guard let files = FileManager.default.enumerator(at: url, includingPropertiesForKeys: [.fileSizeKey]) else { return 0 }
    var total = 0
    for case let f as URL in files { total += (try? f.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0 }
    return Double(total) / 1e6
}

/// 16 kHz mono Float samples of a file.
func samples16k(_ url: URL) throws -> [Float] {
    let file = try AVAudioFile(forReading: url)
    let target = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 16000, channels: 1, interleaved: false)!
    guard let input = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length)) else { return [] }
    try file.read(into: input)
    if file.processingFormat == target { return Array(UnsafeBufferPointer(start: input.floatChannelData![0], count: Int(input.frameLength))) }
    let converter = AVAudioConverter(from: file.processingFormat, to: target)!
    let capacity = AVAudioFrameCount(Double(input.frameLength) * 16000 / file.processingFormat.sampleRate) + 1024
    let output = AVAudioPCMBuffer(pcmFormat: target, frameCapacity: capacity)!
    var given = false
    var error: NSError?
    converter.convert(to: output, error: &error) { _, status in
        if given { status.pointee = .endOfStream; return nil }
        given = true
        status.pointee = .haveData
        return input
    }
    if let error { throw error }
    return Array(UnsafeBufferPointer(start: output.floatChannelData![0], count: Int(output.frameLength)))
}

// MARK: - Engines

protocol Engine: AnyObject {
    var name: String { get }
    /// Loads (and on first use downloads) the model.
    func load() async throws
    func transcribe(_ url: URL) async throws -> String
    /// For streaming engines: time spent after the last audio arrived, for the last file.
    var lastFinishMs: Double? { get }
    /// Per-file setup a live app would do once (Apple: setting the custom vocabulary), for the last file.
    var lastSetupMs: Double? { get }
}

extension Engine {
    var lastFinishMs: Double? { nil }
    var lastSetupMs: Double? { nil }
}

/// Apple's SpeechTranscriber or DictationTranscriber, optionally with the command phrases as custom vocabulary.
final class AppleEngine: Engine {
    enum Kind { case speech, dictation }
    let name: String
    let kind: Kind
    let vocabulary: [String]?
    let locale = Locale(identifier: "en_IN")
    var lastSetupMs: Double?

    init(name: String, kind: Kind, vocabulary: [String]?) {
        self.name = name
        self.kind = kind
        self.vocabulary = vocabulary
    }

    func modules() -> (any SpeechModule, AsyncThrowingStream<String, Error>) {
        // Keeps the final results, or else the last one: DictationTranscriber's short-dictation preset
        // reports its only result with isFinal == false (F-011).
        func texts<S: AsyncSequence & Sendable>(_ results: S, _ text: @escaping @Sendable (S.Element) -> (String, Bool)) -> AsyncThrowingStream<String, Error> {
            AsyncThrowingStream { c in
                Task {
                    var finals: [String] = [], last = ""
                    do {
                        for try await r in results { let (t, isFinal) = text(r); if isFinal { finals.append(t) } else { last = t } }
                        c.yield(finals.isEmpty ? last : finals.joined(separator: " "))
                        c.finish()
                    } catch { c.finish(throwing: error) }
                }
            }
        }
        switch kind {
        case .speech:
            let t = SpeechTranscriber(locale: locale, preset: .transcription)
            return (t, texts(t.results) { (String($0.text.characters), $0.isFinal) })
        case .dictation:
            let t = DictationTranscriber(locale: locale, preset: .shortDictation)
            return (t, texts(t.results) { (String($0.text.characters), $0.isFinal) })
        }
    }

    func load() async throws {
        // Apple tracks speech models per app: each program reserves its language, then asks for the
        // model, which macOS fetches only if no copy is on the Mac yet (F-011).
        let (module, _) = modules()
        _ = try await AssetInventory.reserve(locale: locale)
        if await AssetInventory.status(forModules: [module]) != .installed,
           let request = try await AssetInventory.assetInstallationRequest(supporting: [module]) {
            try await request.downloadAndInstall()
        }
        let status = await AssetInventory.status(forModules: [module])
        guard status == .installed else { throw NSError(domain: "speech-bench", code: 1, userInfo: [NSLocalizedDescriptionKey: "Apple model not installed (\(status))"]) }
    }

    func transcribe(_ url: URL) async throws -> String {
        let (module, texts) = modules()
        let analyzer = SpeechAnalyzer(modules: [module])
        if let vocabulary {
            let t0 = now()
            let context = AnalysisContext()
            context.contextualStrings = [.general: vocabulary]
            try await analyzer.setContext(context)
            lastSetupMs = now() - t0
        }
        let file = try AVAudioFile(forReading: url)
        let collector = Task { var all: [String] = []; for try await t in texts { all.append(t) }; return all.joined(separator: " ") }
        try await analyzer.start(inputAudioFile: file, finishAfterFile: true)
        return try await collector.value
    }
}

/// Parakeet TDT (batch) through FluidAudio.
final class ParakeetEngine: Engine {
    let name = "parakeet-v2"
    var manager: AsrManager?

    func load() async throws {
        let models = try await AsrModels.downloadAndLoad(to: modelsDir.appendingPathComponent("parakeet-tdt-0.6b-v2"), version: .v2)
        let m = AsrManager(config: .default)
        try await m.loadModels(models)
        manager = m
    }

    func transcribe(_ url: URL) async throws -> String {
        var state = TdtDecoderState.make()
        return try await manager!.transcribe(samples16k(url), decoderState: &state).text
    }
}

/// Parakeet EOU 120M (streaming, with end-of-utterance detection) through FluidAudio.
final class ParakeetEouEngine: Engine {
    let name = "parakeet-eou"
    var manager: StreamingEouAsrManager?
    var lastFinishMs: Double?

    func load() async throws {
        let m = StreamingEouAsrManager(chunkSize: .ms160)
        try await m.loadModels(to: modelsDir.appendingPathComponent("parakeet-eou-120m"))
        manager = m
    }

    func transcribe(_ url: URL) async throws -> String {
        guard let m = manager else { return "" }
        await m.reset()
        // A microphone has silence around speech; this streaming model needs it to warm up and to finish
        // the last word (F-011). macOS's voice files have none, so 0.3 s is added before and 0.6 s after.
        let speech = try samples16k(url)
        let before = [Float](repeating: 0, count: 4800), after = [Float](repeating: 0, count: 9600)
        let format = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 16000, channels: 1, interleaved: false)!
        func feed(_ samples: [Float]) async throws {
            // 160 ms at a time, as a microphone would deliver it.
            var i = 0
            while i < samples.count {
                let n = min(2560, samples.count - i)
                let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(n))!
                buffer.frameLength = AVAudioFrameCount(n)
                for k in 0..<n { buffer.floatChannelData![0][k] = samples[i + k] }
                _ = try await m.process(audioBuffer: buffer)
                i += n
            }
        }
        try await feed(before + speech)
        // Time from the end of speech: the trailing silence plus finishing.
        let t0 = now()
        try await feed(after)
        let text = try await m.finish()
        lastFinishMs = now() - t0
        return text
    }
}

/// Whisper through WhisperKit.
final class WhisperEngine: Engine {
    let name: String
    let model: String
    var kit: WhisperKit?

    init(name: String, model: String) {
        self.name = name
        self.model = model
    }

    func load() async throws {
        let config = WhisperKitConfig(model: model, downloadBase: modelsDir.appendingPathComponent("whisperkit"),
                                      verbose: false, logLevel: .error, prewarm: false, load: true, download: true)
        kit = try await WhisperKit(config)
    }

    func transcribe(_ url: URL) async throws -> String {
        let options = DecodingOptions(language: "en", temperature: 0, skipSpecialTokens: true, withoutTimestamps: true)
        let results = try await kit!.transcribe(audioPath: url.path, decodeOptions: options)
        return results.map(\.text).joined(separator: " ").trimmingCharacters(in: .whitespaces)
    }
}

func vocabulary(_ catalog: Catalog, apps: [String]) -> [String] {
    var out: [String] = []
    for c in catalog.commands {
        for phrase in c.say {
            if let first = try? Phrase.expand(phrase).first, Phrase.slots(in: first).isEmpty { out.append(first) }
        }
    }
    out += apps + Array(catalog.websites.keys) + Array(catalog.searchEngines.keys)
    var seen = Set<String>()
    return out.filter { seen.insert($0.lowercased()).inserted }
}

func makeEngine(_ name: String, catalog: Catalog, apps: [String]) -> Engine {
    switch name {
    case "apple-speech": return AppleEngine(name: name, kind: .speech, vocabulary: nil)
    case "apple-dictation": return AppleEngine(name: name, kind: .dictation, vocabulary: nil)
    case "apple-dictation-vocab": return AppleEngine(name: name, kind: .dictation, vocabulary: vocabulary(catalog, apps: apps))
    case "parakeet-v2": return ParakeetEngine()
    case "parakeet-eou": return ParakeetEouEngine()
    case "whisper-base.en": return WhisperEngine(name: name, model: "openai_whisper-base.en")
    case "whisper-small.en": return WhisperEngine(name: name, model: "openai_whisper-small.en")
    case "whisper-large-v3-turbo": return WhisperEngine(name: name, model: "openai_whisper-large-v3-v20240930_turbo_632MB")
    default: fail("Unknown engine \(name)")
    }
}

// MARK: - Scoring

/// Words for scoring: matcher normalization, with spoken numbers written as digits.
func scoringWords(_ text: String) -> [String] {
    Matcher.normalize(text).map { Numbers.parse($0).map(String.init) ?? $0 }
}

/// Word errors (substitutions + deletions + insertions) against the reference.
func wordErrors(_ hyp: [String], _ ref: [String]) -> Int {
    if ref.isEmpty { return hyp.count }
    var row = Array(0...hyp.count)
    for i in 1...ref.count {
        var next = [i] + Array(repeating: 0, count: hyp.count)
        for j in stride(from: 1, through: hyp.count, by: 1) {
            next[j] = min(row[j] + 1, next[j - 1] + 1, row[j - 1] + (ref[i - 1] == hyp[j - 1] ? 0 : 1))
        }
        row = next
    }
    return row[hyp.count]
}

func sameSlots(_ got: [String: String], _ want: [String: String]) -> Bool {
    guard Set(got.keys) == Set(want.keys) else { return false }
    return want.allSatisfy { scoringWords(got[$0.key] ?? "") == scoringWords($0.value) }
}

struct Item { let file: URL; let id: String; let text: String }

func loadSet(_ dir: URL) -> [Item] {
    guard let manifest = try? String(contentsOf: dir.appendingPathComponent("manifest.tsv"), encoding: .utf8) else {
        fail("No manifest.tsv in \(dir.path)")
    }
    return manifest.split(separator: "\n").compactMap { line in
        let f = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
        return f.count >= 3 ? Item(file: dir.appendingPathComponent(f[0]), id: f[1], text: f[2]) : nil
    }
}

func run(_ args: [String]) async {
    var engineName = "", setPath = "", limit = Int.max
    var i = 0
    while i < args.count {
        switch args[i] {
        case "--engine": engineName = args[i + 1]; i += 1
        case "--set": setPath = args[i + 1]; i += 1
        case "--limit": limit = Int(args[i + 1]) ?? limit; i += 1
        default: fail("Unknown option \(args[i])")
        }
        i += 1
    }
    let catalog = try! Catalog.bundled()
    let apps = Discovery.apps().map(\.name)
    let values = Samples.slotValues(catalog: catalog, apps: apps)
    let samples = Dictionary(uniqueKeysWithValues: Samples.all(catalog).map { ($0.commandID, $0) })
    let matcher = Matcher(catalog: catalog)
    let setDir = URL(fileURLWithPath: setPath)
    let items = Array(loadSet(setDir).prefix(limit))
    let engine = makeEngine(engineName, catalog: catalog, apps: apps)

    let t0 = now()
    do { try await engine.load() } catch { fail("\(engineName): couldn't load: \(error)") }
    let loadMs = now() - t0

    let setName = setDir.lastPathComponent
    let resultsDir = testsDir.appendingPathComponent("results")
    try? FileManager.default.createDirectory(at: resultsDir, withIntermediateDirectories: true)
    var rows = ["file\texpected\tgot\tcommand_ok\tslots_ok\tword_errors\tref_words\tms\tfinish_ms\theard\tsaid"]
    var commandOK = 0, slotsOK = 0, errors = 0, words = 0
    var times: [Double] = [], finishes: [Double] = [], setups: [Double] = []
    for item in items {
        let start = now()
        var heard = ""
        do { heard = try await engine.transcribe(item.file) } catch { heard = "" ; FileHandle.standardError.write(Data("\(item.file.lastPathComponent): \(error)\n".utf8)) }
        let ms = now() - start
        let m = matcher.match(heard, values: values)
        let okCommand = m?.command.id == item.id
        let okSlots = okCommand && sameSlots(m?.slots ?? [:], samples[item.id]?.slots ?? [:])
        let ref = scoringWords(item.text), hyp = scoringWords(heard)
        let e = wordErrors(hyp, ref)
        commandOK += okCommand ? 1 : 0; slotsOK += okSlots ? 1 : 0; errors += e; words += ref.count
        times.append(ms)
        if let f = engine.lastFinishMs { finishes.append(f) }
        if let s = engine.lastSetupMs { setups.append(s) }
        rows.append([item.file.lastPathComponent, item.id, m?.command.id ?? "-", okCommand ? "1" : "0", okSlots ? "1" : "0",
                     String(e), String(ref.count), String(format: "%.0f", ms), engine.lastFinishMs.map { String(format: "%.0f", $0) } ?? "",
                     heard.replacingOccurrences(of: "\t", with: " "), item.text].joined(separator: "\t"))
    }
    let out = resultsDir.appendingPathComponent("\(setName)__\(engineName).tsv")
    try? (rows.joined(separator: "\n") + "\n").write(to: out, atomically: true, encoding: .utf8)

    func median(_ v: [Double]) -> Double { v.isEmpty ? 0 : v.sorted()[v.count / 2] }
    func p90(_ v: [Double]) -> Double { v.isEmpty ? 0 : v.sorted()[min(v.count - 1, Int(Double(v.count) * 0.9))] }
    let n = Double(max(items.count, 1))
    var summary = [
        "engine": engineName, "set": setName, "files": "\(items.count)",
        "command_ok_pct": String(format: "%.1f", Double(commandOK) / n * 100),
        "slots_ok_pct": String(format: "%.1f", Double(slotsOK) / n * 100),
        "wer_pct": String(format: "%.1f", Double(errors) / Double(max(words, 1)) * 100),
        "median_ms": String(format: "%.0f", median(times)), "p90_ms": String(format: "%.0f", p90(times)),
        "first_ms": String(format: "%.0f", times.first ?? 0), "load_ms": String(format: "%.0f", loadMs),
        "peak_mb": String(format: "%.0f", peakMemoryMB()),
    ]
    if !finishes.isEmpty { summary["median_finish_ms"] = String(format: "%.0f", median(finishes)) }
    if !setups.isEmpty {
        summary["median_setup_ms"] = String(format: "%.0f", median(setups))
        summary["vocabulary_size"] = "\((engine as? AppleEngine)?.vocabulary?.count ?? 0)"
    }
    let json = try! JSONSerialization.data(withJSONObject: summary, options: [.sortedKeys])
    try? json.write(to: resultsDir.appendingPathComponent("\(setName)__\(engineName).json"))
    print(String(data: json, encoding: .utf8)!)
}

func summary(_ args: [String]) {
    let dir = URL(fileURLWithPath: args.first ?? testsDir.appendingPathComponent("results").path)
    let files = ((try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []).filter { $0.pathExtension == "json" }
    let cols = ["set", "engine", "files", "command_ok_pct", "slots_ok_pct", "wer_pct", "median_ms", "p90_ms", "first_ms", "median_finish_ms", "median_setup_ms", "load_ms", "peak_mb"]
    print(cols.joined(separator: "\t"))
    let rows = files.compactMap { (try? JSONSerialization.jsonObject(with: Data(contentsOf: $0))) as? [String: String] }
        .sorted { ($0["set"] ?? "", $0["engine"] ?? "") < ($1["set"] ?? "", $1["engine"] ?? "") }
    for r in rows { print(cols.map { r[$0] ?? "" }.joined(separator: "\t")) }
}

// MARK: - Recording your own voice

/// Loudest sample of a recording, in dBFS (-99 for silence).
func peakDB(_ url: URL) -> Double {
    guard let samples = try? samples16k(url), let peak = samples.map({ abs($0) }).max(), peak > 0 else { return -99 }
    return 20 * log10(Double(peak))
}

func record(_ args: [String]) async {
    let out = args.count >= 2 && args[0] == "--out" ? URL(fileURLWithPath: args[1]) : testsDir.appendingPathComponent("voice")
    try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)

    // Without microphone access macOS records silence instead of failing, so check first (F-011).
    switch AVCaptureDevice.authorizationStatus(for: .audio) {
    case .authorized: break
    case .notDetermined:
        print("macOS will now ask whether this terminal may use the microphone. Please allow it.")
        guard await AVCaptureDevice.requestAccess(for: .audio) else { fail("Microphone access was not allowed, so nothing can be recorded.") }
    default:
        fail("""
            This terminal app isn't allowed to use the microphone, so recordings would be silent.
            Switch it on in System Settings > Privacy & Security > Microphone, quit and reopen the terminal, then run this again.
            """)
    }
    let microphone = AVCaptureDevice.default(for: .audio)?.localizedName ?? "unknown"

    let catalog = try! Catalog.bundled()
    let all = Samples.all(catalog)
    let chosen = stride(from: 0, to: all.count, by: 5).map { all[$0] }  // every 5th command: 32 sentences
    print("""
        TellMac voice recording: \(chosen.count) short sentences, about 3 minutes. Microphone: \(microphone).
        For each one: press Return, say the sentence in your normal voice, then press Return again.
        Type s and Return to skip one, q and Return to stop. Recordings stay in \(out.path).

        """)
    var manifest: [String] = []
    let settings: [String: Any] = [AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: 16000, AVNumberOfChannelsKey: 1,
                                   AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false, AVLinearPCMIsBigEndianKey: false]
    sentences: for (n, sample) in chosen.enumerated() {
        while true {
            print("[\(n + 1)/\(chosen.count)] Say: \"\(sample.text)\"   (Return to start)", terminator: "")
            let answer = readLine() ?? "q"
            if answer == "q" { break sentences }
            if answer == "s" { continue sentences }
            let file = out.appendingPathComponent("\(sample.commandID).wav")
            guard let recorder = try? AVAudioRecorder(url: file, settings: settings), recorder.record() else {
                print("  Couldn't start recording."); break sentences
            }
            print("  ● recording… (Return to stop)", terminator: "")
            _ = readLine()
            recorder.stop()
            let peak = peakDB(file)
            if peak < -50 {
                print(String(format: "  No sound was recorded (loudest %.0f dB). Check the microphone; let's try that one again.", peak))
                continue
            }
            manifest.append("\(file.lastPathComponent)\t\(sample.commandID)\t\(sample.text)")
            print(String(format: "  saved (loudest %.0f dB)", peak))
            continue sentences
        }
    }
    try? (manifest.joined(separator: "\n") + "\n").write(to: out.appendingPathComponent("manifest.tsv"), atomically: true, encoding: .utf8)
    print("\nDone: \(manifest.count) recordings in \(out.path)")
}

// MARK: - Main

let args = Array(CommandLine.arguments.dropFirst())
switch args.first {
case "run": await run(Array(args.dropFirst()))
case "summary": summary(Array(args.dropFirst()))
case "record": await record(Array(args.dropFirst()))
case "models": print(String(format: "models folder: %.0f MB", folderSizeMB(modelsDir)))
default: print("Usage: speech-bench run --engine <name> --set <folder> [--limit N] | summary [folder] | record | models")
}
