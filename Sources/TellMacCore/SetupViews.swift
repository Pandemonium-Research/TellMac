// TellMac's first-run setup (DECISIONS.md D-019; research in FINDINGS F-026). Six short steps:
// welcome → permissions → models → microphone test → shortcut and wake word → try it.
// The views take plain values (`SetupState`) and actions (`SetupActions`): TellMac.app drives them with live
// state, and `tellmac setup-preview` draws every step off screen, in dark and in light.
// Colours follow TellMac's brand (D-020, docs/brand/README.md) in both appearances (D-019: "both").
// Everything is drawn with shapes and text rather than system controls, so the pictures match the app.

import SwiftUI

public enum SetupStep: Int, CaseIterable, Sendable {
    case welcome, permissions, models, micTest, shortcut, tryIt

    public var title: String {
        switch self {
        case .welcome: return "Welcome"
        case .permissions: return "Permissions"
        case .models: return "Models"
        case .micTest: return "Microphone"
        case .shortcut: return "Shortcut"
        case .tryIt: return "Try it"
        }
    }
}

// MARK: - Brand (DECISIONS.md D-020, docs/brand/)

/// TellMac's colours. Black is the pill's black; Signal orange is the one accent, and the pill's listening colour.
public enum Brand {
    public static let black = Color(red: 0, green: 0, blue: 0)                                  // #000000, as the pill
    public static let graphite = Color(red: 0x1C / 255, green: 0x1C / 255, blue: 0x1F / 255)  // #1C1C1F
    public static let white = Color(red: 0xF5 / 255, green: 0xF5 / 255, blue: 0xF7 / 255)     // #F5F5F7
    public static let signal = Color(red: 0xFF / 255, green: 0x9F / 255, blue: 0x0A / 255)    // #FF9F0A

    /// The two quote marks as cubic Béziers, in units of the icon's shape (0…1): a start point, then
    /// control, control, end for each curve. Made by `python3 docs/brand/make_svgs.py --swift` from the
    /// same measurements as the SVGs, so the app and the icon files can't drift apart.
    static let quoteMarks: [[(x: Double, y: Double)]] = [
        [(x: 0.49175, y: 0.44123),
         (x: 0.48679, y: 0.55679), (x: 0.40607, y: 0.65518), (x: 0.29370, y: 0.68261),
         (x: 0.32316, y: 0.64921), (x: 0.33963, y: 0.60633), (x: 0.34012, y: 0.56179),
         (x: 0.27703, y: 0.54723), (x: 0.23583, y: 0.48651), (x: 0.24560, y: 0.42251),
         (x: 0.25536, y: 0.35851), (x: 0.31280, y: 0.31284), (x: 0.37735, y: 0.31775),
         (x: 0.44191, y: 0.32266), (x: 0.49178, y: 0.37648), (x: 0.49175, y: 0.44123)],
        [(x: 0.75583, y: 0.44123),
         (x: 0.75087, y: 0.55679), (x: 0.67014, y: 0.65518), (x: 0.55777, y: 0.68261),
         (x: 0.58724, y: 0.64921), (x: 0.60371, y: 0.60633), (x: 0.60419, y: 0.56179),
         (x: 0.54111, y: 0.54723), (x: 0.49991, y: 0.48651), (x: 0.50968, y: 0.42251),
         (x: 0.51944, y: 0.35851), (x: 0.57687, y: 0.31284), (x: 0.64143, y: 0.31775),
         (x: 0.70599, y: 0.32266), (x: 0.75586, y: 0.37648), (x: 0.75583, y: 0.44123)],
    ]
}

/// One of TellMac's two quote marks (0: the first, white; 1: the second, orange), placed as on the icon.
public struct QuoteMark: Shape {
    let index: Int
    public init(_ index: Int) { self.index = index }
    public func path(in rect: CGRect) -> Path {
        let p = Brand.quoteMarks[index]
        func point(_ i: Int) -> CGPoint { CGPoint(x: rect.minX + p[i].x * rect.width, y: rect.minY + p[i].y * rect.height) }
        var path = Path()
        path.move(to: point(0))
        var i = 1
        while i + 2 < p.count {
            path.addCurve(to: point(i + 2), control1: point(i), control2: point(i + 1))
            i += 3
        }
        path.closeSubpath()
        return path
    }
}

/// TellMac's app icon, drawn: the black shape with the two quote marks (the same as docs/brand/icon.svg).
public struct TellMacIcon: View {
    let size: CGFloat
    public init(size: CGFloat) { self.size = size }
    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: size * 0.2245, style: .continuous)
        ZStack {
            shape.fill(Brand.black)
            QuoteMark(0).fill(Brand.white)
            QuoteMark(1).fill(Brand.signal)
        }
        .frame(width: size, height: size)
        .overlay(shape.stroke(.white.opacity(0.1), lineWidth: 1))
        .shadow(color: .black.opacity(0.35), radius: size * 0.08, y: size * 0.04)
    }
}

// MARK: - What the window shows, and what its buttons do

/// Everything the setup window shows. TellMac.app fills it from live checks; the pictures use made-up values.
public struct SetupState {
    public enum Permission: Equatable, Sendable {
        case allowed
        /// Not asked yet: Allow shows macOS's own prompt.
        case notAllowed
        /// Asked and refused: Allow opens the page in System Settings.
        case denied
    }

