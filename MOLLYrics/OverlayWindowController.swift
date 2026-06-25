import AppKit
import SwiftUI

class OverlayWindowController {
    private var panel: NSPanel!

    init(viewModel: LyricsViewModel) {
        setupPanel(viewModel: viewModel)
        restoreFrame()
        observeVisibility()
    }

    private func setupPanel(viewModel: LyricsViewModel) {
        panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 420, height: 100),
            styleMask: [.borderless, .nonactivatingPanel, .resizable],
            backing: .buffered,
            defer: false
        )
        panel.level = .floating
        panel.collectionBehavior = [
            .canJoinAllSpaces,      // visible on all virtual desktops
            .fullScreenAuxiliary    // visible over fullscreen apps
        ]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.isMovableByWindowBackground = true
        panel.minSize = NSSize(width: 200, height: 60)

        let overlayView = OverlayView(viewModel: viewModel) { [weak self] delta in
            self?.resize(by: delta)
        }
        panel.contentView = NSHostingView(rootView: overlayView)

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleWindowChange),
            name: NSWindow.didMoveNotification,
            object: panel
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleWindowChange),
            name: NSWindow.didResizeNotification,
            object: panel
        )
    }

    // MARK: - Resize

    func resize(by delta: CGSize) {
        let minW: CGFloat = 200
        let minH: CGFloat = 60
        let old = panel.frame

        let newW = max(minW, old.width  + CGFloat(delta.width))
        let newH = max(minH, old.height + CGFloat(delta.height))

        // Keep the top edge fixed: anchor = top-left
        let topEdge  = old.maxY
        let newFrame = NSRect(
            x:      old.origin.x,
            y:      topEdge - newH,
            width:  newW,
            height: newH
        )
        panel.setFrame(newFrame, display: true, animate: false)
    }

    // MARK: - Position / Size Persistence

    private func restoreFrame() {
        if let str = UserDefaults.standard.string(forKey: "overlayWindowFrame") {
            let frame = NSRectFromString(str)
            if frame != .zero {
                panel.setFrame(frame, display: false)
                return
            }
        }
        // Default: bottom-center of main screen
        if let screen = NSScreen.main {
            let sf  = screen.visibleFrame
            let w: CGFloat = 420
            let h: CGFloat = 100
            panel.setFrame(NSRect(x: sf.midX - w / 2, y: sf.minY + 60, width: w, height: h), display: false)
        }
    }

    @objc private func handleWindowChange() {
        UserDefaults.standard.set(NSStringFromRect(panel.frame), forKey: "overlayWindowFrame")
    }

    // MARK: - Visibility

    private func observeVisibility() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleVisibilityChange(_:)),
            name: .overlayVisibilityChanged,
            object: nil
        )
    }

    @objc private func handleVisibilityChange(_ n: Notification) {
        guard let visible = n.object as? Bool else { return }
        if visible { show() } else { hide() }
    }

    func show() { panel.orderFront(nil) }
    func hide() { panel.orderOut(nil) }
}
