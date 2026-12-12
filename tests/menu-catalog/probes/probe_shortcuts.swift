// Probe used on 12 Dec 2026 to find why some Finder shortcuts printed wrongly or not at all.
// Prints the raw Accessibility values (key character, modifiers, glyph, virtual key) of a
// few named Finder menu items. Findings: FINDINGS.md F-006. Run: swift probe_shortcuts.swift
// Needs the Accessibility permission for the app it is run from.

import AppKit
import ApplicationServices
let pid = NSWorkspace.shared.runningApplications.first { $0.bundleIdentifier == "com.apple.finder" }!.processIdentifier
let app = AXUIElementCreateApplication(pid)
func get(_ e: AXUIElement, _ a: String) -> AnyObject? { var v: CFTypeRef?; return AXUIElementCopyAttributeValue(e, a as CFString, &v) == .success ? v as AnyObject? : nil }
func kids(_ e: AXUIElement) -> [AXUIElement] { (get(e, "AXChildren") as? [AnyObject] ?? []).map { $0 as! AXUIElement } }
let wanted: Set<String> = ["Centre", "Restart", "Restart…", "Shut Down", "Shut Down…", "Emoji & Symbols", "Start Dictation…", "Halves", "Quarters", "Left", "Return to Previous Size", "Eject", "Fill"]
func walk(_ menu: AXUIElement, _ path: String) {
  for item in kids(menu) {
    let t = get(item, "AXTitle") as? String ?? ""
    let sub = kids(item)
    if !sub.isEmpty { for m in sub { walk(m, path + " > " + t) } ; continue }
    if wanted.contains(t) {
      let ch = (get(item, "AXMenuItemCmdChar") as? String).map { $0.unicodeScalars.map { String(format: "U+%04X", $0.value) }.joined() } ?? "nil"
      let mods = get(item, "AXMenuItemCmdModifiers") as? Int ?? -1
      let glyph = get(item, "AXMenuItemCmdGlyph") as? Int ?? -1
      let vk = get(item, "AXMenuItemCmdVirtualKey") as? Int ?? -1
      let en = get(item, "AXEnabled") as? Bool ?? true
      let names = (get(item, "AXAttributeNames") as? [String]) ?? []
      var nm: CFArray?; AXUIElementCopyAttributeNames(item, &nm)
      print("\(path) > \(t) | char=\(ch) mods=\(mods) (0x\(String(mods, radix: 16))) glyph=\(glyph) vk=\(vk) enabled=\(en)")
      _ = names
    }
  }
}
var bar: CFTypeRef?; AXUIElementCopyAttributeValue(app, "AXMenuBar" as CFString, &bar)
for bi in kids(bar as! AXUIElement) { let t = get(bi, "AXTitle") as? String ?? "?"; for m in kids(bi) { walk(m, t) } }
// attribute names available on one item, to spot anything about section headers or fn
var item: AXUIElement?
for bi in kids(bar as! AXUIElement) where (get(bi, "AXTitle") as? String) == "Window" { item = kids(kids(bi)[0]).first }
var names: CFArray?; AXUIElementCopyAttributeNames(item!, &names); print("attributes:", (names as? [String]) ?? [])