    public enum Download: Equatable, Sendable {
        case checking
        case downloading(Double)
        /// On this Mac, being loaded into memory.
        case loading
        case ready
        /// Not on this Mac.
        case missing
        case failed(String)
    }

    public enum MicTest: Equatable, Sendable {
        case waiting
        case hearing(String)
        case heard(String)
        case nothing
    }

    public var step: SetupStep = .welcome
    /// Which way the last step change went, for the slide.
    public var forward = true
    public var microphone = Permission.notAllowed
    public var appControl = Permission.notAllowed
    public var menuBarIcon = true
    public var speech = Download.checking
    public var commandModel = Download.checking
    /// The command model's size on disk, e.g. "304 MB".
    public var modelSize = ""
    /// The command model comes with TellMac.app (D-024), rather than being downloaded.
    public var modelBuiltIn = true
    /// Recent microphone loudness (0…1), oldest first.
    public var levels: [Float] = []
    public var micTest = MicTest.waiting
    public var micName = "Microphone"
    public var talkKeyDown = false
    public var talkKeyWorks = false
    /// Another app holds the talk key.
    public var talkKeyTaken = false
    /// The key held to speak (D-027).
    public var talkKey = TalkKey.standard
    /// Waiting for a new talk key to be pressed.
    public var recordingKey = false
    /// Why the last key pressed while recording can't be the talk key.
    public var keyProblem: String?
    /// The modifiers held while recording (Carbon flags).
    public var heldModifiers: UInt32 = 0
    public var wakeWord = true
    /// The try-it commands that have run (`SetupState.tryIt`).
    public var tried: Set<String> = []
    /// What the pill said after the last command, for the try-it step's pill.
    public var lastDid: String?
    public var openAtLogin = true

    public init() {}

    /// The try-it step's commands: what to say, and the command that ticks it.
    public static let tryIt: [(say: String, id: String)] = [
        ("“Open Safari”", "open-app"),
        ("“Volume to 40”", "set-volume"),
        ("“Put this window on the left”", "left-half"),
    ]

    /// Why Continue can't be pressed yet, or nil when it can.
    public var blocker: String? {
        switch step {
        case .permissions:
            switch (microphone == .allowed, appControl == .allowed) {
            case (false, false): return "Allow the microphone and App control to continue"
            case (false, true): return "Allow the microphone to continue"
            case (true, false): return "Allow App control to continue"
            case (true, true): return nil
            }
        case .models:
            switch speech {
            case .ready: return nil
            case .failed: return "Speech recognition isn't available"
            default: return "Getting speech recognition ready…"
            }
        default:
            return nil
        }
    }
}

/// What the window's buttons do. The pictures use `.none`.
public struct SetupActions {
    public var next: @MainActor () -> Void = {}
    public var back: @MainActor () -> Void = {}
    public var allowMicrophone: @MainActor () -> Void = {}
    public var allowAppControl: @MainActor () -> Void = {}
    public var showMenuBarSettings: @MainActor () -> Void = {}
    public var openSoundSettings: @MainActor () -> Void = {}
    public var retryMicTest: @MainActor () -> Void = {}
    public var setWakeWord: @MainActor (Bool) -> Void = { _ in }
    public var setOpenAtLogin: @MainActor (Bool) -> Void = { _ in }
    public var changeTalkKey: @MainActor () -> Void = {}
    public var cancelTalkKeyChange: @MainActor () -> Void = {}
    public init() {}
    public static var none: SetupActions { SetupActions() }
}

// MARK: - Colours, dark and light

private extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255, opacity: opacity)
    }
}

/// The setup's colours. Dark is the approved design (graphite window, darker cards); light keeps the same
/// shapes on TellMac's white, with white cards. Signal orange stays the one accent, with black text on it.
struct Palette {
    let window, card, cardBorder, tile, tileIcon, line, text, secondary, green, note: Color
    let dimFill, dimText, keyFill, keyBorder, keyShadow, keyText, switchOff, track, stepDone, stepTodo, todo: Color
    let frame: Color
    let accent = Brand.signal
    let onAccent = Brand.black
    let switchOn = Color(hex: 0x34C759)

    static let dark = Palette(
        window: Brand.graphite, card: Color(hex: 0x26262A), cardBorder: .clear, tile: Color(hex: 0x34343A), tileIcon: .white,
        line: Color(hex: 0x2E2E33), text: .white, secondary: Color(hex: 0x9A9AA0), green: Color(hex: 0x33C759),
        note: Brand.signal.opacity(0.95),
        dimFill: Color(white: 0.25), dimText: .white.opacity(0.45), keyFill: Color(white: 0.22), keyBorder: Color(white: 0.34),
        keyShadow: .black.opacity(0.5), keyText: .white, switchOff: Color(white: 0.3), track: Color(white: 0.25),
        stepDone: Color(white: 0.55), stepTodo: Color(white: 0.3), todo: Color(white: 0.4), frame: Color(white: 0.25))

