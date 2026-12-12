// TellMac's first-run setup (proposal, for the user to approve; research in FINDINGS F-026). Six short steps,
// in the pill's dark style: welcome → permissions → models → microphone test → shortcut and wake word → try it.
// These views take plain values, so `tellmac setup-preview` can draw every step off screen now, and
// TellMac.app can drive the same views with live state later. Everything is drawn with shapes and text,
// not system controls, so the pictures match the app.

import SwiftUI

public enum SetupStep: Int, CaseIterable, Sendable {
    case welcome, permissions, models, micTest, shortcut, tryIt

    var title: String {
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

// MARK: - Style

enum SetupStyle {
    static let window = Color(white: 0.105)
    static let card = Color(white: 0.155)
    static let line = Color(white: 0.22)
    static let secondary = Color(white: 0.62)
    static let accent = Color(red: 0.04, green: 0.52, blue: 1.0)
    static let green = Color(red: 0.2, green: 0.78, blue: 0.35)
    static let orange = Color(red: 1.0, green: 0.62, blue: 0.04)
    static let purple = Color(red: 0.75, green: 0.35, blue: 0.95)
}

struct Capsuled: View {
    let text: String
    var fill: Color = SetupStyle.accent
    var dim = false
    var body: some View {
        Text(text)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(.white.opacity(dim ? 0.45 : 1))
            .padding(.horizontal, 16).padding(.vertical, 7)
            .background(Capsule().fill(dim ? Color(white: 0.25) : fill))
    }
}

struct Tick: View {
    var text = "Allowed"
    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: "checkmark.circle.fill").font(.system(size: 13, weight: .semibold))
            Text(text).font(.system(size: 13, weight: .semibold))
        }
        .foregroundStyle(SetupStyle.green)
    }
}

struct Keycap: View {
    let label: String
    var wide = false
    var body: some View {
        Text(label)
            .font(.system(size: 15, weight: .medium))
            .foregroundStyle(.white)
            .frame(minWidth: wide ? 120 : 56, minHeight: 44)
            .padding(.horizontal, 8)
            .background(RoundedRectangle(cornerRadius: 8).fill(Color(white: 0.22)))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color(white: 0.34), lineWidth: 1))
            .shadow(color: .black.opacity(0.5), radius: 0, y: 2)
    }
}

struct Wave: View {
    var heights: [CGFloat] = [0.35, 0.7, 1.0, 0.6, 0.3]
    var color: Color = SetupStyle.orange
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

/// The pill as it looks under the notch, for the welcome and try-it steps.
struct PillSketch: View {
    var symbol = "mic.fill"
    var tint = SetupStyle.orange
    var caption: String? = "Open Safari and then YouTube"
    var result: String? = nil
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: symbol).font(.system(size: 13, weight: .semibold)).foregroundStyle(tint)
                Spacer()
                if let result {
                    Text(result).font(.system(size: 12.5, weight: .medium)).foregroundStyle(.white)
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
        .background(UnevenRoundedRectangle(bottomLeadingRadius: 18, bottomTrailingRadius: 18).fill(.black))
        .shadow(color: .black.opacity(0.5), radius: 12, y: 4)
    }
}

/// A permission row: icon, what it's for and when it's used, then Allow or a tick.
struct PermissionRow: View {
    let symbol: String
    let title: String
    let reason: String
    var note: String? = nil
    var allowed = false
    var optional = false
    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .semibold)).foregroundStyle(.white)
                .frame(width: 36, height: 36)
                .background(RoundedRectangle(cornerRadius: 9).fill(SetupStyle.accent.opacity(0.85)))
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(title).font(.system(size: 14, weight: .semibold)).foregroundStyle(.white)
                    if optional { Text("optional").font(.system(size: 11)).foregroundStyle(SetupStyle.secondary) }
                }
                Text(reason).font(.system(size: 12)).foregroundStyle(SetupStyle.secondary).fixedSize(horizontal: false, vertical: true)
                if let note {
                    Text(note).font(.system(size: 11.5)).foregroundStyle(SetupStyle.orange.opacity(0.95)).fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 2)
                }
            }
            Spacer(minLength: 12)
            if allowed { Tick() } else { Capsuled(text: "Allow") }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 12).fill(SetupStyle.card))
    }
}

