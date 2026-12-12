// TellMac on-screen test helper (T-005). Reads state; sends a key only when the named app is in front.
// Build: swiftc -O tests/starter-commands/onscreen/tmh.swift -o /tmp/tmh   (run from the repo root)
// Screenshots go to ./shots/ under the current folder; keep them out of the repo (they show your screen).
import AppKit
import ApplicationServices
@_silgen_name("CGSMainConnectionID") func CGSMainConnectionID() -> Int32
@_silgen_name("CGSGetActiveSpace") func CGSGetActiveSpace(_ cid: Int32) -> Int
@_silgen_name("CGSCopyManagedDisplaySpaces") func CGSCopyManagedDisplaySpaces(_ cid: Int32) -> CFArray
func get(_ e: AXUIElement, _ a: String) -> AnyObject? { var v: CFTypeRef?; return AXUIElementCopyAttributeValue(e, a as CFString, &v) == .success ? v as AnyObject? : nil }
func els(_ v: AnyObject?) -> [AXUIElement] { (v as? [AnyObject] ?? []).compactMap { CFGetTypeID($0) == AXUIElementGetTypeID() ? ($0 as! AXUIElement) : nil } }
func kids(_ e: AXUIElement) -> [AXUIElement] { els(get(e, "AXChildren")) }
func front() -> NSRunningApplication? {
  let sys = AXUIElementCreateSystemWide()
  guard let a = get(sys, "AXFocusedApplication") else { RunLoop.current.run(until: Date().addingTimeInterval(0.1)); return NSWorkspace.shared.frontmostApplication }
  var pid: pid_t = 0; AXUIElementGetPid(a as! AXUIElement, &pid); return NSRunningApplication(processIdentifier: pid) }
func app(_ bid: String) -> AXUIElement? { NSWorkspace.shared.runningApplications.first { $0.bundleIdentifier == bid }.map { AXUIElementCreateApplication($0.processIdentifier) } }
func wins(_ bid: String) -> [AXUIElement] { app(bid).map { els(get($0, "AXWindows")) } ?? [] }
func frame(_ w: AXUIElement) -> String {
  var p = CGPoint.zero, s = CGSize.zero
  if let pv = get(w, "AXPosition") { AXValueGetValue(pv as! AXValue, .cgPoint, &p) }; if let sv = get(w, "AXSize") { AXValueGetValue(sv as! AXValue, .cgSize, &s) }
  return "\(Int(p.x)),\(Int(p.y)) \(Int(s.width))x\(Int(s.height))" }
let codes: [String: CGKeyCode] = ["escape": 53, "return": 36, "a": 0, "l": 37, "n": 45, "w": 13, "space": 49, "left": 123, "right": 124, "1": 18]
func post(_ code: CGKeyCode, _ flags: CGEventFlags) { let src = CGEventSource(stateID: .hidSystemState); for d in [true, false] { let e = CGEvent(keyboardEventSource: src, virtualKey: code, keyDown: d)!; e.flags = flags; e.post(tap: .cghidEventTap); usleep(20_000) } }
func combo(_ s: String) -> (CGKeyCode, CGEventFlags) { var f: CGEventFlags = []; let p = s.split(separator: "+").map(String.init)
  for m in p.dropLast() { f.insert(["cmd": .maskCommand, "ctrl": .maskControl, "shift": .maskShift, "alt": .maskAlternate][m]!) }; return (codes[p.last!]!, f) }
