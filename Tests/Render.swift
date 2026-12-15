import SwiftUI

@MainActor
func render(
  _ name: String, session: Session, width: CGFloat = 792, height: CGFloat = 556,
  compact: Bool = false
) throws {
  _ = NSApplication.shared
  let size = NSSize(width: width, height: height)
  let w = NSWindow(
    contentRect: NSRect(origin: .zero, size: size),
    styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
    backing: .buffered, defer: false)
  w.titlebarAppearsTransparent = true
  w.titleVisibility = .hidden
  w.appearance = NSAppearance(named: .darkAqua)
  let view = NSHostingView(rootView: Captions(s: session, compact: compact))
  w.contentView = view
  w.setContentSize(size)
  w.displayIfNeeded()
  RunLoop.main.run(until: Date().addingTimeInterval(0.35))
  guard let root = view.superview, let rep = root.bitmapImageRepForCachingDisplay(in: root.bounds)
  else { throw CaptionError("No hosting surface") }
  root.cacheDisplay(in: root.bounds, to: rep)
  try rep.representation(using: .png, properties: [:])?.write(
    to: URL(fileURLWithPath: "docs/\(name).png"))
}
