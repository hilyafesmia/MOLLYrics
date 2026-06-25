import SwiftUI

extension Notification.Name {
    static let overlayVisibilityChanged = Notification.Name("com.mollyrics.overlayVisibilityChanged")
}

struct SettingsView: View {
    @AppStorage("overlayVisible")  private var overlayVisible: Bool   = true
    @AppStorage("overlayOpacity")  private var opacity:        Double = 0.85
    @AppStorage("overlayFontSize") private var fontSize:       Double = 18.0

    @State private var cacheInfo:   CacheInfo = LRCLibService.shared.cacheInfo()
    @State private var showCleared: Bool      = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("MOLLYrics")
                .font(.headline)
                .frame(maxWidth: .infinity, alignment: .center)

            Divider()

            Toggle("Show Overlay", isOn: $overlayVisible)
                .onChange(of: overlayVisible) { newValue in
                    NotificationCenter.default.post(
                        name: .overlayVisibilityChanged,
                        object: newValue
                    )
                }

            Divider()

            VStack(alignment: .leading, spacing: 10) {
                Text("APPEARANCE").font(.caption2).foregroundColor(.secondary)

                VStack(alignment: .leading, spacing: 4) {
                    Text("Background Opacity: \(Int(opacity * 100))%")
                        .font(.caption).foregroundColor(.secondary)
                    Slider(value: $opacity, in: 0.2...1.0)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("Font Size: \(Int(fontSize))pt")
                        .font(.caption).foregroundColor(.secondary)
                    Slider(value: $fontSize, in: 12...28)
                }
            }

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                Text("CACHE").font(.caption2).foregroundColor(.secondary)

                Button("Clear Lyrics Cache") {
                    LRCLibService.shared.clearCache()
                    cacheInfo = LRCLibService.shared.cacheInfo()
                    showCleared = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2) { showCleared = false }
                }
                .frame(maxWidth: .infinity)

                Group {
                    if showCleared {
                        Text("Cache cleared").foregroundColor(.green)
                    } else {
                        Text("Cache: \(cacheInfo.description)").foregroundColor(.secondary)
                    }
                }
                .font(.caption)
            }

            Divider()

            Button("Quit MOLLYrics") { NSApplication.shared.terminate(nil) }
                .frame(maxWidth: .infinity)
        }
        .padding()
        .frame(width: 260)
        .onAppear { cacheInfo = LRCLibService.shared.cacheInfo() }
    }
}
