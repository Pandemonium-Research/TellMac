// Safety built in (DECISIONS.md D-007): destructive actions need a key press or click, never voice.

import Darwin
import Foundation

/// Proof that the user confirmed one command with a key press or click.
/// Its initializer is private, so the only ways to get one are the `ask…` functions below,
/// which read a real key press. Nothing that hears speech can make one.
public struct Confirmation: Sendable {
    public let commandID: String
    private init(commandID: String) { self.commandID = commandID }
    /// For TellMac's panel only (NotchPanel.swift): made after a click on Run or ⌥Return. Not public,
    /// so nothing outside TellMacCore, and nothing driven by speech, can create a confirmation.
    init(panelAnswerFor commandID: String) { self.commandID = commandID }

    /// Asks on the terminal. Return confirms; Esc, any other key, or `timeout` seconds of nothing cancels.
    /// Reads from /dev/tty, so piped input can't confirm. Returns nil when cancelled or when there is no terminal.
    public static func askOnTerminal(commandID: String, prompt: String, timeout: TimeInterval = 10) -> Confirmation? {
        let fd = open("/dev/tty", O_RDWR)
        guard fd >= 0 else { return nil }
        defer { close(fd) }
        let line = "\(prompt)\nPress Return to run it, or Esc to cancel (cancels by itself after \(Int(timeout)) s): "
        _ = line.withCString { write(fd, $0, strlen($0)) }

        var saved = termios()
        guard tcgetattr(fd, &saved) == 0 else { return nil }
        var raw = saved
        raw.c_lflag &= ~tcflag_t(ICANON | ECHO)
        withUnsafeMutableBytes(of: &raw.c_cc) { cc in
            cc[Int(VMIN)] = 0
            cc[Int(VTIME)] = 1  // read() waits at most 0.1 s
        }
        tcsetattr(fd, TCSANOW, &raw)
        defer { tcsetattr(fd, TCSANOW, &saved) }
        tcflush(fd, TCIFLUSH)  // ignore keys typed before the question

        let deadline = Date().addingTimeInterval(timeout)
        var byte: UInt8 = 0
        while Date() < deadline {
            if read(fd, &byte, 1) == 1 {
                let confirmed = byte == 13 || byte == 10
                let answer = confirmed ? "confirmed\n" : "cancelled\n"
                _ = answer.withCString { write(fd, $0, strlen($0)) }
                return confirmed ? Confirmation(commandID: commandID) : nil
            }
        }
        _ = "timed out, cancelled\n".withCString { write(fd, $0, strlen($0)) }
        return nil
    }
}

/// Safety levels for commands found automatically, such as menu items
/// (rules in docs/starter-commands.md, "Safety levels").
public enum MenuSafety {
    /// Never by voice, whatever the title ends with.
    static let handsOnly = ["delete immediately", "erase", "format"]
    /// Destructive unless the title ends in "…", which means the app asks first with its own dialog.
    static let destructive = [
        "delete", "erase", "empty", "remove", "discard", "clear", "reset", "revert", "force quit", "quit all",
        "log out", "restart", "shut down", "send", "pay", "buy", "purchase", "uninstall", "format", "replace all",
    ]

    public static func classify(_ title: String) -> Safety {
        let t = title.trimmingCharacters(in: .whitespaces).lowercased()
        func startsWith(_ words: String) -> Bool { t == words || t.hasPrefix(words + " ") || t.hasPrefix(words + "…") }
        if handsOnly.contains(where: startsWith) { return .handsOnly }
        if t.hasSuffix("…") || t.hasSuffix("...") { return .run }
        if destructive.contains(where: startsWith) { return .confirm }
        return .run
    }
}
