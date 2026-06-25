import Foundation

struct LyricsParser {
    static func parse(_ lrcString: String) -> [LyricLine] {
        let lines = lrcString.components(separatedBy: "\n")
        guard let regex = try? NSRegularExpression(pattern: #"^\[(\d{2}):(\d{2})\.(\d{2,3})\]\s*(.*)$"#) else {
            return []
        }

        var result: [LyricLine] = []

        for line in lines {
            let nsLine = line as NSString
            let range = NSRange(location: 0, length: nsLine.length)
            guard let match = regex.firstMatch(in: line, range: range), match.numberOfRanges == 5 else { continue }

            let minutesStr = nsLine.substring(with: match.range(at: 1))
            let secondsStr = nsLine.substring(with: match.range(at: 2))
            let centisStr  = nsLine.substring(with: match.range(at: 3))
            let text       = nsLine.substring(with: match.range(at: 4)).trimmingCharacters(in: .whitespaces)

            guard !text.isEmpty,
                  let minutes = Double(minutesStr),
                  let seconds = Double(secondsStr),
                  let centis  = Double(centisStr) else { continue }

            let divisor   = centisStr.count == 3 ? 1000.0 : 100.0
            let timestamp = minutes * 60.0 + seconds + centis / divisor
            result.append(LyricLine(timestamp: timestamp, text: text))
        }

        return result.sorted { $0.timestamp < $1.timestamp }
    }
}
