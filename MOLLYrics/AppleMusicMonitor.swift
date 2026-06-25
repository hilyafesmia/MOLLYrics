import Foundation
import AppKit

class AppleMusicMonitor: ObservableObject {
    static let shared = AppleMusicMonitor()

    @Published var nowPlaying: NowPlayingInfo?
    @Published var currentPosition: TimeInterval = 0

    private var localTimer: Timer?     // 0.1s extrapolation for smooth lyric transitions
    private var syncTimer: Timer?      // 1.5s AppleScript sync for accuracy
    private var lastKnownPosition: TimeInterval = 0
    private var lastPositionUpdate: Date = Date()

    private let scriptQueue = DispatchQueue(label: "com.mollyrics.applescript", qos: .userInitiated)

    init() {
        DistributedNotificationCenter.default().addObserver(
            self,
            selector: #selector(playerInfoChanged(_:)),
            name: NSNotification.Name("com.apple.Music.playerInfo"),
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
                let durationMs = info["Total Time"] as? Double ?? 0
                self.nowPlaying = NowPlayingInfo(
                    trackName:  info["Name"]   as? String ?? "",
                    artistName: info["Artist"] as? String ?? "",
                    albumName:  info["Album"]  as? String ?? "",
                    duration:   durationMs / 1000.0,
                    position:   0,
                    isPlaying:  true
                )
                self.startPolling()
            } else {
                self.nowPlaying = nil
                self.stopPolling()
            }
        }
    }

    private func checkCurrentState() {
        scriptQueue.async {
            let script = NSAppleScript(source: """
                try
                    tell application "Music"
                        if player state is playing then
                            set t   to name of current track
                            set ar  to artist of current track
                            set al  to album of current track
                            set dur to (round (duration of current track * 100)) as integer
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

        // Fast local timer extrapolates position between AppleScript syncs
        localTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            self?.extrapolatePosition()
        }

        // Slow AppleScript sync corrects drift every 1.5 seconds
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
                tell application "Music"
                    if player state is playing then
                        return (round (player position * 100)) as integer
                    end if
                end tell
                return -1
            """)

            var error: NSDictionary?
            let result = script?.executeAndReturnError(&error)
            guard error == nil, let result = result else { return }

            let centiseconds = result.int32Value
            guard centiseconds >= 0 else { return }

            let position = TimeInterval(centiseconds) / 100.0
            DispatchQueue.main.async { self.setPosition(position) }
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
