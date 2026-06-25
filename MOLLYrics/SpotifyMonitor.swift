import Foundation
import AppKit

class SpotifyMonitor: ObservableObject {
    static let shared = SpotifyMonitor()

    @Published var nowPlaying: NowPlayingInfo?
    @Published var currentPosition: TimeInterval = 0

    private var localTimer: Timer?
    private var syncTimer: Timer?
    private var lastKnownPosition: TimeInterval = 0
    private var lastPositionUpdate: Date = Date()

    private let scriptQueue = DispatchQueue(label: "com.mollyrics.spotify.applescript", qos: .userInitiated)

    init() {
        DistributedNotificationCenter.default().addObserver(
            self,
            selector: #selector(playerInfoChanged(_:)),
            name: NSNotification.Name("com.spotify.client.PlaybackStateChanged"),
            object: nil
        )
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            self.checkCurrentState()
        }
    }

    @objc private func playerInfoChanged(_ notification: Notification) {
        guard let info = notification.userInfo else { return }
        let state = info["Player State"] as? String ?? "Stopped"

        DispatchQueue.main.async {
            if state == "Playing" {
                let durationMs = info["Duration"] as? Double ?? 0
                // Spotify sends current position in seconds in the notification
                let position = info["Playback Position"] as? Double ?? 0

                self.nowPlaying = NowPlayingInfo(
                    trackName:  info["Name"]   as? String ?? "",
                    artistName: info["Artist"] as? String ?? "",
                    albumName:  info["Album"]  as? String ?? "",
                    duration:   durationMs / 1000.0,
                    position:   position,
                    isPlaying:  true
                )
                self.setPosition(position)
                self.startPolling()
            } else {
                self.nowPlaying = nil
                self.stopPolling()
            }
        }
    }

    private func checkCurrentState() {
        scriptQueue.async {
            // Wrap in try so this silently does nothing if Spotify is not installed
            let script = NSAppleScript(source: """
                try
                    tell application "Spotify"
                        if player state is playing then
                            set t   to name of current track
                            set ar  to artist of current track
                            set al  to album of current track
                            -- Spotify duration is in milliseconds; convert to centiseconds
                            set dur to (round (duration of current track / 10)) as integer
                            set pos to (round (player position * 100)) as integer
                            return t & "||" & ar & "||" & al & "||" & (dur as string) & "||" & (pos as string)
                        end if
                    end tell
                end try
                return ""
            """)

            var error: NSDictionary?
            let result = script?.executeAndReturnError(&error)
            guard error == nil, let str = result?.stringValue, !str.isEmpty else { return }

            let parts = str.components(separatedBy: "||")
            guard parts.count == 5,
                  let durCentis = Int(parts[3]),
                  let posCentis = Int(parts[4]) else { return }

            let info = NowPlayingInfo(
                trackName:  parts[0],
                artistName: parts[1],
                albumName:  parts[2],
                duration:   TimeInterval(durCentis) / 100.0,
                position:   TimeInterval(posCentis) / 100.0,
                isPlaying:  true
            )

            DispatchQueue.main.async {
                self.nowPlaying = info
                self.setPosition(info.position)
                self.startPolling()
            }
        }
    }

    private func startPolling() {
        stopPolling()
        localTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            self?.extrapolatePosition()
        }
        syncTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
            self?.syncPosition()
        }
        syncPosition()
    }

    private func stopPolling() {
        localTimer?.invalidate(); localTimer = nil
        syncTimer?.invalidate();  syncTimer  = nil
    }

    private func extrapolatePosition() {
        let elapsed = Date().timeIntervalSince(lastPositionUpdate)
        currentPosition = lastKnownPosition + elapsed
    }

    private func syncPosition() {
        scriptQueue.async {
            let script = NSAppleScript(source: """
                try
                    tell application "Spotify"
                        if player state is playing then
                            return (round (player position * 100)) as integer
                        end if
                    end tell
                end try
                return -1
            """)

            var error: NSDictionary?
            let result = script?.executeAndReturnError(&error)
            guard error == nil, let result = result else { return }

            let centiseconds = result.int32Value
            guard centiseconds >= 0 else { return }

            DispatchQueue.main.async { self.setPosition(TimeInterval(centiseconds) / 100.0) }
        }
    }

    private func setPosition(_ position: TimeInterval) {
        lastKnownPosition = position
        lastPositionUpdate = Date()
        currentPosition = position
    }

    deinit {
        stopPolling()
        DistributedNotificationCenter.default().removeObserver(self)
    }
}
