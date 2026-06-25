import AppKit
import SwiftUI
import Combine

@MainActor
class MenuBarController {
    private var statusItem: NSStatusItem!
    private var popover: NSPopover!
    private var marqueeTimer: Timer?
    private var marqueeString: String = "♪"
    private var marqueeOffset: Int = 0
    private var cancellables = Set<AnyCancellable>()

    init(viewModel: LyricsViewModel) {
        setupStatusItem()
        setupPopover()
        observeViewModel(viewModel)
    }

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: 150)
        if let button = statusItem.button {
            button.title = "♪"
            button.action = #selector(togglePopover)
            button.target = self
        }
    }

    private func setupPopover() {
        popover = NSPopover()
        popover.contentViewController = NSHostingController(rootView: SettingsView())
        popover.behavior = .transient
    }

    private func observeViewModel(_ viewModel: LyricsViewModel) {
        viewModel.$currentTrackName
            .combineLatest(viewModel.$currentArtistName)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] track, artist in
                self?.updateMarquee(track: track, artist: artist)
            }
            .store(in: &cancellables)
    }

    private func updateMarquee(track: String, artist: String) {
        marqueeTimer?.invalidate()
        marqueeOffset = 0

        guard !track.isEmpty else {
            marqueeString = "♪"
            statusItem.button?.title = "♪"
            return
        }

        marqueeString = "♪  \(track) — \(artist)   "

        marqueeTimer = Timer.scheduledTimer(withTimeInterval: 0.15, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            let chars = Array(self.marqueeString)
            guard !chars.isEmpty else { return }
            let displayCount = min(22, chars.count)
            let start = self.marqueeOffset % chars.count
            var display = ""
            for i in 0..<displayCount {
                display.append(chars[(start + i) % chars.count])
            }
            self.statusItem.button?.title = display
            self.marqueeOffset = (self.marqueeOffset + 1) % chars.count
        }
    }

    @objc private func togglePopover() {
        if popover.isShown {
            popover.performClose(nil)
        } else if let button = statusItem.button {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        }
    }
}