    static let light = Palette(
        window: Brand.white, card: .white, cardBorder: Color(hex: 0xE2E2E7), tile: Color(hex: 0xF0F0F3), tileIcon: Brand.graphite,
        line: Color(hex: 0xE2E2E7), text: Brand.graphite, secondary: Color(hex: 0x6E6E73), green: Color(hex: 0x1F8F3E),
        note: Color(hex: 0xB35F00),
        dimFill: Color(hex: 0xE5E5EA), dimText: Color(hex: 0xA1A1A6), keyFill: .white, keyBorder: Color(hex: 0xD1D1D6),
        keyShadow: Color(hex: 0xC7C7CC), keyText: Brand.graphite, switchOff: Color(hex: 0xDCDCE1), track: Color(hex: 0xE5E5EA),
        stepDone: Color(hex: 0xA1A1A6), stepTodo: Color(hex: 0xD8D8DD), todo: Color(hex: 0xC7C7CC), frame: .black.opacity(0.12))

    static func of(_ scheme: ColorScheme) -> Palette { scheme == .dark ? .dark : .light }
}

// MARK: - Pieces

/// A rounded card: the background of every row.
struct Card<Content: View>: View {
    @Environment(\.colorScheme) var scheme
    var padding: CGFloat = 14
    @ViewBuilder let content: Content
    var body: some View {
        let p = Palette.of(scheme)
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(p.card))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(p.cardBorder, lineWidth: 1))
    }
}

/// The orange capsule button; grey and dim while it can't be pressed.
struct AccentButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { AccentLabel(configuration: configuration) }

    struct AccentLabel: View {
        @Environment(\.colorScheme) var scheme
        @Environment(\.isEnabled) var enabled
        @State var hover = false
        let configuration: Configuration
        var body: some View {
            let p = Palette.of(scheme)
            configuration.label
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(enabled ? p.onAccent : p.dimText)
                .padding(.horizontal, 16).padding(.vertical, 7)
                .background(Capsule().fill(enabled ? p.accent : p.dimFill))
                .brightness(enabled ? (configuration.isPressed ? -0.08 : hover ? 0.05 : 0) : 0)
                .contentShape(Capsule())
                .onHover { hover = $0 }
                .animation(.easeOut(duration: 0.12), value: enabled)
        }
    }
}

/// A text button: secondary grey, or orange for an action inside a row.
struct TextButtonStyle: ButtonStyle {
    var accent = false
    func makeBody(configuration: Configuration) -> some View { Label(configuration: configuration, accent: accent) }

    struct Label: View {
        @Environment(\.colorScheme) var scheme
        @State var hover = false
        let configuration: Configuration
        let accent: Bool
        var body: some View {
            let p = Palette.of(scheme)
            configuration.label
                .font(.system(size: accent ? 12.5 : 13, weight: .medium))
                .foregroundStyle(accent ? (scheme == .dark ? p.accent : p.note) : (hover ? p.text : p.secondary))
                .opacity(configuration.isPressed ? 0.6 : 1)
                .contentShape(Rectangle())
                .onHover { hover = $0 }
        }
    }
}

struct Tick: View {
    @Environment(\.colorScheme) var scheme
    var text = "Allowed"
    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: "checkmark.circle.fill").font(.system(size: 13, weight: .semibold))
            Text(text).font(.system(size: 13, weight: .semibold))
        }
        .foregroundStyle(Palette.of(scheme).green)
        .transition(.scale(scale: 0.85).combined(with: .opacity))
    }
}

/// A square icon tile, as on the permission and model rows.
struct IconTile: View {
    @Environment(\.colorScheme) var scheme
    let symbol: String
    var body: some View {
        let p = Palette.of(scheme)
        Image(systemName: symbol)
            .font(.system(size: 16, weight: .semibold)).foregroundStyle(p.tileIcon)
            .frame(width: 36, height: 36)
            .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(p.tile))
    }
}

struct Keycap: View {
    @Environment(\.colorScheme) var scheme
    let label: String
    var wide = false
    var down = false
    var body: some View {
        let p = Palette.of(scheme)
        let key = RoundedRectangle(cornerRadius: 8, style: .continuous)
        Text(label)
            .font(.system(size: 15, weight: .medium))
            .foregroundStyle(p.keyText)
            .lineLimit(1).fixedSize()
            .padding(.horizontal, 14)
            .frame(minWidth: wide ? 120 : 56, minHeight: 44)
            .background(key.fill(p.keyFill).shadow(color: p.keyShadow, radius: 0, y: down ? 0 : 2))
            .overlay(key.stroke(down ? p.accent : p.keyBorder, lineWidth: down ? 1.5 : 1))
            .offset(y: down ? 2 : 0)
            .animation(.easeOut(duration: 0.08), value: down)
    }
}

/// The recorder's empty key, waiting to be pressed.
struct BlankKey: View {
    @Environment(\.colorScheme) var scheme
    let text: String
    var body: some View {
        let p = Palette.of(scheme)
        let key = RoundedRectangle(cornerRadius: 8, style: .continuous)
        Text(text)
            .font(.system(size: 14, weight: .medium))
            .foregroundStyle(p.secondary)
            .lineLimit(1).fixedSize()
            .padding(.horizontal, 16)
            .frame(minWidth: 56, minHeight: 44)
            .overlay(key.strokeBorder(p.accent, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])))
            .offset(y: 2)  // level with the held keys, which show pressed
    }
}

