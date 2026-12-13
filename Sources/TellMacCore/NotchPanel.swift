// A Dynamic-Island-style panel that grows out of the notch (DECISIONS.md D-014, design pass D-017): it shows
// when TellMac is listening, what it heard and what it did, and asks before confirm-level commands.
// - Compact: a black pill as tall as the notch, widened to each side: an icon on the left; on the right a
//   live sound wave, a short result ("Opened Safari") or a Stop button. Used for listening, conversation and
//   typing modes, working, short results and "didn't catch that".
// - Expanded: drops below the notch for answers (the battery), longer messages, errors and questions.
// - It springs out of the notch and shrinks back into it; on a Mac without a notch it floats below the menu bar.
// It never takes keyboard focus, so typing keeps going to the app in front, and it shows on every desktop,
// including full-screen apps. Confirming is a click on Run, or ⌥Return; ⌥Esc or Cancel cancels; voice never
// confirms (D-007). The ⌥Return / ⌥Esc keys are taken only while a question is open.

import AppKit
import Carbon.HIToolbox

public enum PanelState: Sendable {
    case listening
    /// Conversation (D-015) or typing mode (D-016): a lasting pill with a Stop button.
    case conversation(String)
    /// Listening with your own words, e.g. after a wake word.
    case prompt(title: String, detail: String)
    case working(String)
    /// `icon`: an SF Symbol for the kind of command (`NotchPanel.symbol(commandID:group:)`).
    case done(heard: String, did: String, icon: String? = nil)
    case nothing(heard: String, why: String)
    case error(String)
    /// A plan of several steps, running: step `index` of `count` (D-021).
    case step(Int, Int, String)
}

/// A window that never becomes key or main, so it can't take focus from the app in front.
final class NoFocusPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

// MARK: - Pieces

/// The black island. Its shape is the layer's (so it animates smoothly); for pictures made off screen
/// (`previewImages`), it draws the same shape itself.
final class IslandView: NSView {
    var drawsShape = false
    var radius: CGFloat = 16
    var squareTop = true

    override func draw(_ dirtyRect: NSRect) {
        guard drawsShape else { return }
        NSColor.black.setFill()
        let r = min(radius, bounds.height / 2, bounds.width / 2)
        let path = NSBezierPath(roundedRect: bounds, xRadius: r, yRadius: r)
        if squareTop { path.append(NSBezierPath(rect: NSRect(x: 0, y: bounds.midY, width: bounds.width, height: bounds.height / 2))) }
        path.fill()
    }
}

/// An SF Symbol in a colour; with `badge`, on a tinted circle.
final class SymbolView: NSView {
    var symbol = "circle.fill" { didSet { needsDisplay = true } }
    var tint: NSColor = .white { didSet { needsDisplay = true } }
    var badge = false { didSet { needsDisplay = true } }
    var pointSize: CGFloat = 14 { didSet { needsDisplay = true } }

    override func draw(_ dirtyRect: NSRect) {
        if badge {
            tint.withAlphaComponent(0.2).setFill()
            NSBezierPath(ovalIn: bounds).fill()
        }
        // Filled shapes with a mark inside ("?" in a circle, "!" in a triangle): a white mark on the colour.
        let twoTone = symbol.hasSuffix("circle.fill") || symbol.hasSuffix("triangle.fill")
        let config = NSImage.SymbolConfiguration(pointSize: pointSize, weight: .semibold)
            .applying(NSImage.SymbolConfiguration(paletteColors: twoTone ? [.white, tint] : [tint]))
        guard let image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?.withSymbolConfiguration(config) else { return }
        let s = image.size
        image.draw(in: NSRect(x: bounds.midX - s.width / 2, y: bounds.midY - s.height / 2, width: s.width, height: s.height))
    }
}

/// Five bars that follow the microphone's level.
final class WaveView: NSView {
    static let shape: [CGFloat] = [0.5, 0.78, 1.0, 0.78, 0.5]
    var heights: [CGFloat] = [0.15, 0.15, 0.15, 0.15, 0.15]
    var color: NSColor = .white { didSet { needsDisplay = true } }
    var phase = 0.0
    static let barWidth: CGFloat = 3, gap: CGFloat = 2.5
    static var width: CGFloat { CGFloat(shape.count) * barWidth + CGFloat(shape.count - 1) * gap }

    /// One animation step towards the level (0 = room, 1 = loud speech).
    func step(_ level: Float) {
        phase += 0.42
        for i in heights.indices {
            let wobble = 0.72 + 0.28 * sin(phase + Double(i) * 1.7)
            let target = max(0.14, CGFloat(level) * Self.shape[i] * CGFloat(wobble))
            heights[i] += (target - heights[i]) * 0.45
        }
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        color.setFill()
        for (i, h) in heights.enumerated() {
            let bh = max(Self.barWidth, bounds.height * min(1, h))
            let x = CGFloat(i) * (Self.barWidth + Self.gap)
            NSBezierPath(roundedRect: NSRect(x: x, y: bounds.midY - bh / 2, width: Self.barWidth, height: bh),
                         xRadius: Self.barWidth / 2, yRadius: Self.barWidth / 2).fill()
        }
    }
}

