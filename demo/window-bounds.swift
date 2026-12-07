// Helpers for record.sh, about the main window of a process.
//   window-bounds bounds <pid>    print its bounds as "x,y,w,h" in points, from
//                                 the top-left of the main display
//   window-bounds activate <pid>  bring the app to the front, with focus
//   window-bounds front <pid>     succeed only if its window is the frontmost
//   window-bounds focused <pid>   succeed only if the app is the active one
//   window-bounds covered <pid>   succeed, naming them, if other apps' windows
//                                 (a floating quick terminal, say) lie over it
//   window-bounds pointer-away <pid>  move the mouse pointer off the window, if
//                                 it is over it: screen recordings show it
import AppKit
import CoreGraphics
import Foundation

let args = CommandLine.arguments
guard args.count == 3, let pid = Int32(args[2]) else {
    FileHandle.standardError.write("usage: window-bounds bounds|activate|front <pid>\n".data(using: .utf8)!)
    exit(2)
}

// On-screen app windows, front to back.
func windows() -> [[String: Any]] {
    let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
        as? [[String: Any]] ?? []
    return list.filter {
        ($0[kCGWindowLayer as String] as? Int) == 0
            && (($0[kCGWindowBounds as String] as? [String: Double])?["Width"] ?? 0) > 100
    }
}

func owner(_ window: [String: Any]) -> Int32? {
    (window[kCGWindowOwnerPID as String] as? Int).map { Int32($0) }
}

switch args[1] {
case "bounds":
    guard let window = windows().first(where: { owner($0) == pid }),
          let b = window[kCGWindowBounds as String] as? [String: Double],
          let x = b["X"], let y = b["Y"], let w = b["Width"], let h = b["Height"]
    else { exit(1) }
    print("\(Int(x)),\(Int(y)),\(Int(w)),\(Int(h))")
case "activate":
    guard let app = NSRunningApplication(processIdentifier: pid) else { exit(1) }
    exit(app.activate(options: [.activateAllWindows]) ? 0 : 1)
case "front":
    exit(windows().first.flatMap(owner) == pid && NSWorkspace.shared.frontmostApplication?.processIdentifier == pid ? 0 : 1)
case "focused":
    exit(NSWorkspace.shared.frontmostApplication?.processIdentifier == pid ? 0 : 1)
case "pointer-away":
    guard let window = windows().first(where: { owner($0) == pid }),
          let b = window[kCGWindowBounds as String] as? [String: Double],
          let x = b["X"], let y = b["Y"], let w = b["Width"], let h = b["Height"],
          let at = CGEvent(source: nil)?.location
    else { exit(1) }
    let frame = CGRect(x: x, y: y, width: w, height: h).insetBy(dx: -24, dy: -24)
    if frame.contains(at) {
        CGWarpMouseCursorPosition(CGPoint(x: frame.maxX + 40, y: frame.maxY + 40))
    }
case "covered":
    // Every on-screen window, any layer, front to back: those before ours that
    // overlap it and are not see-through. The Dock's full-screen layer is
    // invisible in a recording, so it doesn't count, nor does the Window
    // Server's mouse pointer: pointer-away moves that off the window.
    let system: Set<String> = ["Dock", "Window Server"]
    let all = (CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
        as? [[String: Any]] ?? []).filter { !system.contains($0[kCGWindowOwnerName as String] as? String ?? "") }
    func rect(_ w: [String: Any]) -> CGRect? {
        guard let b = w[kCGWindowBounds as String] as? [String: Double] else { return nil }
        return CGRect(x: b["X"] ?? 0, y: b["Y"] ?? 0, width: b["Width"] ?? 0, height: b["Height"] ?? 0)
    }
    guard let mine = all.firstIndex(where: { owner($0) == pid && ($0[kCGWindowLayer as String] as? Int) == 0 }),
          let frame = rect(all[mine])
    else { exit(1) }
    let over = all[..<mine].filter {
        owner($0) != pid && ($0[kCGWindowAlpha as String] as? Double ?? 1) > 0
            && (rect($0)?.intersects(frame) ?? false)
    }.map { $0[kCGWindowOwnerName as String] as? String ?? "?" }
    guard !over.isEmpty else { exit(1) }
    print(Set(over).sorted().joined(separator: ", "))
case "who":
    let w = windows().first
    let name = w?[kCGWindowOwnerName as String] as? String ?? "-"
    let front = NSWorkspace.shared.frontmostApplication
    print("top window: \(name) pid \(w.flatMap(owner) ?? 0); frontmost app: \(front?.localizedName ?? "-") pid \(front?.processIdentifier ?? 0)")
default:
    exit(2)
}