struct Wave: View {
    var heights: [CGFloat] = [0.35, 0.7, 1.0, 0.6, 0.3]
    var color: Color = Brand.signal
    var barWidth: CGFloat = 3
    var tall: CGFloat = 16
    var body: some View {
        HStack(spacing: barWidth * 0.8) {
            ForEach(heights.indices, id: \.self) { i in
                Capsule().fill(color).frame(width: barWidth, height: max(barWidth, tall * heights[i]))
            }
        }
        .frame(height: tall)
    }
}

/// The pill as it looks under the notch: always black, as on screen. `animated` moves its wave.
struct PillSketch: View {
    var symbol = "mic.fill"
    var tint = Brand.signal
    var caption: String? = "Open Safari and then YouTube"
    var result: String? = nil
    var animated = false
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: symbol).font(.system(size: 13, weight: .semibold)).foregroundStyle(tint)
                Spacer()
                if let result {
                    Text(result).font(.system(size: 12.5, weight: .medium)).foregroundStyle(.white).lineLimit(1)
                } else if animated {
                    TimelineView(.animation(minimumInterval: 1.0 / 30)) { context in
                        Wave(heights: Self.moving(at: context.date), color: tint.opacity(0.85))
                    }
                } else {
                    Wave(color: tint.opacity(0.8))
                }
            }
            if let caption {
                Text(caption).font(.system(size: 13, weight: .medium)).foregroundStyle(.white)
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 10)
        .frame(width: 340)
        .background(UnevenRoundedRectangle(bottomLeadingRadius: 18, bottomTrailingRadius: 18, style: .continuous).fill(.black))
        .shadow(color: .black.opacity(0.35), radius: 12, y: 4)
    }

    /// Five bars rising and falling, as when someone speaks.
    static func moving(at date: Date) -> [CGFloat] {
        let t = date.timeIntervalSinceReferenceDate
        return (0..<5).map { (i: Int) -> CGFloat in
            let phase: Double = t * 3.1 + Double(i) * 0.9
            return CGFloat(0.3 + 0.7 * abs(sin(phase)))
        }
    }
}

/// A permission row: icon, what it's for and when it's used, then Allow or a tick.
struct PermissionRow: View {
    @Environment(\.colorScheme) var scheme
    let symbol: String
    let title: String
    let reason: String
    var note: String? = nil
    var allowed = false
    var allowedText = "Allowed"
    var button = "Allow"
    var optional = false
    var action: @MainActor () -> Void = {}
    var body: some View {
        let p = Palette.of(scheme)
        Card {
            HStack(alignment: .top, spacing: 14) {
                IconTile(symbol: symbol)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(title).font(.system(size: 14, weight: .semibold)).foregroundStyle(p.text)
                        if optional { Text("optional").font(.system(size: 11)).foregroundStyle(p.secondary) }
                    }
                    Text(reason).font(.system(size: 12)).foregroundStyle(p.secondary).fixedSize(horizontal: false, vertical: true)
                    if let note, !allowed {
                        Text(note).font(.system(size: 11.5)).foregroundStyle(p.note).fixedSize(horizontal: false, vertical: true)
                            .padding(.top, 2)
                    }
                }
                Spacer(minLength: 12)
                Group {
                    if allowed { Tick(text: allowedText) } else { Button(button, action: action).buttonStyle(AccentButtonStyle()) }
                }
                .frame(minHeight: 36)
            }
            .animation(.easeOut(duration: 0.2), value: allowed)
        }
    }
}

/// A model row: its state on the right, and a progress bar while it downloads.
struct ProgressRow: View {
    @Environment(\.colorScheme) var scheme
    let symbol: String
    let title: String
    let detail: String
    let state: SetupState.Download
    var body: some View {
        let p = Palette.of(scheme)
        Card {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 12) {
                    IconTile(symbol: symbol)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title).font(.system(size: 14, weight: .semibold)).foregroundStyle(p.text)
                        Text(detail).font(.system(size: 12)).foregroundStyle(p.secondary)
                    }
                    Spacer()
                    trailing(p)
                }
                if case .downloading(let fraction) = state {
                    GeometryReader { g in
                        ZStack(alignment: .leading) {
                            Capsule().fill(p.track)
                            Capsule().fill(p.accent).frame(width: max(6, g.size.width * fraction))
                        }
                    }
                    .frame(height: 6)
                    .animation(.linear(duration: 0.2), value: fraction)
                }
            }
            .animation(.easeOut(duration: 0.2), value: state)
        }
    }

    @ViewBuilder func trailing(_ p: Palette) -> some View {
        switch state {
        case .ready: Tick(text: "Ready")
        case .downloading(let fraction):
            Text("\(Int(fraction * 100))%").font(.system(size: 13, weight: .semibold).monospacedDigit()).foregroundStyle(p.text)
        case .checking, .loading: ProgressView().controlSize(.small)
        case .missing: Text("Not yet").font(.system(size: 13, weight: .medium)).foregroundStyle(p.secondary)
        case .failed:
            HStack(spacing: 5) {
                Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 12))
                Text("Unavailable").font(.system(size: 13, weight: .medium))
            }
            .foregroundStyle(p.note)
        }
    }
}