/// A capsule button drawn for the dark island, acting on the first click (the panel never has focus).
final class CapsuleButton: NSButton {
    var fill: NSColor = NSColor(white: 1, alpha: 0.16) { didSet { needsDisplay = true } }
    var symbol: String? { didSet { needsDisplay = true } }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    convenience init(_ title: String, fill: NSColor) {
        self.init(frame: .zero)
        self.title = title
        self.fill = fill
        isBordered = false
        setButtonType(.momentaryChange)
    }

    var labelFont: NSFont { .systemFont(ofSize: 12, weight: .semibold) }

    func fittingWidth() -> CGFloat {
        symbol != nil ? 22 : ceil((title as NSString).size(withAttributes: [.font: labelFont]).width) + 24
    }

    override func draw(_ dirtyRect: NSRect) {
        (isHighlighted ? fill.withAlphaComponent(min(1, fill.alphaComponent + 0.25)) : fill).setFill()
        NSBezierPath(roundedRect: bounds, xRadius: bounds.height / 2, yRadius: bounds.height / 2).fill()
        if let symbol, let image = NSImage(systemSymbolName: symbol, accessibilityDescription: title)?
            .withSymbolConfiguration(NSImage.SymbolConfiguration(pointSize: 9, weight: .bold).applying(.init(paletteColors: [.white]))) {
            let s = image.size
            image.draw(in: NSRect(x: bounds.midX - s.width / 2, y: bounds.midY - s.height / 2, width: s.width, height: s.height))
            return
        }
        let text = NSAttributedString(string: title, attributes: [.font: labelFont, .foregroundColor: NSColor.white])
        let s = text.size()
        text.draw(at: NSPoint(x: bounds.midX - s.width / 2, y: bounds.midY - s.height / 2))
    }
}

// MARK: - The panel

@MainActor
public final class NotchPanel: NSObject {
    public static let shared = NotchPanel()

    let panel: NoFocusPanel
    let island = IslandView()
    /// Everything inside the island, pinned to its top centre, so it stays put while the island springs open.
    let stage = NSView()
    let icon = SymbolView()
    let wave = WaveView()
    let wingLabel = NSTextField(labelWithString: "")
    /// Live words while you speak, under the notch (D-017): the latest words, older ones cut off at the left.
    let caption = NSTextField(labelWithString: "")
    let title = NSTextField(labelWithString: "")
    let detail = NSTextField(wrappingLabelWithString: "")
    let runButton = CapsuleButton("Run  ⌥↩", fill: .systemBlue)
    let cancelButton = CapsuleButton("Cancel  ⌥⎋", fill: NSColor(white: 1, alpha: 0.16))
    let stopButton = CapsuleButton("Stop", fill: NSColor(white: 1, alpha: 0.2))
    /// Called when Stop is clicked on the conversation pill.
    public var onStop: (@MainActor () -> Void)?
    /// While conversation mode is on, the pill the panel returns to instead of hiding.
    var conversationDetail: String?
    var conversationTitle = "Listening to everything"
    var hideWork: DispatchWorkItem?
    var decision: Bool?
    /// How the last question was answered: "Run button", "⌥Return", "Cancel button", "⌥Esc" or "timeout".
    public private(set) var lastAnswer = ""
    var hotKeys: [EventHotKeyRef] = []
    var handlerInstalled = false
    /// The microphone's level for the wave (`setLevel`), and the timer that animates it.
    var level: Float = 0
    var waveTimer: Timer?
    /// Bumped by every change, so an older animation's ending doesn't undo a newer one.
    var generation = 0

    /// Whether the panel can be shown (there is a screen).
    public var isAvailable: Bool { NSScreen.screens.first != nil }