struct ProgressRow: View {
    let symbol: String
    let title: String
    let detail: String
    var progress: Double? = nil
    var done = false
    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 12) {
                Image(systemName: symbol).font(.system(size: 16, weight: .semibold)).foregroundStyle(.white)
                    .frame(width: 34, height: 34).background(RoundedRectangle(cornerRadius: 9).fill(Color(white: 0.24)))
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.system(size: 14, weight: .semibold)).foregroundStyle(.white)
                    Text(detail).font(.system(size: 12)).foregroundStyle(SetupStyle.secondary)
                }
                Spacer()
                if done { Tick(text: "Ready") } else if let progress { Text("\(Int(progress * 100))%").font(.system(size: 13, weight: .semibold).monospacedDigit()).foregroundStyle(.white) }
            }
            if let progress, !done {
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color(white: 0.25))
                        Capsule().fill(SetupStyle.accent).frame(width: g.size.width * progress)
                    }
                }
                .frame(height: 6)
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 12).fill(SetupStyle.card))
    }
}

/// A switch drawn with shapes.
struct SwitchSketch: View {
    var on: Bool
    var body: some View {
        ZStack(alignment: on ? .trailing : .leading) {
            Capsule().fill(on ? SetupStyle.green : Color(white: 0.3)).frame(width: 38, height: 22)
            Circle().fill(.white).frame(width: 18, height: 18).padding(2)
        }
    }
}

// MARK: - The window

/// The setup window: steps along the top, the step's content, Back and Continue along the bottom.
public struct SetupWindowSketch: View {
    let step: SetupStep
    public init(step: SetupStep) { self.step = step }