/// A switch drawn with shapes; it's a real button with the switch's accessibility.
struct Switch: View {
    @Environment(\.colorScheme) var scheme
    let on: Bool
    let label: String
    var action: @MainActor (Bool) -> Void = { _ in }
    var body: some View {
        let p = Palette.of(scheme)
        Button { action(!on) } label: {
            ZStack(alignment: on ? .trailing : .leading) {
                Capsule().fill(on ? p.switchOn : p.switchOff).frame(width: 38, height: 22)
                Circle().fill(.white).frame(width: 18, height: 18).padding(2)
                    .shadow(color: .black.opacity(0.2), radius: 1, y: 1)
            }
            .animation(.spring(duration: 0.22, bounce: 0.2), value: on)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityValue(on ? "on" : "off")
        .accessibilityAddTraits(.isToggle)
    }
}

/// A slide and fade between steps, in the direction of travel.
struct StepSlide: ViewModifier {
    let x: CGFloat
    let opacity: Double
    func body(content: Content) -> some View { content.offset(x: x).opacity(opacity) }
}

// MARK: - The window

/// The setup window: steps along the top, the step's content, Back and Continue along the bottom.
/// `chrome` draws the window's frame and buttons too, for the pictures; the live window has its own.
public struct SetupWindowView: View {
    @Environment(\.colorScheme) var scheme
    let state: SetupState
    let actions: SetupActions
    let chrome: Bool
    /// Where the window's own buttons sit, from the top: the step dots line up with them.
    let buttonsCenter: CGFloat

    public static let size = CGSize(width: 680, height: 520)

    public init(state: SetupState, actions: SetupActions = .none, chrome: Bool = false, buttonsCenter: CGFloat = 22) {
        self.state = state
        self.actions = actions
        self.chrome = chrome
        self.buttonsCenter = buttonsCenter
    }

    var p: Palette { Palette.of(scheme) }
    var step: SetupStep { state.step }

    public var body: some View {
        VStack(spacing: 0) {
            header
            ZStack(alignment: .topLeading) {
                content
                    .padding(.horizontal, 40).padding(.top, 14)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .id(step)
                    .transition(.asymmetric(
                        insertion: .modifier(active: StepSlide(x: state.forward ? 36 : -36, opacity: 0), identity: StepSlide(x: 0, opacity: 1)),
                        removal: .modifier(active: StepSlide(x: state.forward ? -36 : 36, opacity: 0), identity: StepSlide(x: 0, opacity: 1))))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()
            footer
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .background {
            if chrome {
                RoundedRectangle(cornerRadius: 14, style: .continuous).fill(p.window)
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(p.frame, lineWidth: 1))
                    .shadow(color: .black.opacity(scheme == .dark ? 0.35 : 0.14), radius: 22, y: 10)
            } else {
                p.window
            }
        }
    }

    // MARK: Header and footer

    var header: some View {
        HStack(spacing: 8) {
            if chrome {
                HStack(spacing: 8) {
                    ForEach([Color(red: 1, green: 0.37, blue: 0.34), Color(red: 1, green: 0.74, blue: 0.18), Color(red: 0.16, green: 0.79, blue: 0.25)], id: \.self) {
                        Circle().fill($0).frame(width: 12, height: 12)
                    }
                }
                .frame(width: 52, alignment: .leading)
            } else {
                Color.clear.frame(width: 52, height: 1)
            }
            Spacer()
            HStack(spacing: 6) {
                ForEach(SetupStep.allCases, id: \.self) { s in
                    Capsule().fill(s == step ? p.accent : (s.rawValue < step.rawValue ? p.stepDone : p.stepTodo))
                        .frame(width: s == step ? 22 : 7, height: 7)
                }
            }
            .animation(.spring(duration: 0.3, bounce: 0.15), value: step)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Step \(step.rawValue + 1) of \(SetupStep.allCases.count): \(step.title)")
            Spacer()
            Text("\(step.rawValue + 1) of \(SetupStep.allCases.count)").font(.system(size: 11.5).monospacedDigit()).foregroundStyle(p.secondary)
                .frame(width: 52, alignment: .trailing)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 16)
        .frame(height: buttonsCenter * 2)
        .frame(height: max(44, buttonsCenter * 2), alignment: .top)
    }

    var footer: some View {
        HStack(spacing: 10) {
            if step != .welcome {
                Button("Back", action: actions.back).buttonStyle(TextButtonStyle())
                    .keyboardShortcut("[", modifiers: .command)
            }
            Spacer()
            if let blocker = state.blocker {
                Text(blocker).font(.system(size: 12)).foregroundStyle(p.secondary)
                    .transition(.opacity)
            }
            Button(nextTitle, action: actions.next)
                .buttonStyle(AccentButtonStyle())
                .disabled(state.blocker != nil)
                .keyboardShortcut(.defaultAction)
        }
        .animation(.easeOut(duration: 0.2), value: state.blocker)
        .padding(.horizontal, 24).frame(height: 64)
        .overlay(Rectangle().fill(p.line).frame(height: 1), alignment: .top)
    }

    var nextTitle: String {
        switch step {
        case .welcome: return "Get started"
        case .tryIt: return "Done"
        default: return "Continue"
        }
    }

    func heading(_ title: String, _ subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.system(size: 26, weight: .bold)).foregroundStyle(p.text)
            Text(subtitle).font(.system(size: 14)).foregroundStyle(p.secondary).fixedSize(horizontal: false, vertical: true)
        }
        .padding(.bottom, 18)
    }

    // MARK: The steps

