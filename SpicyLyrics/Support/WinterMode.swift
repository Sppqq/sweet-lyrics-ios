import Foundation

/// The winter song fallback follows the upstream title/album matcher and includes common Russian titles.
/// shortcut: metadata covers local tracks and Apple Music, add the curated list when upstream offers it to iOS.
enum WinterMode: String, CaseIterable {
    case winter, all, none

    func showsSnow(onWinterTrack: Bool) -> Bool {
        self == .all || (self == .winter && onWinterTrack)
    }

    private static let titles = try! NSRegularExpression(
        pattern: #"(?<!\p{L})(?:christmas\p{L}*|x-?mas|navidad|weihnacht\p{L}*|noël(?!\s+gallagher)|first noel|jingle bells?|santa claus|santa baby|santa tell me|here comes santa|sleigh ride|mistletoe|rudolph the red|run,? rudolph,? run|run,? run,? rudolph|frosty the snow ?man|winter wonderland|let it snow|silver bells|happy holidays|nutcracker|little drummer boy|carol of the bells|silent night|stille nacht|oh?,? holy night|deck the halls?|god rest (?:ye|you)|hark[!,]? the herald|away in a manger|oh?,? come,? all ye faithful|oh?,? little town of bethlehem|we wish you a merry|angels we have heard|oh?,? come,? oh?,? come,? emmanuel|good king wenceslas|we three kings|in the bleak midwinter|the holly and the ivy|it came upon (?:a|the) midnight clear|what child is this|do you hear what i hear|i saw three ships|ding dong merrily|oh?,? tannenbaum|новогодн\p{L}*|рождеств\p{L}*|нов(?:ый|ым|ого) год\p{L}*|в лесу родилась ёлочка|три белых коня)(?!\p{L})"#,
        options: .caseInsensitive
    )

    static func matches(title: String, album: String) -> Bool {
        let metadata = title + "\n" + album
        return titles.firstMatch(in: metadata, range: NSRange(metadata.startIndex..., in: metadata)) != nil
    }
}

struct WinterAudioAnalysis: Decodable {
    struct Segment: Decodable {
        let start: Double
        let duration: Double
        let loudness_max: Double
    }

    let segments: [Segment]

    func energy(at position: Double) -> Double? {
        // Find the last segment to start at or before the player's clock.
        var lower = 0
        var upper = segments.count
        while lower < upper {
            let middle = lower + (upper - lower) / 2
            if segments[middle].start <= position { lower = middle + 1 } else { upper = middle }
        }
        guard lower > 0 else { return nil }
        let segment = segments[lower - 1]
        guard position < segment.start + segment.duration, segment.loudness_max.isFinite else { return nil }
        return min(1, max(0, (segment.loudness_max + 30) / 25))
    }
}
