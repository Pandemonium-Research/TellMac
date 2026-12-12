// Probe used on 12 Dec 2026 to see whether menu section headings ("Halves", "Quarters")
// can be told apart from real items. They cannot (same role, no subrole); real Cocoa items
// carry an AXIdentifier such as "_zoomLeft:". Findings: FINDINGS.md F-006.
// Run: swift probe_headings.swift (needs the Accessibility permission).

import AppKit
import ApplicationServices
let pid = NSWorkspace.shared.runningApplications.first { $0.bundleIdentifier == "com.apple.finder" }!.processIdentifier
let app = AXUIElementCreateApplication(pid)
func get(_ e: AXUIElement, _ a: String) -> AnyObject? { var v: CFTypeRef?; return AXUIElementCopyAttributeValue(e, a as CFString, &v) == .success ? v as AnyObject? : nil }
func kids(_ e: AXUIElement) -> [AXUIElement] { (get(e, "AXChildren") as? [AnyObject] ?? []).map { $0 as! AXUIElement } }
var bar: CFTypeRef?; AXUIElementCopyAttributeValue(app, "AXMenuBar" as CFString, &bar)
for bi in kids(bar as! AXUIElement) where (get(bi, "AXTitle") as? String) == "Window" {
  for item in kids(kids(bi)[0]) where (get(item, "AXTitle") as? String) == "Move & Resize" {
    for sub in kids(kids(item)[0]).prefix(8) {
      var names: CFArray?; AXUIElementCopyAttributeNames(sub, &names)
      let t = get(sub, "AXTitle") as? String ?? ""
      print("\(t.isEmpty ? "<separator>" : t) | role=\(get(sub, "AXRole") as? String ?? "-") subrole=\(get(sub, "AXSubrole") as? String ?? "-") id=\(get(sub, "AXIdentifier") as? String ?? "-") attrs=\((names as? [String])?.count ?? 0)")
    }
  }
}