    @ViewBuilder var content: some View {
        switch step {
        case .welcome: welcome
        case .permissions: permissions
        case .models: models
        case .micTest: micTest
        case .shortcut: shortcut
        case .tryIt: tryIt
        }
    }

    var welcome: some View {
        VStack(spacing: 0) {
            TellMacIcon(size: 68).padding(.bottom, 22)
            Text("Say what you want, and your Mac does it.").font(.system(size: 26, weight: .bold)).foregroundStyle(p.text)
            Text("Open apps, arrange windows, change settings, type and click, all by voice.\nEverything runs on your Mac; nothing you say leaves it.")
                .font(.system(size: 14)).foregroundStyle(p.secondary).multilineTextAlignment(.center).padding(.top, 8)
            PillSketch(animated: !chrome).padding(.top, 30)
            HStack(spacing: 6) {
                Image(systemName: "clock").font(.system(size: 12))
                Text("Setup takes about 2 minutes").font(.system(size: 12.5))
            }
            .foregroundStyle(p.secondary).padding(.top, 22)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    var permissions: some View {
        VStack(alignment: .leading, spacing: 10) {
            heading("Two permissions, and one optional", "Each is used only when you give a command. You can change them any time in System Settings.")
            PermissionRow(symbol: "mic.fill", title: "Microphone",
                          reason: "To hear your commands. Only while TellMac is listening; audio is never saved.",
                          note: state.microphone == .denied ? "Opens System Settings → Privacy & Security. Turn on TellMac, then come back: the tick appears by itself." : nil,
                          allowed: state.microphone == .allowed, button: state.microphone == .denied ? "Open Settings" : "Allow",
                          action: actions.allowMicrophone)
            PermissionRow(symbol: "cursorarrow.click.2", title: "App control",
                          reason: "To press buttons, type and arrange windows for you (Accessibility).",
                          note: state.appControl == .denied
                            ? "Turn on TellMac in Privacy & Security → Accessibility; the tick appears by itself. Already on? That's an older copy: remove it with −, then press Open Settings again."
                            : "Opens System Settings → Privacy & Security. Turn on TellMac, then come back: the tick appears by itself.",
                          allowed: state.appControl == .allowed, button: state.appControl == .denied ? "Open Settings" : "Allow",
                          action: actions.allowAppControl)
            PermissionRow(symbol: "menubar.rectangle", title: "Menu bar icon",
                          reason: "So TellMac's icon shows in the menu bar (System Settings → Menu Bar).",
                          note: "Hidden now. Turn on TellMac in System Settings → Menu Bar; on a Mac with a notch, fewer icons may help.",
                          allowed: state.menuBarIcon, allowedText: "Showing", button: "Open Settings", optional: true,
                          action: actions.showMenuBarSettings)
        }
    }

    var models: some View {
        VStack(alignment: .leading, spacing: 10) {
            heading("Getting the models", state.modelBuiltIn
                    ? "Both run on your Mac. TellMac's comes with the app; Apple's downloads once if needed."
                    : "Both run on your Mac. They download once.")
            ProgressRow(symbol: "waveform", title: "Speech recognition (English)", detail: speechDetail, state: state.speech)
            ProgressRow(symbol: "sparkles", title: "TellMac's command model", detail: modelDetail, state: state.commandModel)
            Text(modelNote).font(.system(size: 12)).foregroundStyle(p.secondary).fixedSize(horizontal: false, vertical: true).padding(.top, 6)
        }
    }

    var speechDetail: String {
        switch state.speech {
        case .checking: return "Apple's, built into macOS · checking"
        case .downloading: return "Downloading from Apple"
        case .loading: return "Apple's, built into macOS · getting ready"
        case .ready: return "Apple's, built into macOS"
        case .missing: return "Not on this Mac"
        case .failed(let why): return why
        }
    }

    var modelDetail: String {
        let size = state.modelSize.isEmpty ? "" : state.modelSize + " · "
        let place = state.modelBuiltIn ? "comes with TellMac" : "on this Mac"
        switch state.commandModel {
        case .checking: return "Checking"
        case .downloading: return size + "downloading"
        case .loading: return size + place + " · loading"
        case .ready: return size + place
        case .missing: return "Not on this Mac yet"
        case .failed: return "Couldn't be loaded"
        }
    }

    var modelNote: String {
        switch state.commandModel {
        case .downloading: return "You can continue while it downloads. Until then, TellMac knows its built-in phrases; sentences in your own words need the model."
        case .missing, .failed: return "TellMac knows its built-in phrases without it; sentences in your own words need the model."
        default: return "Built-in phrases work at once; the command model understands sentences in your own words."
        }
    }

    var micTest: some View {
        VStack(alignment: .leading, spacing: 0) {
            heading("Let's hear you", "Say anything. Your words should appear below as you speak.")
            Card(padding: 0) {
                VStack(spacing: 16) {
                    Wave(heights: waveHeights, color: p.accent, barWidth: 5, tall: 56)
                        .animation(.easeOut(duration: 0.08), value: state.levels)
                    micWords
                }
                .frame(maxWidth: .infinity).padding(.vertical, 26).padding(.horizontal, 24)
            }
            HStack(spacing: 6) {
                Image(systemName: "mic").font(.system(size: 12))
                Text(state.micName).font(.system(size: 12.5))
                Button("Change in Sound Settings…", action: actions.openSoundSettings).buttonStyle(TextButtonStyle(accent: true))
                    .padding(.leading, 4)
            }
            .foregroundStyle(p.secondary).padding(.top, 12)
        }
    }

    /// 24 bars: the last moments of the microphone's loudness, newest on the right.
    var waveHeights: [CGFloat] {
        let n = 24
        let recent = Array(state.levels.suffix(n))
        let padded = Array(repeating: Float(0), count: n - recent.count) + recent
        return padded.map { CGFloat(max(0.1, min(1, $0))) }
    }

    @ViewBuilder var micWords: some View {
        switch state.micTest {
        case .waiting:
            Text("Try “testing, one, two, three”").font(.system(size: 17, weight: .medium)).foregroundStyle(p.secondary)
                .frame(minHeight: 46)
        case .hearing(let words):
            Text(words.isEmpty ? "Listening…" : "“\(words)”").font(.system(size: 17, weight: .medium))
                .foregroundStyle(words.isEmpty ? p.secondary : p.text).multilineTextAlignment(.center).lineLimit(2)
                .frame(minHeight: 46)
        case .heard(let words):
            VStack(spacing: 10) {
                Text("“\(words)”").font(.system(size: 17, weight: .medium)).foregroundStyle(p.text).multilineTextAlignment(.center).lineLimit(2)
                HStack(spacing: 14) {
                    Tick(text: "Sounds good")
                    Button("Try again", action: actions.retryMicTest).buttonStyle(TextButtonStyle())
                }
            }
        case .nothing:
            VStack(spacing: 10) {
                Text("Nothing heard").font(.system(size: 17, weight: .medium)).foregroundStyle(p.text)
                HStack(spacing: 14) {
                    Text("Check the microphone below.").font(.system(size: 12.5)).foregroundStyle(p.secondary)
                    Button("Try again", action: actions.retryMicTest).buttonStyle(TextButtonStyle(accent: true))
                }
            }
        }
    }

    var shortcut: some View {
        VStack(alignment: .leading, spacing: 12) {
            heading("How you'll talk to it", "Hold the shortcut, say a command, let go.")
            Card(padding: 16) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 14) {
                        if state.recordingKey { recorder } else { keyRow(state.talkKey.keycaps, down: state.talkKeyDown) }
                        Spacer()
                        if !state.recordingKey {
                            Group {
                                if state.talkKeyTaken {
                                    Text("Another app is using it").font(.system(size: 12.5, weight: .medium)).foregroundStyle(p.note)
                                } else if state.talkKeyWorks {
                                    Tick(text: "Works")
                                } else {
                                    Text("Press it to try").font(.system(size: 13, weight: .medium)).foregroundStyle(p.secondary)
                                }
                            }
                            .animation(.easeOut(duration: 0.2), value: state.talkKeyWorks)
                        }
                    }
                    .frame(minHeight: 48)
                    Rectangle().fill(p.line).frame(height: 1)
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        Text(keyNote.text).font(.system(size: 12)).foregroundStyle(keyNote.warning ? p.note : p.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer()
                        if state.recordingKey {
                            Button("Cancel", action: actions.cancelTalkKeyChange).buttonStyle(TextButtonStyle())
                        } else {
                            Button("Change…", action: actions.changeTalkKey).buttonStyle(TextButtonStyle(accent: true))
                        }
                    }
                }
            }
            Card(padding: 16) {
                HStack(alignment: .top, spacing: 14) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Also listen for “Hey Mac”").font(.system(size: 14, weight: .semibold)).foregroundStyle(p.text)
                        Text("Hands-free. The microphone stays on while TellMac runs, and macOS shows its orange dot. Speech without “Hey Mac” is never kept.")
                            .font(.system(size: 12)).foregroundStyle(p.secondary).fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer()
                    Switch(on: state.wakeWord, label: "Also listen for Hey Mac", action: actions.setWakeWord)
                }
            }
            Text("Tip: say “Hey Mac, keep listening” to talk without the wake word; “that's all” to stop.")
                .font(.system(size: 12)).foregroundStyle(p.secondary)
        }
    }

    /// The talk key's keycaps, joined by "+".
    func keyRow(_ caps: [String], down: Bool) -> some View {
        HStack(spacing: 8) {
            ForEach(Array(caps.enumerated()), id: \.offset) { i, cap in
                if i > 0 { Text("+").foregroundStyle(p.secondary) }
                Keycap(label: cap, wide: cap == "space", down: down)
            }
        }
    }

    /// While recording: the modifiers being held, and an empty key for the rest.
    var recorder: some View {
        let held = TalkKey.modifierCaps(state.heldModifiers)
        return HStack(spacing: 8) {
            ForEach(Array(held.enumerated()), id: \.offset) { _, cap in
                Keycap(label: cap, down: true)
                Text("+").foregroundStyle(p.secondary)
            }
            BlankKey(text: held.isEmpty ? "Press the new shortcut" : "key")
        }
    }

    /// The line under the keys: conversation mode, the recorder's hint, or why a key can't be used.
    var keyNote: (text: String, warning: Bool) {
        if state.recordingKey {
            if let problem = state.keyProblem { return (problem, true) }
            return ("Hold ⌃ or ⌥ (and ⌘ if you like), then press a key. Esc cancels.", false)
        }
        if state.talkKeyTaken { return ("Quit the app that's using \(state.talkKey.text), or change the shortcut.", true) }
        return ("\(state.talkKey.conversationText) turns conversation mode on or off, to talk without holding a key.", false)
    }

    var tryIt: some View {
        VStack(alignment: .leading, spacing: 12) {
            heading("Try it", state.wakeWord
                    ? "Hold \(state.talkKey.text), or say “Hey Mac”, then each of these. Watch the pill at the top of the screen."
                    : "Hold \(state.talkKey.text) and say each of these. Watch the pill at the top of the screen.")
            HStack(alignment: .top, spacing: 18) {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(SetupState.tryIt, id: \.id) { item in tryRow(item.say, done: state.tried.contains(item.id)) }
                }
                .animation(.easeOut(duration: 0.2), value: state.tried)
                Spacer()
                Group {
                    if let did = state.lastDid {
                        PillSketch(symbol: "checkmark.circle.fill", tint: p.switchOn, caption: nil, result: did)
                    } else {
                        PillSketch(caption: "Open Safari", animated: !chrome)
                    }
                }
                .scaleEffect(0.8).frame(width: 280, height: 60)
            }
            Card(padding: 16) {
                HStack(alignment: .center, spacing: 14) {
                    Text("Open TellMac when you log in").font(.system(size: 14, weight: .semibold)).foregroundStyle(p.text)
                    Spacer()
                    Switch(on: state.openAtLogin, label: "Open TellMac when you log in", action: actions.setOpenAtLogin)
                }
            }
            .padding(.top, 8)
            Text("TellMac lives in the menu bar. Say “what can I say” any time for ideas.")
                .font(.system(size: 12)).foregroundStyle(p.secondary)
        }
    }

    func tryRow(_ text: String, done: Bool) -> some View {
        HStack(spacing: 10) {
            Image(systemName: done ? "checkmark.circle.fill" : "circle").font(.system(size: 16))
                .foregroundStyle(done ? p.green : p.todo)
                .contentTransition(.symbolEffect(.replace))
            Text(text).font(.system(size: 14, weight: .medium)).foregroundStyle(done ? p.secondary : p.text)
        }
    }
}

