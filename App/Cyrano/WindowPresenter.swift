import AppKit
import SwiftUI

/// Cyrano's own windows: one per id, brought to the front when shown again.
/// A closed window is released, so showing it again starts afresh.
final class WindowPresenter: NSObject, NSWindowDelegate {
  private var windows: [String: NSWindow] = [:]

  func show(id: String, title: String, size: CGSize, @ViewBuilder content: () -> some View) {
    NSApp.activate()
    if let window = windows[id] {
      window.makeKeyAndOrderFront(nil)
      return
    }
    let window = NSWindow(contentViewController: NSHostingController(rootView: content()))
    window.title = title
    window.setContentSize(size)
    window.styleMask = [.titled, .closable, .resizable]
    window.isReleasedWhenClosed = false
    window.delegate = self
    window.center()
    windows[id] = window
    window.makeKeyAndOrderFront(nil)
  }

  /// Makes the window as tall as its content, up to the screen's visible height, with the top
  /// edge in place; beyond that the content scrolls. On the next turn of the event loop: resizing
  /// a window during its own layout makes AppKit lay it out again.
  func fit(id: String, contentHeight: CGFloat) {
    DispatchQueue.main.async { [weak self] in
      guard let window = self?.windows[id], let screen = window.screen ?? NSScreen.main else {
        return
      }
      let wanted = window.frameRect(
        forContentRect: CGRect(
          origin: .zero, size: CGSize(width: 0, height: contentHeight.rounded(.up)))
      ).height
      let height = min(wanted, screen.visibleFrame.height)
      guard abs(height - window.frame.height) >= 1 else { return }
      var frame = window.frame
      frame.origin.y = max(frame.maxY - height, screen.visibleFrame.minY)
      frame.size.height = height
      window.setFrame(frame, display: true)
    }
  }

  func close(id: String) {
    windows[id]?.close()
  }

  func windowWillClose(_ notification: Notification) {
    windows = windows.filter { $0.value !== notification.object as? NSWindow }
  }
}

/// The credits of the standard About panel, centered like the rest of it: where the name comes
/// from, then the links. The panel shows the author and the license once, in the copyright line
/// under them (05 §4).
enum AboutCredits {
  static var text: NSAttributedString {
    let centered = NSMutableParagraphStyle()
    centered.alignment = .center
    // The label color at 60% reads as secondary and keeps 4.5:1 on the window, where the system's
    // secondary label color falls below it (05 §7).
    let body: [NSAttributedString.Key: Any] = [
      .font: NSFont.systemFont(ofSize: NSFont.smallSystemFontSize),
      .foregroundColor: NSColor.labelColor.withAlphaComponent(0.6),
      .paragraphStyle: centered,
    ]
    let name = String(
      localized:
        "Named after Cyrano de Bergerac, who wrote letters for Christian and helped him say it beautifully."
    )
    let credits = NSMutableAttributedString(string: name + "\n\n", attributes: body)
    let links = [
      (String(localized: "Source Code"), "https://github.com/dimdasci/cyrano"),
      (String(localized: "Documentation"), "https://dimdasci.github.io/cyrano"),
    ]
    for (index, (title, url)) in links.enumerated() {
      if index > 0 { credits.append(NSAttributedString(string: " · ", attributes: body)) }
      credits.append(
        NSAttributedString(string: title, attributes: body.merging([.link: url]) { $1 }))
    }
    return credits
  }
}
