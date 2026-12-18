// TellMac.app (DECISIONS.md D-023): TellMac in the menu bar, with no Dock icon (LSUIElement in app/Info.plist),
// and its first-run setup window (D-019).
// `TellMac.app/Contents/MacOS/TellMac --self-test` checks the app's resources and command model without any
// window or permission prompt (scripts/make-app.sh runs it).

import AppKit
import TellMacCore
import TellMacModel

/// Prints where the resources were found, loads the commands and the command model, and asks it one sentence.
@MainActor
func selfTest() async -> Int32 {
    let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
    print("TellMac \(version), \(Bundle.main.bundlePath.hasSuffix(".app") ? "inside an app" : "not inside an app")")
    let inside = { (path: String) in path.hasPrefix(Bundle.main.bundlePath + "/Contents/Resources") ? "inside the app" : "OUTSIDE the app" }
    print("Commands bundle: \(inside(Catalog.resourceBundlePath))")
    let metallib = (Bundle.main.resourcePath ?? "") + "/mlx-swift_Cmlx.bundle/Contents/Resources/default.metallib"
    let hasMetallib = FileManager.default.fileExists(atPath: metallib)
    print("GPU library: \(hasMetallib ? "inside the app" : "MISSING")")
    // The setup window's size, drawn nowhere: macOS once made it a title bar taller than its views.
    var windowOK = true
    if #available(macOS 26.0, *) {
        _ = NSApplication.shared
        NSApp.setActivationPolicy(.prohibited)
        let window = SetupWindow.makeWindow()
        windowOK = window.frame.size == SetupWindowView.size
        print("Setup window: \(Int(window.frame.width))×\(Int(window.frame.height))\(windowOK ? "" : " (WRONG: should be 680×520)"), close button \(Int(SetupWindow.buttonsCenter(in: window))) pt from the top")
    }
    do {
        let catalog = try Catalog.bundled()
        print("Commands: \(catalog.commands.count)")
        let values = SlotValues.onThisMac(catalog: catalog)
        let model = try await CommandModel.load(catalog: catalog, values: values)
        let answer = try await model.ask("make it a bit quieter please")
        print("Command model: \(CommandModel.isBuiltIn ? "inside the app" : "OUTSIDE the app"), \(answer.steps.map(\.commandID).joined(separator: " > ")) (\(Int(answer.confidence * 100))%)")
        return hasMetallib && windowOK && CommandModel.isBuiltIn && answer.steps.first?.commandID == "volume-down" ? 0 : 1
    } catch {
        print("Failed: \(error)")
        return 1
    }
}

if CommandLine.arguments.contains("--self-test") {
    Task { @MainActor in exit(await selfTest()) }
    dispatchMain()
}

MainActor.assumeIsolated {
    guard #available(macOS 26.0, *) else {
        let alert = NSAlert()
        alert.messageText = "TellMac needs macOS 26 or later"
        alert.informativeText = "It uses Apple's on-device speech recognition from macOS 26."
        alert.runModal()
        exit(1)
    }
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    let engine = Engine()
    Engine.current = engine
    MenuBar.shared = MenuBar(engine: engine)
    engine.start()
    // The first time, the setup window (D-019). After that it listens at once, or as soon as a permission
    // that went missing is allowed again; the setup then opens at the permissions step to say so.
    let missing = engine.microphone != .allowed || engine.appControl != .allowed
    if !engine.settings.setupDone {
        SetupWindow.show(engine: engine)
    } else {
        engine.wantsListening = true
        if missing { SetupWindow.show(engine: engine, at: .permissions) } else { engine.startListening() }
    }
    app.run()
}