// MARK: - Pictures

@MainActor
public enum SetupPreview {
    /// What each step shows in the pictures (made-up values, as if partway through).
    static func sample(_ step: SetupStep) -> SetupState {
        var s = SetupState()
        s.step = step
        s.microphone = .allowed
        s.speech = .ready
        s.modelSize = "304 MB"
        s.micName = "MacBook Pro Microphone"
        switch step {
        case .permissions:
            s.microphone = .allowed
            s.appControl = .notAllowed
        case .models:
            s.appControl = .allowed
            s.commandModel = .ready
        case .micTest:
            s.levels = [0.15, 0.2, 0.3, 0.45, 0.6, 0.8, 1.0, 0.75, 0.9, 0.6, 0.4, 0.55, 0.7, 0.5, 0.35, 0.3, 0.45, 0.6, 0.4, 0.25, 0.2, 0.15, 0.1, 0.1]
            s.micTest = .heard("Testing, one, two, three")
        case .shortcut:
            s.talkKeyWorks = true
            s.wakeWord = true
        case .tryIt:
            s.tried = ["open-app", "set-volume"]
            s.lastDid = "Opened Safari"
        default:
            break
        }
        return s
    }

    /// The shortcut step while a new talk key is being recorded (D-027): ⌥A was refused, ⌃⌥ is held.
    static var recordingSample: SetupState {
        var s = sample(.shortcut)
        s.recordingKey = true
        s.heldModifiers = TalkKey.control | TalkKey.option
        s.keyProblem = TalkKey(keyCode: 0, modifiers: TalkKey.option, keyLabel: "A").ruleProblem
        return s
    }

