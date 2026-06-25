import Foundation

class LRCLibService {
    static let shared = LRCLibService()
    private let session = URLSession.shared

    private func cacheDirectory() -> URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("com.mollyrics")
    }

    private func ensureCacheDirectory() {
        try? FileManager.default.createDirectory(at: cacheDirectory(), withIntermediateDirectories: true)
    }

    private func cacheURL(track: String, artist: String) -> URL {
        let raw = "\(artist)-\(track)".lowercased()
        let sanitized = raw.unicodeScalars
            .map { CharacterSet.alphanumerics.contains($0) ? String($0) : "-" }
            .joined()
        return cacheDirectory().appendingPathComponent("\(sanitized).json")
    }

    func fetchLyrics(track: String, artist: String, album: String, duration: TimeInterval) async -> [LyricLine]? {
        ensureCacheDirectory()

        let url = cacheURL(track: track, artist: artist)
        if let data = try? Data(contentsOf: url),
           let cached = try? JSONDecoder().decode(LyricsResult.self, from: data) {
            return cached.lyricLines
        }

        if let lines = await fetchExact(track: track, artist: artist, album: album, duration: duration) {
            saveToCache(lines: lines, track: track, artist: artist)
            return lines
        }

        if let lines = await fetchFallback(track: track, artist: artist, duration: duration) {
            saveToCache(lines: lines, track: track, artist: artist)
            return lines
        }

        return nil
    }

    private func fetchExact(track: String, artist: String, album: String, duration: TimeInterval) async -> [LyricLine]? {
        var components = URLComponents(string: "https://lrclib.net/api/get")!
        components.queryItems = [
            URLQueryItem(name: "track_name",  value: track),
            URLQueryItem(name: "artist_name", value: artist),
            URLQueryItem(name: "album_name",  value: album),
            URLQueryItem(name: "duration",    value: String(Int(duration)))
        ]
        guard let url = components.url else { return nil }
        return await fetchSyncedLyrics(from: url)
    }

    private func fetchFallback(track: String, artist: String, duration: TimeInterval) async -> [LyricLine]? {
        var components = URLComponents(string: "https://lrclib.net/api/search")!
        components.queryItems = [URLQueryItem(name: "q", value: "\(track) \(artist)")]
        guard let url = components.url else { return nil }

        guard let (data, _) = try? await session.data(from: url),
              let results = try? JSONDecoder().decode([LRCLibResult].self, from: data) else { return nil }

        let match = results.first {
            guard let synced = $0.syncedLyrics, !synced.isEmpty,
                  let dur = $0.duration else { return false }
            return abs(dur - duration) <= 2.0
        }

        guard let synced = match?.syncedLyrics else { return nil }
        return LyricsParser.parse(synced)
    }

    private func fetchSyncedLyrics(from url: URL) async -> [LyricLine]? {
        guard let (data, response) = try? await session.data(from: url),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let result = try? JSONDecoder().decode(LRCLibResult.self, from: data),
              let synced = result.syncedLyrics, !synced.isEmpty else { return nil }
        return LyricsParser.parse(synced)
    }

    private func saveToCache(lines: [LyricLine], track: String, artist: String) {
        let codable = lines.map { LyricsResult.CodableLyricLine(timestamp: $0.timestamp, text: $0.text) }
        let result = LyricsResult(trackName: track, artistName: artist, lines: codable)
        if let data = try? JSONEncoder().encode(result) {
            try? data.write(to: cacheURL(track: track, artist: artist))
        }
    }

    func clearCache() {
        let dir = cacheDirectory()
        let files = (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []
        files.forEach { try? FileManager.default.removeItem(at: $0) }
    }

    func cacheInfo() -> CacheInfo {
        let dir = cacheDirectory()
        let files = (try? FileManager.default.contentsOfDirectory(
            at: dir, includingPropertiesForKeys: [.fileSizeKey]
        )) ?? []
        let totalBytes = files.compactMap {
            try? $0.resourceValues(forKeys: [.fileSizeKey]).fileSize
        }.reduce(0) { $0 + Int64($1) }
        return CacheInfo(fileCount: files.count, totalBytes: totalBytes)
    }
}

private struct LRCLibResult: Codable {
    let trackName: String?
    let artistName: String?
    let albumName: String?
    let duration: TimeInterval?
    let syncedLyrics: String?
}