    override init() {
        panel = NoFocusPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        super.init()
        panel.isFloatingPanel = true
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.isMovable = false
        panel.animationBehavior = .none

        let container = NSView()
        panel.contentView = container
        island.wantsLayer = true
        island.layer?.backgroundColor = NSColor.black.cgColor
        island.layer?.cornerCurve = .continuous
        island.layer?.masksToBounds = true
        island.autoresizesSubviews = true
        container.addSubview(island)
        stage.autoresizingMask = [.minXMargin, .maxXMargin, .minYMargin]
        island.addSubview(stage)

        icon.wantsLayer = true
        wingLabel.font = .systemFont(ofSize: 12.5, weight: .medium)
        wingLabel.textColor = NSColor(white: 1, alpha: 0.92)
        wingLabel.lineBreakMode = .byTruncatingTail
        caption.font = .systemFont(ofSize: 13, weight: .medium)
        caption.textColor = NSColor(white: 1, alpha: 0.95)
        caption.lineBreakMode = .byTruncatingHead
        title.font = .systemFont(ofSize: 13.5, weight: .semibold)
        title.textColor = .white
        title.lineBreakMode = .byTruncatingTail
        detail.font = .systemFont(ofSize: 12)
        detail.textColor = NSColor(white: 1, alpha: 0.68)
        detail.maximumNumberOfLines = 3
        detail.cell?.truncatesLastVisibleLine = true
        detail.lineBreakMode = .byWordWrapping
        for (b, action) in [(runButton, #selector(runClicked)), (cancelButton, #selector(cancelClicked)), (stopButton, #selector(stopClicked))] {
            b.target = self
            b.action = action
        }
        stopButton.symbol = "xmark"
        stopButton.setAccessibilityLabel("Stop")
        for v in [icon, wave, wingLabel, caption, title, detail, runButton, cancelButton, stopButton] as [NSView] { stage.addSubview(v) }
    }

    // MARK: Icons

    /// An SF Symbol for each kind of command (D-017), by command, else by group.
    public static func symbol(commandID: String, group: String) -> String {
        let byCommand: [String: String] = [
            "battery": "battery.100percent", "mute": "speaker.slash.fill", "unmute": "speaker.wave.2.fill",
            "type-text": "keyboard", "type-in-field": "keyboard", "press-enter": "return", "ask-ai": "sparkles",
            "open-site": "globe", "web-search": "magnifyingglass", "search-site": "magnifyingglass",
            "screenshot-screen": "camera.viewfinder", "lock-screen": "lock.fill", "mission-control": "rectangle.3.group",
            "show-numbers": "number.square", "click-number": "number.square",
        ]
        if let s = byCommand[commandID] { return s }
        let byGroup: [String: String] = [
            "apps": "square.grid.2x2.fill", "windows": "macwindow", "desktops": "rectangle.split.3x1.fill",
            "screens": "rectangle.on.rectangle", "sound": "speaker.wave.2.fill", "display": "sun.max.fill",
            "network": "wifi", "focus": "moon.fill", "power": "bolt.fill", "screenshots": "camera.viewfinder",
            "files": "folder.fill", "editing": "pencil", "web": "globe", "clicking": "cursorarrow.click.2",
            "tellmac": "waveform", "found": "menubar.rectangle",
        ]
        return byGroup[group] ?? "checkmark.circle.fill"
    }

    // MARK: What each state looks like

    struct Look {
        var symbol: String
        var tint: NSColor
        var compact: Bool
        var wingText: String? = nil
        var wave = false
        var stop = false
        var title = ""
        var detail = ""
        var buttons = false
        var pulse = false
        var autoHide: Double? = nil
        /// Live words under the notch while listening.
        var caption: String? = nil
    }

    /// The words heard so far in the current recording (`setLiveWords`), and the state on show.
    var liveWords: String?
    var current: PanelState?

    /// States that listen, so live words can show in them.
    static func takesWords(_ state: PanelState) -> Bool {
        switch state {
        case .listening, .prompt, .conversation: return true
        default: return false
        }
    }

    func look(for state: PanelState) -> Look {
        switch state {
        case .listening:
            return Look(symbol: "mic.fill", tint: .systemOrange, compact: true, wave: true, caption: liveWords)
        case .prompt:
            return Look(symbol: "mic.fill", tint: .systemOrange, compact: true, wave: true, autoHide: 7, caption: liveWords)
        case .conversation:
            let typing = conversationTitle.hasPrefix("Typing")
            return Look(symbol: typing ? "keyboard.fill" : "bubble.left.and.bubble.right.fill",
                        tint: typing ? .systemTeal : .systemPurple, compact: true, wave: true, stop: true, caption: liveWords)
        case .working(let words):
            // What was heard, while TellMac works out what to do (the user's choice, 12 Dec 2026).
            let w = words.trimmingCharacters(in: .whitespaces)
            return Look(symbol: "sparkles", tint: .systemBlue, compact: true, wingText: w.isEmpty ? "Working…" : "“\(w)”", pulse: true)
        case .done(let heard, let did, let symbol):
            let text = did.trimmingCharacters(in: CharacterSet(charactersIn: ". "))
            // Short results stay compact; answers and longer messages open up (D-017).
            if text.count <= 30, !did.contains("%"), !did.contains("\n") {
                return Look(symbol: symbol ?? "checkmark.circle.fill", tint: .systemGreen, compact: true, wingText: text, autoHide: 2)
            }
            return Look(symbol: symbol ?? "checkmark.circle.fill", tint: .systemGreen, compact: false,
                        title: heard.isEmpty ? "TellMac" : "“\(heard)”", detail: did, autoHide: Self.readingTime(did))
        case .nothing(let heard, let why):
            // When words were heard but nothing was done, show exactly what was heard, so a mishearing is visible.
            if !heard.trimmingCharacters(in: .whitespaces).isEmpty {
                return Look(symbol: "questionmark.circle.fill", tint: .systemGray, compact: false, title: "“\(heard)”", detail: why,
                            autoHide: Self.readingTime(heard + why))
            }
            return Look(symbol: "questionmark.circle.fill", tint: .systemGray, compact: true,
                        wingText: Self.shortReason(heard: heard, why: why), autoHide: 2.5)
        case .step(let i, let n, let title):
            return Look(symbol: "list.number", tint: .systemBlue, compact: true, wingText: "\(i) of \(n) · \(title)", pulse: true)
        case .error(let text):
            return Look(symbol: "exclamationmark.triangle.fill", tint: .systemRed, compact: false,
                        title: "Something went wrong", detail: text, autoHide: Self.readingTime(text) + 1)
        }
    }

    /// How long an opened-up pill stays: 2.5 s plus time to read it, at most 6 s (the user found 6–8 s too long).
    static func readingTime(_ text: String) -> Double { min(6, 2.5 + Double(text.count) * 0.045) }

    /// Text without emoji, for the pill. Drawing a colour emoji (a name ending in emoji) crashed TellMac inside
    /// macOS's own emoji-image code (ImageIO, EXC_ARM_DA_ALIGN; T-021), and the pill is in TellMac's process,
    /// so names from the screen lose their emoji here. Clicking still uses the full name.
    public static func displayable(_ text: String) -> String {
        var out = String.UnicodeScalarView()
        for s in text.unicodeScalars {
            let p = s.properties
            let joiner = s.value == 0x200D || s.value == 0xFE0F || s.value == 0xFE0E || s.value == 0x20E3
            let tag = (0xE0020...0xE007F).contains(s.value) || (0x1F1E6...0x1F1FF).contains(s.value)
            if p.isEmojiPresentation || p.isEmojiModifier || joiner || tag || (p.isEmoji && !s.isASCII && s.value >= 0x2000) { continue }
            out.append(s)
        }
        return String(out).replacingOccurrences(of: #"\s{2,}"#, with: " ", options: .regularExpression)
            .replacingOccurrences(of: " ”", with: "”").trimmingCharacters(in: .whitespaces)
    }

    static func shortReason(heard: String, why: String) -> String {
        if why.count <= 28 { return why }
        for (start, short) in [("No command", "No command for that"), ("Not confirmed", "Not confirmed"),
                               ("Stopped", "Stopped"), ("Too short", "Too short")] where why.hasPrefix(start) { return short }
        return heard.isEmpty ? "Didn't catch that" : "No command for that"
    }

    // MARK: Geometry

    struct Geometry { let screen: NSRect; let visibleTop: CGFloat; let notchHeight: CGFloat; let notchWidth: CGFloat }

    func geometry() -> Geometry? {
        guard let screen = NSScreen.screens.first else { return nil }
        let top = screen.safeAreaInsets.top
        var notchWidth: CGFloat = 0
        if top > 0, let left = screen.auxiliaryTopLeftArea, let right = screen.auxiliaryTopRightArea {
            notchWidth = screen.frame.width - left.width - right.width
        }
        return Geometry(screen: screen.frame, visibleTop: screen.visibleFrame.maxY, notchHeight: notchWidth > 0 ? top : 0, notchWidth: notchWidth)
    }

    static let pad: CGFloat = 14

    /// Fills in the views for a look and returns the island's size; the stage is laid out for that size.
    func configure(_ look: Look, g: Geometry) -> NSSize {
        let hasNotch = g.notchHeight > 0
        icon.symbol = look.symbol
        icon.tint = look.tint
        wave.color = look.tint.blended(withFraction: 0.35, of: .white) ?? .white
        wingLabel.stringValue = Self.displayable(look.wingText ?? "")
        title.stringValue = Self.displayable(look.title)
        detail.stringValue = Self.displayable(look.detail)
        wave.isHidden = !look.wave
        stopButton.isHidden = !look.stop
        wingLabel.isHidden = look.wingText == nil
        caption.stringValue = Self.displayable(look.caption ?? "")
        caption.isHidden = look.caption == nil
        title.isHidden = look.compact
        detail.isHidden = look.compact
        runButton.isHidden = !look.buttons
        cancelButton.isHidden = !look.buttons
        icon.layer?.removeAllAnimations()
        if look.pulse { pulse(icon) }

        let size: NSSize
        if look.compact {
            icon.badge = false
            icon.pointSize = 13
            let textWidth = ceil((wingLabel.stringValue as NSString).size(withAttributes: [.font: wingLabel.font!]).width)  // already without emoji
            let rightWidth: CGFloat = look.wave ? WaveView.width + (look.stop ? 8 + 20 : 0) : min(textWidth, 200)
            let row: CGFloat = hasNotch ? g.notchHeight : 32
            // Live words take a line under the top row, at a fixed width so the pill doesn't jump as they come.
            let captionH: CGFloat = look.caption == nil ? 0 : 30
            let h = row + captionH
            let cy = h - row / 2
            if hasNotch {
                // Two wings either side of the notch, as wide as the wider side needs.
                let wing = max(40, rightWidth + Self.pad * 2)
                size = NSSize(width: max(g.notchWidth + wing * 2, captionH > 0 ? 460 : 0), height: h)
                icon.frame = NSRect(x: Self.pad, y: cy - 10, width: 20, height: 20)
                var right = size.width - Self.pad
                if look.stop { stopButton.frame = NSRect(x: right - 20, y: cy - 10, width: 20, height: 20); right -= 28 }
                wave.frame = NSRect(x: right - WaveView.width, y: cy - 8, width: WaveView.width, height: 16)
                wingLabel.frame = NSRect(x: right - rightWidth - 2, y: cy - 8, width: rightWidth + 4, height: 16)
            } else {
                // A small capsule: icon, then the wave or the text, then Stop.
                size = NSSize(width: max(Self.pad + 20 + 8 + rightWidth + Self.pad + 4, captionH > 0 ? 400 : 0), height: h)
                icon.frame = NSRect(x: Self.pad - 2, y: cy - 10, width: 20, height: 20)
                let x = Self.pad + 26
                wave.frame = NSRect(x: x, y: cy - 8, width: WaveView.width, height: 16)
                wingLabel.frame = NSRect(x: x, y: cy - 8, width: rightWidth + 4, height: 16)
                if look.stop { stopButton.frame = NSRect(x: x + WaveView.width + 8, y: cy - 10, width: 20, height: 20) }
            }
            caption.frame = NSRect(x: Self.pad + 2, y: 8, width: size.width - Self.pad * 2 - 4, height: 18)
        } else {
            icon.badge = true
            icon.pointSize = 14
            let titleWidth = (title.stringValue as NSString).size(withAttributes: [.font: title.font!]).width
            let detailWidth = min(380, (detail.stringValue as NSString).size(withAttributes: [.font: detail.font!]).width)
            let width = min(560, max(hasNotch ? g.notchWidth + 150 : 340, ceil(max(titleWidth, detailWidth)) + 80))
            let textX: CGFloat = 58
            let textW = width - textX - 18
            let measured = detail.attributedStringValue.boundingRect(with: NSSize(width: textW, height: 200), options: [.usesLineFragmentOrigin])
            let detailH = min(ceil(measured.height), 46)
            let buttonsH: CGFloat = look.buttons ? 38 : 0
            let contentH = 12 + 18 + 3 + detailH + 14 + buttonsH
            let top = hasNotch ? g.notchHeight : 0
            size = NSSize(width: width, height: top + contentH)
            let titleY = contentH - 12 - 18
            icon.frame = NSRect(x: 18, y: contentH - 12 - 30 + 2, width: 30, height: 30)
            title.frame = NSRect(x: textX, y: titleY, width: textW, height: 18)
            detail.frame = NSRect(x: textX, y: titleY - 3 - detailH, width: textW, height: detailH)
            if look.buttons {
                let bw1 = runButton.fittingWidth(), bw2 = cancelButton.fittingWidth()
                runButton.frame = NSRect(x: width - 16 - bw1, y: 12, width: bw1, height: 26)
                cancelButton.frame = NSRect(x: runButton.frame.minX - 8 - bw2, y: 12, width: bw2, height: 26)
            }
        }
        stage.frame = NSRect(origin: .zero, size: size)
        island.radius = look.compact ? (look.caption == nil ? size.height / 2 : 18) : 22
        island.squareTop = hasNotch
        return size
    }

    /// Where an island of this size goes: hanging from the notch, or below the menu bar.
    func screenRect(_ size: NSSize, g: Geometry) -> NSRect {
        let y = g.notchHeight > 0 ? g.screen.maxY - size.height : g.visibleTop - 8 - size.height
        return NSRect(x: (g.screen.midX - size.width / 2).rounded(), y: y, width: size.width, height: size.height)
    }

    /// The notch itself (where the island grows from), or a small pill at the target's top on Macs without one.
    func originRect(for target: NSRect, g: Geometry) -> NSRect {
        if g.notchHeight > 0 {
            return NSRect(x: g.screen.midX - g.notchWidth / 2, y: g.screen.maxY - g.notchHeight, width: g.notchWidth, height: g.notchHeight)
        }
        return NSRect(x: target.midX - 30, y: target.maxY - 24, width: 60, height: 24)
    }

    func applyShape(_ g: Geometry) {
        guard let layer = island.layer else { return }
        layer.cornerRadius = min(island.radius, island.frame.height / 2)
        layer.maskedCorners = g.notchHeight > 0 ? [.layerMinXMinYCorner, .layerMaxXMinYCorner]
            : [.layerMinXMinYCorner, .layerMaxXMinYCorner, .layerMinXMaxYCorner, .layerMaxXMaxYCorner]
    }

    // MARK: Showing

    /// When the heard words went up (`.working` with words), so a quick result doesn't replace them unseen.
    var wordsShownAt: Date?
    var delayedShow: DispatchWorkItem?
    static let wordsMinimum = 0.8

    public func show(_ state: PanelState) {
        hideWork?.cancel()
        delayedShow?.cancel()
        delayedShow = nil
        if case .working(let words) = state, !words.trimmingCharacters(in: .whitespaces).isEmpty {
            wordsShownAt = Date()
        } else if case .done = state, look(for: state).compact, let at = wordsShownAt,
                  Date().timeIntervalSince(at) < Self.wordsMinimum {
            // Words, then result: let the words be read first.
            let work = DispatchWorkItem { [weak self] in MainActor.assumeIsolated { self?.wordsShownAt = nil; self?.show(state) } }
            delayedShow = work
            DispatchQueue.main.asyncAfter(deadline: .now() + Self.wordsMinimum - Date().timeIntervalSince(at), execute: work)
            return
        } else {
            wordsShownAt = nil
        }
        current = state
        if !Self.takesWords(state) { liveWords = nil }
        let look = look(for: state)
        transition(to: look)
        if let seconds = look.autoHide { scheduleHide(after: seconds) }
    }

    /// Springs the island from where it is (or out of the notch) to the look's size and place.
    func transition(to look: Look) {
        guard let g = geometry() else { return }
        generation += 1
        let gen = generation
        let size = configure(look, g: g)
        let target = screenRect(size, g: g)
        let appearing = !panel.isVisible
        // Where the island is now on screen (mid-animation, where it was heading).
        let start = appearing ? originRect(for: target, g: g)
            : NSRect(origin: NSPoint(x: panel.frame.minX + island.frame.minX, y: panel.frame.minY + island.frame.minY), size: island.frame.size)
        let canvas = start.union(target)
        panel.setFrame(canvas, display: false)
        // Lay the stage out at the final size, then put the island back at its start; the stage stays pinned to the top centre.
        island.frame = target.offsetBy(dx: -canvas.minX, dy: -canvas.minY)
        stage.frame = NSRect(origin: .zero, size: size)
        island.frame = start.offsetBy(dx: -canvas.minX, dy: -canvas.minY)
        applyShape(g)
        if appearing {
            panel.alphaValue = g.notchHeight > 0 ? 1 : 0
            panel.orderFrontRegardless()
        }
        stage.alphaValue = 0
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = appearing ? 0.5 : 0.42
            ctx.timingFunction = CAMediaTimingFunction(controlPoints: 0.3, 1.32, 0.5, 1)  // a spring's small overshoot
            ctx.allowsImplicitAnimation = true
            island.animator().frame = target.offsetBy(dx: -canvas.minX, dy: -canvas.minY)
            island.layer?.cornerRadius = min(island.radius, size.height / 2)
            if appearing { panel.animator().alphaValue = 1 }
        }, completionHandler: { [weak self] in
            MainActor.assumeIsolated {
                guard let self, self.generation == gen else { return }
                self.panel.setFrame(target, display: true)
                self.island.frame = NSRect(origin: .zero, size: target.size)
            }
        })
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.3
            ctx.timingFunction = CAMediaTimingFunction(name: .easeIn)
            stage.animator().alphaValue = 1
        }
        updateWaveTimer(look.wave)
    }

    /// Turns the lasting pill on (with its text) or off: conversation mode, or typing mode with its own title.
    public func setConversation(_ detail: String?, title: String = "Listening to everything") {
        let changed = conversationDetail == nil || conversationTitle != title
        conversationDetail = detail
        conversationTitle = title
        guard let detail else { hide(); return }
        // The pill shows the mode, not its text, so a new "Typed: …" needn't redraw it.
        if changed || !panel.isVisible { show(.conversation(detail)) }
    }

    /// The words heard so far while you speak (nil when the recording ends). The pill grows a line for them
    /// the first time, then only the text changes.
    public func setLiveWords(_ text: String?) {
        let t = text?.trimmingCharacters(in: .whitespaces)
        let words = (t?.isEmpty ?? true) ? nil : t
        let had = liveWords != nil
        liveWords = words
        guard let state = current, Self.takesWords(state), panel.isVisible else { return }
        if had != (words != nil) {
            transition(to: look(for: state))
        } else if let words {
            caption.stringValue = Self.displayable(words)
        }
    }

    /// The microphone's level, 0 (the room) to 1 (loud speech), for the wave.
    public func setLevel(_ value: Float) { level = value }

    public func hide() {
        hideWork?.cancel()
        if let detail = conversationDetail { show(.conversation(detail)); return }
        guard panel.isVisible, let g = geometry() else { return }
        generation += 1
        let gen = generation
        updateWaveTimer(false)
        let current = NSRect(origin: NSPoint(x: panel.frame.minX + island.frame.minX, y: panel.frame.minY + island.frame.minY), size: island.frame.size)
        let end = originRect(for: current, g: g)
        let canvas = current.union(end)
        panel.setFrame(canvas, display: false)
        island.frame = current.offsetBy(dx: -canvas.minX, dy: -canvas.minY)
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.3
            ctx.timingFunction = CAMediaTimingFunction(controlPoints: 0.4, 0, 0.2, 1)
            ctx.allowsImplicitAnimation = true
            stage.animator().alphaValue = 0
            island.animator().frame = end.offsetBy(dx: -canvas.minX, dy: -canvas.minY)
            island.layer?.cornerRadius = min(island.radius, end.height / 2)
            if g.notchHeight == 0 { panel.animator().alphaValue = 0 }
        }, completionHandler: { [weak self] in
            MainActor.assumeIsolated {
                guard let self, self.generation == gen else { return }
                self.panel.orderOut(nil)
                self.panel.alphaValue = 1
            }
        })
    }

    func updateWaveTimer(_ on: Bool) {
        if on, waveTimer == nil {
            waveTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 30, repeats: true) { _ in
                MainActor.assumeIsolated { NotchPanel.shared.wave.step(NotchPanel.shared.level) }
            }
        } else if !on {
            waveTimer?.invalidate()
            waveTimer = nil
        }
    }

    func pulse(_ view: NSView) {
        let a = CABasicAnimation(keyPath: "opacity")
        a.fromValue = 1
        a.toValue = 0.35
        a.duration = 0.7
        a.autoreverses = true
        a.repeatCount = .infinity
        view.layer?.add(a, forKey: "pulse")
    }

    func scheduleHide(after seconds: Double) {
        let work = DispatchWorkItem { [weak self] in MainActor.assumeIsolated { self?.hide() } }
        hideWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: work)
    }

    // MARK: Confirming (only Confirmation.askOnPanel calls this)

    /// Shows the question and waits for a click on Run / Cancel, ⌥Return / ⌥Esc, or the timeout.
    /// True only for a click on Run or ⌥Return.
    func askToConfirm(_ question: String, _ what: String, timeout: TimeInterval) -> Bool {
        hideWork?.cancel()
        decision = nil
        lastAnswer = "timeout"
        let deadline = Date().addingTimeInterval(timeout)
        func text(_ left: Int) -> String { "\(what) · cancels in \(left) s" }
        transition(to: Look(symbol: "hand.raised.fill", tint: .systemYellow, compact: false, title: question,
                            detail: text(Int(timeout)), buttons: true))
        registerConfirmKeys()
        defer { unregisterConfirmKeys() }
        var lastShown = -1
        while decision == nil, Date() < deadline {
            if let event = NSApp.nextEvent(matching: .any, until: Date().addingTimeInterval(0.05), inMode: .default, dequeue: true) {
                NSApp.sendEvent(event)
            }
            let left = max(0, Int(deadline.timeIntervalSinceNow.rounded(.up)))
            if left != lastShown { lastShown = left; detail.stringValue = Self.displayable(text(left)) }
        }
        runButton.isHidden = true
        cancelButton.isHidden = true
        return decision == true
    }

    @objc func stopClicked() { onStop?() }
    @objc func runClicked() { lastAnswer = "Run button"; decision = true }
    @objc func cancelClicked() { lastAnswer = "Cancel button"; decision = false }

    static let signature = OSType(0x544D_4350)  // "TMCP": TellMac confirm panel

    func registerConfirmKeys() {
        if !handlerInstalled {
            var types = [EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))]
            let handler: EventHandlerUPP = { _, event, _ in
                guard let event else { return OSStatus(eventNotHandledErr) }
                var id = EventHotKeyID()
                GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
                                  MemoryLayout<EventHotKeyID>.size, nil, &id)
                guard id.signature == NotchPanel.signature else { return OSStatus(eventNotHandledErr) }
                MainActor.assumeIsolated {
                    NotchPanel.shared.lastAnswer = id.id == 1 ? "⌥Return" : "⌥Esc"
                    NotchPanel.shared.decision = id.id == 1
                }
                return noErr
            }
            InstallEventHandler(GetApplicationEventTarget(), handler, 1, &types, nil, nil)
            handlerInstalled = true
        }
        for (n, key) in [(UInt32(1), kVK_Return), (UInt32(2), kVK_Escape)] {
            var ref: EventHotKeyRef?
            if RegisterEventHotKey(UInt32(key), UInt32(optionKey), EventHotKeyID(signature: Self.signature, id: n),
                                   GetApplicationEventTarget(), 0, &ref) == noErr, let ref {
                hotKeys.append(ref)
            }
        }
    }

    func unregisterConfirmKeys() {
        for ref in hotKeys { UnregisterEventHotKey(ref) }
        hotKeys = []
    }

    // MARK: Pictures for review (made off screen: nothing is shown)

    /// Each kind of pill drawn on a plain desktop strip, as PNG data with a name. `notch: false` draws the
    /// version for Macs without a notch.
    public func previewImages(notch: Bool = true) -> [(name: String, png: Data)] {
        guard var g = geometry() else { return [] }
        if notch && g.notchHeight == 0 { g = Geometry(screen: g.screen, visibleTop: g.screen.maxY - 32, notchHeight: 32, notchWidth: 185) }
        if !notch { g = Geometry(screen: g.screen, visibleTop: g.screen.maxY - 24, notchHeight: 0, notchWidth: 0) }
        let saved = conversationTitle
        defer { conversationTitle = saved }
        let savedWords = liveWords
        defer { liveWords = savedWords }
        liveWords = nil
        var looks: [(String, Look)] = [("1-listening", look(for: .listening))]
        liveWords = "Open Safari and then YouTube"
        looks.append(("1b-listening-live-words", look(for: .listening)))
        liveWords = nil
        conversationTitle = "Listening to everything"
        looks.append(("2-conversation", look(for: .conversation(""))))
        liveWords = "Click on the second note and then type hello world in the search bar"
        looks.append(("2b-conversation-live-words", look(for: .conversation(""))))
        liveWords = nil
        conversationTitle = "Typing what you say"
        looks.append(("3-typing-mode", look(for: .conversation(""))))
        looks += [
            ("4-working", look(for: .working("Open Safari"))),
            ("5-done-short", look(for: .done(heard: "Open Safari", did: "Opened Safari.", icon: Self.symbol(commandID: "open-app", group: "apps")))),
            ("6-done-answer", look(for: .done(heard: "What's the battery percentage?", did: "Battery 100%, charged, on the power adapter.",
                                             icon: Self.symbol(commandID: "battery", group: "power")))),
            ("7-nothing", look(for: .nothing(heard: "", why: "Nothing was heard"))),
            ("7b-no-command", look(for: .nothing(heard: "Open the pod bay doors", why: "No command matches, so nothing was done"))),
            ("8-error", look(for: .error("type-text: the cursor isn't in a text field; click into one, or say “type … in the search bar”"))),
            ("9-question", Look(symbol: "hand.raised.fill", tint: .systemYellow, compact: false, title: "Quit all 6 apps?",
                                detail: "Each app asks about unsaved work · cancels in 9 s", buttons: true)),
        ]
        var out: [(name: String, png: Data)] = []
        for (name, l) in looks {
            wave.heights = [0.35, 0.7, 1.0, 0.6, 0.3]
            let size = configure(l, g: g)
            icon.layer?.removeAllAnimations()
            stage.alphaValue = 1
            // The island first, then the stage, so the stage's pinning doesn't move it.
            island.frame = NSRect(origin: .zero, size: size)
            stage.frame = NSRect(origin: .zero, size: size)
            // Drawn by the view itself: a picture made off screen leaves out the layer's colour and corners.
            island.drawsShape = true
            island.layer?.backgroundColor = NSColor.clear.cgColor
            // A see-through 2× bitmap, so only the island's shape shows.
            guard let islandRep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width * 2), pixelsHigh: Int(size.height * 2),
                                                   bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                                   colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { continue }
            islandRep.size = size
            island.cacheDisplay(in: island.bounds, to: islandRep)
            island.drawsShape = false
            island.layer?.backgroundColor = NSColor.black.cgColor
            // A strip of desktop under a menu bar, with the notch, at 2× for a Retina look.
            let W: CGFloat = 760, H: CGFloat = max(150, size.height + 40)
            guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(W * 2), pixelsHigh: Int(H * 2), bitsPerSample: 8,
                                             samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                             bytesPerRow: 0, bitsPerPixel: 0) else { continue }
            rep.size = NSSize(width: W, height: H)
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
            // The brand's neutral backdrop (D-020), as in the setup pictures: #F2F2F4 to #E4E4E9.
            NSGradient(starting: NSColor(srgbRed: 0xF2 / 255, green: 0xF2 / 255, blue: 0xF4 / 255, alpha: 1),
                       ending: NSColor(srgbRed: 0xE4 / 255, green: 0xE4 / 255, blue: 0xE9 / 255, alpha: 1))?.draw(in: NSRect(x: 0, y: 0, width: W, height: H), angle: -90)
            let bar = g.notchHeight > 0 ? g.notchHeight : 24
            NSColor(white: 1, alpha: 0.7).setFill()
            NSRect(x: 0, y: H - bar, width: W, height: bar).fill()
            if g.notchHeight > 0 {
                NSColor.black.setFill()
                NSBezierPath(roundedRect: NSRect(x: W / 2 - g.notchWidth / 2, y: H - g.notchHeight, width: g.notchWidth, height: g.notchHeight),
                             xRadius: 9, yRadius: 9).fill()
                NSRect(x: W / 2 - g.notchWidth / 2, y: H - g.notchHeight / 2, width: g.notchWidth, height: g.notchHeight / 2).fill()
            }
            let y = g.notchHeight > 0 ? H - size.height : H - bar - 8 - size.height
            let shadow = NSShadow()
            shadow.shadowBlurRadius = 14
            shadow.shadowOffset = NSSize(width: 0, height: -4)
            shadow.shadowColor = NSColor(white: 0, alpha: 0.35)
            shadow.set()
            let place = NSRect(x: (W - size.width) / 2, y: y, width: size.width, height: size.height)
            // Only inside the island's shape.
            let r = min(island.radius, size.height / 2)
            let shape = NSBezierPath(roundedRect: place, xRadius: r, yRadius: r)
            if g.notchHeight > 0 { shape.append(NSBezierPath(rect: NSRect(x: place.minX, y: place.midY, width: place.width, height: place.height / 2))) }
            NSColor.black.setFill()
            shape.fill()
            NSGraphicsContext.saveGraphicsState()
            shape.addClip()
            islandRep.draw(in: place)
            NSGraphicsContext.restoreGraphicsState()
            NSGraphicsContext.restoreGraphicsState()
            if let png = rep.representation(using: .png, properties: [:]) { out.append((name, png)) }
        }
        return out
    }
}

extension Confirmation {
    /// Asks on TellMac's panel. A click on Run or ⌥Return confirms; Cancel, ⌥Esc or `timeout` seconds
    /// of nothing cancels. Speech can't reach this (D-007).
    @MainActor
    public static func askOnPanel(commandID: String, question: String, what: String, timeout: TimeInterval = 10) -> Confirmation? {
        guard NotchPanel.shared.isAvailable, NotchPanel.shared.askToConfirm(question, what, timeout: timeout) else { return nil }
        return Confirmation(panelAnswerFor: commandID)
    }
}