    /// Every step drawn off screen at 2×, dark and light, as PNG data with a name ("2-permissions", "2-permissions-light"),
    /// and the talk-key recorder ("5-shortcut-change").
    public static func images() -> [(name: String, png: Data)] {
        let pictures = SetupStep.allCases.map { step in
            (name: "\(step.rawValue + 1)-\(step.title.lowercased().replacingOccurrences(of: " ", with: "-"))", state: sample(step))
        } + [(name: "5-shortcut-change", state: recordingSample)]
        return pictures.flatMap { picture in
            [ColorScheme.dark, .light].compactMap { scheme -> (name: String, png: Data)? in
                // A quiet light-grey backdrop (docs/brand/README.md).
                let view = SetupWindowView(state: picture.state, chrome: true)
                    .environment(\.colorScheme, scheme)
                    .padding(36)
                    .background(LinearGradient(colors: [Color(red: 0xF2 / 255, green: 0xF2 / 255, blue: 0xF4 / 255),
                                                        Color(red: 0xE4 / 255, green: 0xE4 / 255, blue: 0xE9 / 255)],
                                               startPoint: .topLeading, endPoint: .bottomTrailing))
                let renderer = ImageRenderer(content: view)
                renderer.scale = 2
                guard let image = renderer.nsImage, let tiff = image.tiffRepresentation,
                      let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) else { return nil }
                return (scheme == .dark ? picture.name : picture.name + "-light", png)
            }
        }
    }
}
