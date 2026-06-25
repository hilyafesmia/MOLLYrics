import Foundation
import Combine

@MainActor
class LyricsViewModel: ObservableObject {
    @Published var lines: [LyricLine] = []
    @Published var activeIndex: Int = 0
    @Published var status: LyricsStatus = .nothingPlaying
    @Published var currentTrackName: String = ""
    @Published var currentArtistName: String = ""

    enum LyricsStatus {
        case nothingPlaying, loading, showing, noLyricsFound
    }

    private enum PlayerSource { case appleMusic, spotify }

    private let appleMusicMonitor = AppleMusicMonitor.shared
    private let spotifyMonitor    = SpotifyMonitor.shared
    private var lastActiveSource: PlayerSource = .appleMusic
    private var cancellables = Set<AnyCancellable>()
    private var lastTrackName: String = ""

    init() {
        // Track which source most recently started playing
        appleMusicMonitor.$nowPlaying
            .receive(on: DispatchQueue.main)
            .sink { [weak self] info in
                if info != nil { self?.lastActiveSource = .appleMusic }
                self?.resolveNowPlaying()
            }
            .store(in: &cancellables)

        spotifyMonitor.$nowPlaying
            .receive(on: DispatchQueue.main)
            .sink { [weak self] info in
                if info != nil { self?.lastActiveSource = .spotify }
                self?.resolveNowPlaying()
            }
            .store(in: &cancellables)

        // Forward position only from the currently active source
        appleMusicMonitor.$currentPosition
            .receive(on: DispatchQueue.main)
            .sink { [weak self] position in
                guard let self, self.isActive(.appleMusic) else { return }
                self.updateActiveIndex(at: position)
            }
            .store(in: &cancellables)

        spotifyMonitor.$currentPosition
            .receive(on: DispatchQueue.main)
            .sink { [weak self] position in
                guard let self, self.isActive(.spotify) else { return }
                self.updateActiveIndex(at: position)
            }
            .store(in: &cancellables)
    }

    // MARK: - Source resolution

    private func isActive(_ source: PlayerSource) -> Bool {
        let appleIsPlaying   = appleMusicMonitor.nowPlaying != nil
        let spotifyIsPlaying = spotifyMonitor.nowPlaying != nil
        switch (appleIsPlaying, spotifyIsPlaying) {
        case (true,  false): return source == .appleMusic
        case (false, true):  return source == .spotify
        case (true,  true):  return source == lastActiveSource  // both playing → last-active wins
        case (false, false): return false
        }
    }

    private func resolveNowPlaying() {
        let appleInfo   = appleMusicMonitor.nowPlaying
        let spotifyInfo = spotifyMonitor.nowPlaying
        switch (appleInfo, spotifyInfo) {
        case (let info?, nil):    handleNowPlayingChange(info)
        case (nil, let info?):    handleNowPlayingChange(info)
        case (nil, nil):          handleNowPlayingChange(nil)
        case (let a?, let s?):    handleNowPlayingChange(lastActiveSource == .spotify ? s : a)
        }
    }

    // MARK: - Now playing / lyrics

    private func handleNowPlayingChange(_ info: NowPlayingInfo?) {
        guard let info = info else {
            status = .nothingPlaying
            lines  = []
            currentTrackName  = ""
            currentArtistName = ""
            lastTrackName     = ""
            return
        }

        guard info.trackName != lastTrackName else { return }
        lastTrackName     = info.trackName
        currentTrackName  = info.trackName
        currentArtistName = info.artistName
        status = .loading
        lines  = []
        activeIndex = 0

        Task {
            let result = await LRCLibService.shared.fetchLyrics(
                track:    info.trackName,
                artist:   info.artistName,
                album:    info.albumName,
                duration: info.duration
            )
            if let result, !result.isEmpty {
                self.lines  = result
                self.status = .showing
            } else {
                self.status = .noLyricsFound
            }
        }
    }

    private func updateActiveIndex(at position: TimeInterval) {
        guard !lines.isEmpty else { return }
        let newIndex = LyricsSyncEngine.activeLineIndex(at: position, in: lines)
        if newIndex != activeIndex { activeIndex = newIndex }
    }
}