let a = Array(CommandLine.arguments.dropFirst())
switch a[0] {
case "front": print(front()?.bundleIdentifier ?? "?")
case "space":
  let cid = CGSMainConnectionID(); let active = CGSGetActiveSpace(cid)
  for d in CGSCopyManagedDisplaySpaces(cid) as! [[String: Any]] {
    for (i, sp) in (d["Spaces"] as? [[String: Any]] ?? []).enumerated() {
      let id = sp["ManagedSpaceID"] as? Int ?? -1; let type = sp["type"] as? Int ?? -1
      var owner = ""
      if let wid = sp["fs_wid"] as? Int ?? ((sp["TileLayoutManager"] as? [String: Any])?["TileSpaces"] as? [[String: Any]])?.first?["fs_wid"] as? Int {
        let info = CGWindowListCopyWindowInfo([.optionIncludingWindow], CGWindowID(wid)) as? [[String: Any]] ?? []
        owner = info.first?[kCGWindowOwnerName as String] as? String ?? "wid \(wid)" }
      if a.count > 1 { print("space \(i + 1): id \(id) type \(type)\(id == active ? " ← current" : "")\(owner.isEmpty ? "" : " full-screen: \(owner)")") }
    } }
  if a.count == 1 { print(active) }
case "win":  // win <bundle>: windows with title, frame, flags
  for (i, w) in wins(a[1]).enumerated() { print("\(i): \"\(get(w, "AXTitle") as? String ?? "")\" \(frame(w)) min=\(get(w, "AXMinimized") as? Bool ?? false) full=\(get(w, "AXFullScreen") as? Bool ?? false) main=\(get(w, "AXMain") as? Bool ?? false)") }
case "count": print(wins(a[1]).count)
case "focused": if let e = app(a[1]), let w = get(e, "AXFocusedWindow") { print("\"\(get(w as! AXUIElement, "AXTitle") as? String ?? "")\" \(frame(w as! AXUIElement)) full=\(get(w as! AXUIElement, "AXFullScreen") as? Bool ?? false)") } else { print("none") }
case "key":  // key <bundle-that-must-be-in-front|not-vscode> <combo>
  let f = front()?.bundleIdentifier ?? "?"
  let ok = a[1] == "not-vscode" ? f != "com.microsoft.VSCode" : f == a[1]
  if ok { let (c, fl) = combo(a[2]); post(c, fl); print("sent \(a[2]) to \(f)") } else { print("REFUSED \(a[2]): front is \(f)") }
case "type":  // type <bundle> <text>
  guard front()?.bundleIdentifier == a[1] else { print("REFUSED typing: front is \(front()?.bundleIdentifier ?? "?")"); break }
  let src = CGEventSource(stateID: .hidSystemState)
  for ch in a[2] { let u = Array(String(ch).utf16); for d in [true, false] { let e = CGEvent(keyboardEventSource: src, virtualKey: 0, keyDown: d)!; e.keyboardSetUnicodeString(stringLength: u.count, unicodeString: u); e.post(tap: .cghidEventTap) }; usleep(8_000) }
  print("typed")
case "close":  // close <bundle> <exact title>: press that window's close button
  guard let w = wins(a[1]).first(where: { (get($0, "AXTitle") as? String) == a[2] }), let b = get(w, "AXCloseButton") else { print("no window \"\(a[2])\""); break }
  print("close \"\(a[2])\":", AXUIElementPerformAction(b as! AXUIElement, "AXPress" as CFString).rawValue)
case "unminimize": for w in wins(a[1]) { AXUIElementSetAttributeValue(w, "AXMinimized" as CFString, kCFBooleanFalse) }; print("unminimized")
case "text":  // text <bundle> [set <value>]: the focused window's text area
  guard let e = app(a[1]), let w = get(e, "AXFocusedWindow") else { print("no window"); break }
  func area(_ x: AXUIElement, _ d: Int) -> AXUIElement? { if (get(x, "AXRole") as? String) == "AXTextArea" { return x }; if d > 6 { return nil }; for k in kids(x) { if let f = area(k, d + 1) { return f } }; return nil }
  guard let t = area(w as! AXUIElement, 0) else { print("no text area"); break }
  if a.count > 3 { AXUIElementSetAttributeValue(t, "AXValue" as CFString, a[3] as CFString) }
  let v = get(t, "AXValue") as? String ?? ""; let sel = get(t, "AXSelectedText") as? String ?? ""
  print("text=\"\(v)\" selected=\(sel.count) chars")
case "fq":  // the Force Quit window: report or close
  let owners = ["com.apple.loginwindow", "com.apple.appkit.xpc.openAndSavePanelService"]
  var found = false
  for bid in owners { for w in wins(bid) where (get(w, "AXTitle") as? String ?? "").contains("Force Quit") { found = true
    if a.count > 1, let b = get(w, "AXCloseButton") { print("closing:", AXUIElementPerformAction(b as! AXUIElement, "AXPress" as CFString).rawValue) } } }
  print("force quit window open: \(found)")
case "hidden": print(NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular && $0.isHidden }.map { $0.bundleIdentifier ?? "?" })
case "shot":
  let out = "shots/\(a[1]).jpg"; let p = Process(); p.launchPath = "/usr/sbin/screencapture"; p.arguments = ["-x", "-t", "jpg", out]; p.launch(); p.waitUntilExit()
  let s = Process(); s.launchPath = "/usr/bin/sips"; s.arguments = ["-Z", "800", out, "--out", "shots/\(a[1])_s.jpg"]; s.standardOutput = FileHandle.nullDevice; s.launch(); s.waitUntilExit(); print("shot \(a[1])")
default: print("?")
}
