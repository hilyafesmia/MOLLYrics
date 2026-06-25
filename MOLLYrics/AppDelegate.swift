import AppKit

@MainActor
class AppDelegate: NSObject, NSApplicationDelegate {
    var menuBarController: MenuBarController!
    var overlayWindowController: OverlayWindowController!
    var viewModel: LyricsViewModel!

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        viewModel = LyricsViewModel()
        menuBarController = MenuBarController(viewModel: viewModel)
        overlayWindowController = OverlayWindowController(viewModel: viewModel)

        let overlayVisible = UserDefaults.standard.object(forKey: "overlayVisible") as? Bool ?? true
        if overlayVisible {
            overlayWindowController.show()
        }
    }
}
