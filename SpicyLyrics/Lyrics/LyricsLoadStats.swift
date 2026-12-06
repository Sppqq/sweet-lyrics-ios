import Foundation

struct LyricsLoadStats {
    enum Stage: Equatable {
        case local, memoryCache, diskCache, spotifyMatch, spotifyAuthorization
        case spicyV1, spicyQuery, queueWait, lrclib, parse, prepare

        var title: String {
            switch self {
            case .local: return String(localized: "Локальный TTML")
            case .memoryCache: return String(localized: "Кэш в памяти")
            case .diskCache: return String(localized: "Кэш на диске")
            case .spotifyMatch: return String(localized: "Поиск трека в Spotify")
            case .spotifyAuthorization: return String(localized: "Авторизация Spotify")
            case .spicyV1: return "Spicy Lyrics /v1/lyrics"
            case .spicyQuery: return "Spicy Lyrics /query"
            case .queueWait: return String(localized: "Ожидание в очереди сервера")
            case .lrclib: return "LRCLIB"
            case .parse: return String(localized: "Разбор ответа")
            case .prepare: return String(localized: "Подготовка текста")
            }
        }
    }

    struct Step {
        let stage: Stage
        let elapsed: TimeInterval
        let status: Int?
        let region: String?
        let bytes: Int?
    }

    let source: String
    let elapsed: TimeInterval
    let steps: [Step]

    var region: String? {
        // The last HTTP stage belongs to the source that returned the lyrics.
        steps.last { $0.status != nil }?.region
    }
}

/// Owned by one lookup, including its fallbacks and retries.
@MainActor
final class LyricsLoadTrace {
    private let started = ProcessInfo.processInfo.systemUptime
    private var steps: [LyricsLoadStats.Step] = []

    func record(_ stage: LyricsLoadStats.Stage, since start: TimeInterval,
                response: HTTPURLResponse? = nil, bytes: Int? = nil) {
        let region = response?.value(forHTTPHeaderField: "bproxy-route-region")
        let safeRegion = region.flatMap { value in
            value.range(of: #"^[a-zA-Z0-9_-]{1,32}$"#, options: .regularExpression) == nil ? nil : value
        }
        steps.append(.init(stage: stage, elapsed: ProcessInfo.processInfo.systemUptime - start,
                           status: response?.statusCode, region: safeRegion, bytes: bytes))
    }

    func finish(source: String) -> LyricsLoadStats {
        LyricsLoadStats(source: source, elapsed: ProcessInfo.processInfo.systemUptime - started, steps: steps)
    }
}
