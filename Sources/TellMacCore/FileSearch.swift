// Finding a file by a spoken name (D-010): "open Jane Kennet Academic CV in Downloads" should find
// Jane_Kenneth_Academic_CV.pdf. Only the user's own folders are searched, two levels deep.

import Foundation

public enum FileSearch {
    public struct Found: Sendable { public let url: URL; public let score: Double }

    /// The folders searched when none is named: Desktop, Documents, Downloads and iCloud Drive.
    public static var defaultFolders: [URL] {
        let home = FileManager.default.homeDirectoryForCurrentUser
        return ["Desktop", "Documents", "Downloads", "Library/Mobile Documents/com~apple~CloudDocs"].map { home.appendingPathComponent($0) }
    }

    /// A spoken folder name ("downloads", "icloud drive") as a folder.
    public static func folder(named spoken: String) -> URL? {
        let home = FileManager.default.homeDirectoryForCurrentUser
        switch Matcher.normalize(spoken).joined(separator: " ") {
        case "downloads", "download": return home.appendingPathComponent("Downloads")
        case "documents", "document": return home.appendingPathComponent("Documents")
        case "desktop": return home.appendingPathComponent("Desktop")
        case "icloud drive", "icloud", "i cloud drive", "i cloud": return home.appendingPathComponent("Library/Mobile Documents/com~apple~CloudDocs")
        case "home", "home folder": return home
        default: return nil
        }
    }

    /// Words in a file name: "Jane_Kenneth_AcademicCV-2025.pdf" → jane kenneth academic cv 2025 pdf.
    public static func words(ofFileName name: String) -> [String] {
        var out: [String] = []
        var current = ""
        var previous: Character?
        func flush() { if !current.isEmpty { out.append(current.lowercased()); current = "" } }
        for ch in name {
            if !(ch.isLetter || ch.isNumber) { flush(); previous = nil; continue }
            if let p = previous, (p.isLowercase && ch.isUppercase) || (p.isLetter != ch.isLetter) { flush() }
            current.append(ch)
            previous = ch
        }
        flush()
        return out
    }

    static let ignoredWords: Set<String> = ["the", "my", "a", "an", "file", "document", "called", "named"]

    /// How well a spoken name fits a file name, from 0 to 1: the average, over the spoken words, of
    /// each word's best likeness to a word in the file name.
    public static func score(query: String, fileName: String) -> Double {
        let spoken = Matcher.normalize(query).flatMap { words(ofFileName: $0) }.filter { !ignoredWords.contains($0) }
        let name = words(ofFileName: fileName)
        guard !spoken.isEmpty, !name.isEmpty else { return 0 }
        let total = spoken.reduce(0.0) { sum, q in sum + (name.map { likeness(q, $0) }.max() ?? 0) }
        return total / Double(spoken.count)
    }

    static func likeness(_ a: String, _ b: String) -> Double {
        if a == b { return 1 }
        if min(a.count, b.count) >= 3, a.hasPrefix(b) || b.hasPrefix(a) { return 0.9 }
        if min(a.count, b.count) >= 3, Matcher.soundKey(a) == Matcher.soundKey(b) { return 0.85 }
        let longest = Double(max(a.count, b.count))
        let ratio = 1 - Double(editDistance(Array(a), Array(b))) / longest
        return ratio >= 0.75 ? ratio * 0.9 : 0
    }

    static func editDistance(_ a: [Character], _ b: [Character]) -> Int {
        if a.isEmpty { return b.count }
        if b.isEmpty { return a.count }
        var row = Array(0...b.count)
        for i in 1...a.count {
            var next = [i] + Array(repeating: 0, count: b.count)
            for j in 1...b.count { next[j] = min(row[j] + 1, next[j - 1] + 1, row[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1)) }
            row = next
        }
        return row[b.count]
    }

    /// Files and folders under the given folders, two levels deep, best first. Hidden files are skipped,
    /// and packages such as apps count as one item.
    public static func search(_ query: String, in folders: [URL], depth: Int = 2, limit: Int = 20_000) -> [Found] {
        var found: [Found] = []
        var seen = 0
        let fm = FileManager.default
        for folder in folders {
            guard let items = fm.enumerator(at: folder, includingPropertiesForKeys: [.isPackageKey],
                                            options: [.skipsHiddenFiles, .skipsPackageDescendants]) else { continue }
            for case let url as URL in items {
                seen += 1
                if seen > limit { break }
                if items.level > depth { items.skipDescendants(); continue }
                let score = Self.score(query: query, fileName: url.lastPathComponent)
                if score > 0 { found.append(Found(url: url, score: score)) }
            }
        }
        return found.sorted { $0.score != $1.score ? $0.score > $1.score : $0.url.lastPathComponent.count < $1.url.lastPathComponent.count }
    }
}
