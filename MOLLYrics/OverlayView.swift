import SwiftUI
import AppKit

struct OverlayView: View {
    @ObservedObject var viewModel: LyricsViewModel
    let onResize: (CGSize) -> Void

    @AppStorage("overlayOpacity")  private var opacity:  Double = 0.85
    @AppStorage("overlayFontSize") private var fontSize: Double = 18.0

    var body: some View {
        ZStack {
            VisualEffectBlur()
                .opacity(opacity)
                .cornerRadius(12)

            lyricsContent
                .padding(.horizontal, 16)
                .padding(.vertical, 12)

            ResizeHandle(onDrag: onResize)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                .padding(4)
        }
        .frame(minWidth: 200, minHeight: 60)
    }

    @ViewBuilder
    private var lyricsContent: some View {
        switch viewModel.status {
        case .nothingPlaying:  placeholder("Nothing playing")
        case .loading:         placeholder("Loading lyrics…")
        case .noLyricsFound:   placeholder("No lyrics found")
        case .showing:
            VStack(alignment: .leading, spacing: 6) {
                if viewModel.activeIndex < viewModel.lines.count {
                    Text(viewModel.lines[viewModel.activeIndex].text)
                        .font(.system(size: fontSize, weight: .semibold, design: .rounded))
                        .foregroundColor(.primary)
                        .lineLimit(2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                if viewModel.activeIndex + 1 < viewModel.lines.count {
                    Text(viewModel.lines[viewModel.activeIndex + 1].text)
                        .font(.system(size: fontSize, weight: .semibold, design: .rounded))
                        .foregroundColor(.primary.opacity(0.4))
                        .lineLimit(2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func placeholder(_ text: String) -> some View {
        Text(text)
            .font(.system(size: fontSize, weight: .semibold, design: .rounded))
            .foregroundColor(.primary.opacity(0.4))
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Resize Handle

struct ResizeHandle: View {
    let onDrag: (CGSize) -> Void
    @State private var lastTranslation: CGSize = .zero

    var body: some View {
        Image(systemName: "arrow.up.left.and.arrow.down.right")
            .font(.system(size: 10, weight: .medium))
            .foregroundColor(.primary.opacity(0.35))
            .frame(width: 20, height: 20)
            .contentShape(Rectangle())
            .background(NonMovableBackground())
            .gesture(
                DragGesture(minimumDistance: 1, coordinateSpace: .global)
                    .onChanged { value in
                        let delta = CGSize(
                            width:  value.translation.width  - lastTranslation.width,
                            height: value.translation.height - lastTranslation.height
                        )
                        lastTranslation = value.translation
                        onDrag(delta)
                    }
                    .onEnded { _ in lastTranslation = .zero }
            )
            .onHover { inside in
                if inside { NSCursor.crosshair.push() }
                else { NSCursor.pop() }
            }
    }
}

struct NonMovableBackground: NSViewRepresentable {
    func makeNSView(context: Context) -> _NonMovableView { _NonMovableView() }
    func updateNSView(_ nsView: _NonMovableView, context: Context) {}
}

class _NonMovableView: NSView {
    override var mouseDownCanMoveWindow: Bool { false }
}

// MARK: - Visual Effect Blur

struct VisualEffectBlur: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .hudWindow
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }
    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}
