import Foundation

struct LyricLine: Identifiable {
    let id = UUID()
    let timestamp: TimeInterval
    let text: String
}

struct LyricsResult: Codable {
    let trackName: String
    let artistName: String
    let lines: [CodableLyricLine]

    struct CodableLyricLine: Codable {
        let timestamp: TimeInterval
        let text: String
    }

    var lyricLines: [LyricLine] {
        lines.map { LyricLine(timestamp: $0.timestamp, text: $0.text) }
    }
}

struct NowPlayingInfo {
    let trackName: String
    let artistName: String
    let albumName: String
    let duration: TimeInterval
    let position: TimeInterval
    let isPlaying: Bool
}

struct CacheInfo {
    let fileCount: Int
    let totalBytes: Int64

    var formattedSize: String {
        if totalBytes < 1_000_000 {
            return "\(max(0, totalBytes / 1024)) KB"
        } else {
            let mb = Double(totalBytes) / 1_000_000.0
            return String(format: "%.1f MB", mb)
        }
    }

    var description: String {
        "\(formattedSize) · \(fileCount) \(fileCount == 1 ? "song" : "songs")"
    }
}