    public var body: some View {
        VStack(spacing: 0) {
            // Title bar: window buttons and the steps.
            HStack(spacing: 8) {
                ForEach([Color(red: 1, green: 0.37, blue: 0.34), Color(red: 1, green: 0.74, blue: 0.18), Color(red: 0.16, green: 0.79, blue: 0.25)], id: \.self) {
                    Circle().fill($0).frame(width: 12, height: 12)
                }
                Spacer()
                HStack(spacing: 6) {
                    ForEach(SetupStep.allCases, id: \.self) { s in
                        Capsule().fill(s == step ? Color.white : (s.rawValue < step.rawValue ? SetupStyle.accent : Color(white: 0.3)))
                            .frame(width: s == step ? 22 : 7, height: 7)
                    }
                }
                Spacer()
                Text("\(step.rawValue + 1) of \(SetupStep.allCases.count)").font(.system(size: 11.5)).foregroundStyle(SetupStyle.secondary)
                    .frame(width: 52, alignment: .trailing)
            }
            .padding(.horizontal, 16).frame(height: 44)

            content
                .padding(.horizontal, 40).padding(.top, 14)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)

            // Bottom bar.
            HStack {
                if step != .welcome { Text("Back").font(.system(size: 13, weight: .medium)).foregroundStyle(SetupStyle.secondary) }
                Spacer()
                footerNote
                bottomButton
            }
            .padding(.horizontal, 24).frame(height: 64)
            .overlay(Rectangle().fill(SetupStyle.line).frame(height: 1), alignment: .top)
        }
        .frame(width: 680, height: 520)
        .background(RoundedRectangle(cornerRadius: 14).fill(SetupStyle.window))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color(white: 0.25), lineWidth: 1))
        .environment(\.colorScheme, .dark)
    }

    @ViewBuilder var footerNote: some View {
        switch step {
        case .permissions:
            Text("Allow App control to continue").font(.system(size: 12)).foregroundStyle(SetupStyle.secondary).padding(.trailing, 10)
        default: EmptyView()
        }
    }

    @ViewBuilder var bottomButton: some View {
        switch step {
        case .welcome: Capsuled(text: "Get started")
        case .permissions: Capsuled(text: "Continue", dim: true)
        case .tryIt: Capsuled(text: "Done")
        default: Capsuled(text: "Continue")
        }
    }

    func heading(_ title: String, _ subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.system(size: 26, weight: .bold)).foregroundStyle(.white)
            Text(subtitle).font(.system(size: 14)).foregroundStyle(SetupStyle.secondary).fixedSize(horizontal: false, vertical: true)
        }
        .padding(.bottom, 18)
    }

    @ViewBuilder var content: some View {
        switch step {
        case .welcome:
            VStack(spacing: 0) {
                PillSketch().padding(.bottom, 34)
                Text("Say what you want, and your Mac does it.").font(.system(size: 26, weight: .bold)).foregroundStyle(.white)
                Text("Open apps, arrange windows, change settings, type and click, all by voice.\nEverything runs on your Mac; nothing you say leaves it.")
                    .font(.system(size: 14)).foregroundStyle(SetupStyle.secondary).multilineTextAlignment(.center).padding(.top, 8)
                HStack(spacing: 6) {
                    Image(systemName: "clock").font(.system(size: 12))
                    Text("Setup takes about 2 minutes").font(.system(size: 12.5))
                }
                .foregroundStyle(SetupStyle.secondary).padding(.top, 22)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

        case .permissions:
            VStack(alignment: .leading, spacing: 10) {
                heading("Two permissions, and one optional", "Each is used only when you give a command. You can change them any time in System Settings.")
                PermissionRow(symbol: "mic.fill", title: "Microphone", reason: "To hear your commands. Only while TellMac is listening; audio is never saved.", allowed: true)
                PermissionRow(symbol: "cursorarrow.click.2", title: "App control",
                              reason: "To press buttons, type and arrange windows for you (Accessibility).",
                              note: "Opens System Settings → Privacy & Security. Turn on TellMac, then come back: the tick appears by itself.")
                PermissionRow(symbol: "menubar.rectangle", title: "Menu bar icon", reason: "So TellMac's icon shows in the menu bar (System Settings → Menu Bar).", allowed: true, optional: true)
            }

        case .models:
            VStack(alignment: .leading, spacing: 10) {
                heading("Getting the models", "Both run on your Mac. They download once.")
                ProgressRow(symbol: "waveform", title: "Speech recognition (English)", detail: "Apple's, built into macOS", done: true)
                ProgressRow(symbol: "sparkles", title: "TellMac's command model", detail: "304 MB · about 1 minute left", progress: 0.62)
                Text("You can continue while it downloads. Until then, TellMac knows its built-in phrases; sentences in your own words need the model.")
                    .font(.system(size: 12)).foregroundStyle(SetupStyle.secondary).padding(.top, 6)
            }

        case .micTest:
            VStack(alignment: .leading, spacing: 0) {
                heading("Let's hear you", "Say anything. Your words should appear below as you speak.")
                VStack(spacing: 16) {
                    Wave(heights: [0.2, 0.35, 0.55, 0.8, 1.0, 0.75, 0.9, 0.6, 0.4, 0.55, 0.3, 0.2], color: SetupStyle.orange, barWidth: 5, tall: 56)
                    Text("“Testing, one, two, three”").font(.system(size: 17, weight: .medium)).foregroundStyle(.white)
                    Tick(text: "Sounds good")
                }
                .frame(maxWidth: .infinity).padding(.vertical, 26)
                .background(RoundedRectangle(cornerRadius: 12).fill(SetupStyle.card))
                HStack(spacing: 6) {
                    Image(systemName: "mic").font(.system(size: 12))
                    Text("MacBook Pro Microphone").font(.system(size: 12.5))
                    Image(systemName: "chevron.up.chevron.down").font(.system(size: 10))
                }
                .foregroundStyle(SetupStyle.secondary).padding(.top, 12)
            }

        case .shortcut:
            VStack(alignment: .leading, spacing: 12) {
                heading("How you'll talk to it", "Hold the shortcut, say a command, let go.")
                HStack(spacing: 14) {
                    HStack(spacing: 8) { Keycap(label: "⌥ option"); Text("+").foregroundStyle(SetupStyle.secondary); Keycap(label: "space", wide: true) }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 6) {
                        Tick(text: "Works")
                        Text("Change").font(.system(size: 12.5, weight: .medium)).foregroundStyle(SetupStyle.accent)
                    }
                }
                .padding(16).background(RoundedRectangle(cornerRadius: 12).fill(SetupStyle.card))
                HStack(alignment: .top, spacing: 14) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Also listen for “Hey Mac”").font(.system(size: 14, weight: .semibold)).foregroundStyle(.white)
                        Text("Hands-free. The microphone stays on while TellMac runs, and macOS shows its orange dot. Speech without “Hey Mac” is never kept.")
                            .font(.system(size: 12)).foregroundStyle(SetupStyle.secondary).fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer()
                    SwitchSketch(on: true)
                }
                .padding(16).background(RoundedRectangle(cornerRadius: 12).fill(SetupStyle.card))
                Text("Tip: say “Hey Mac, keep listening” to talk without the wake word; “that's all” to stop.")
                    .font(.system(size: 12)).foregroundStyle(SetupStyle.secondary)
            }

        case .tryIt:
            VStack(alignment: .leading, spacing: 12) {
                heading("Try it", "Hold ⌥Space and say each of these. Watch the pill at the top of the screen.")
                HStack(alignment: .top, spacing: 18) {
                    VStack(alignment: .leading, spacing: 10) {
                        tryRow("“Open Safari”", done: true)
                        tryRow("“Volume to 40”", done: true)
                        tryRow("“Put this window on the left”", done: false)
                    }
                    Spacer()
                    PillSketch(symbol: "square.grid.2x2.fill", tint: SetupStyle.green, caption: nil, result: "Opened Safari").scaleEffect(0.8).frame(width: 280)
                }
                HStack(alignment: .top, spacing: 14) {
                    Text("Open TellMac when you log in").font(.system(size: 14, weight: .semibold)).foregroundStyle(.white)
                    Spacer()
                    SwitchSketch(on: true)
                }
                .padding(16).background(RoundedRectangle(cornerRadius: 12).fill(SetupStyle.card)).padding(.top, 8)
                Text("TellMac lives in the menu bar. Say “what can I say” any time for ideas.")
                    .font(.system(size: 12)).foregroundStyle(SetupStyle.secondary)
            }
        }
    }

    func tryRow(_ text: String, done: Bool) -> some View {
        HStack(spacing: 10) {
            Image(systemName: done ? "checkmark.circle.fill" : "circle").font(.system(size: 16)).foregroundStyle(done ? SetupStyle.green : Color(white: 0.4))
            Text(text).font(.system(size: 14, weight: .medium)).foregroundStyle(done ? SetupStyle.secondary : .white)
        }
    }
}

// MARK: - Pictures

@MainActor
public enum SetupPreview {
    /// Every step drawn off screen at 2×, as PNG data with a name.
    public static func images() -> [(name: String, png: Data)] {
        SetupStep.allCases.compactMap { step in
            let view = SetupWindowSketch(step: step).padding(30).background(
                LinearGradient(colors: [Color(red: 0.36, green: 0.52, blue: 0.78), Color(red: 0.62, green: 0.48, blue: 0.72)],
                               startPoint: .topLeading, endPoint: .bottomTrailing))
            let renderer = ImageRenderer(content: view)
            renderer.scale = 2
            guard let image = renderer.nsImage, let tiff = image.tiffRepresentation,
                  let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) else { return nil }
            return ("\(step.rawValue + 1)-\(step.title.lowercased().replacingOccurrences(of: " ", with: "-"))", png)
        }
    }
}
