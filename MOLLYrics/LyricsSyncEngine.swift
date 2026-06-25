import Foundation

struct LyricsSyncEngine {
    static func activeLineIndex(at position: TimeInterval, in lines: [LyricLine]) -> Int {
        guard !lines.isEmpty else { return 0 }
        var result = 0
        for (i, line) in lines.enumerated() {
            if line.timestamp <= position {
                result = i
            } else {
                break
            }
        }
        return result
    }
}
