import AVFoundation
import Foundation

/// The pictures Spicy Lyrics can put behind the lyrics besides the cover: the artist's photo and
/// the song's Canvas (the short looping video Spotify shows on Now Playing).
extension SpotifyAPI {
    /// The first artist's largest photo, from the Web API. Nil when the artist has none.
    func artistImageURL(trackID: String) async throws -> URL? {
        struct Track: Decodable {
            struct Artist: Decodable { let id: String? }
            let artists: [Artist]?
        }
        struct Artist: Decodable {
            struct Image: Decodable { let url: String; let width: Int? }
            let images: [Image]?
        }
        let (trackData, trackStatus) = try await get("/tracks/\(trackID)")
        guard (200..<300).contains(trackStatus),
              let artistID = try JSONDecoder().decode(Track.self, from: trackData).artists?.first?.id
        else { return nil }
        let (artistData, artistStatus) = try await get("/artists/\(artistID)")
        guard (200..<300).contains(artistStatus) else { return nil }
        let images = try JSONDecoder().decode(Artist.self, from: artistData).images ?? []
        return images.max { ($0.width ?? 0) < ($1.width ?? 0) }.flatMap { URL(string: $0.url) }
    }

    /// Spicy Lyrics Motion Artwork uses the album UPC as a 14 digit GTIN.
    func motionArtworkURL(albumURI: String) async throws -> URL? {
        let prefix = "spotify:album:"
        guard albumURI.hasPrefix(prefix) else { return nil }
        let id = String(albumURI.dropFirst(prefix.count))
        guard id.range(of: #"^[0-9A-Za-z]{22}$"#, options: .regularExpression) != nil else { return nil }
        struct Album: Decodable {
            struct IDs: Decodable { let upc: String? }
            let external_ids: IDs?
        }
        let (data, status) = try await get("/albums/\(id)")
        if status == 404 { return nil }
        guard (200..<300).contains(status) else { throw SpotifyAPIError.http(status, "") }
        guard let upc = try JSONDecoder().decode(Album.self, from: data).external_ids?.upc,
              upc.range(of: #"^[0-9]{8,14}$"#, options: .regularExpression) != nil else { return nil }
        let gtin = String(repeating: "0", count: 14 - upc.count) + upc
        let endpoint = URL(string: "https://artworkapi.spicylyrics.org/client/enqueueRequest?path=gtin14/\(gtin)")!
        var request = URLRequest(url: endpoint, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 8)
        request.httpMethod = "GET"
        let (signedData, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        if http.statusCode == 404 || http.statusCode == 204 { return nil }
        guard (200..<300).contains(http.statusCode) else { throw URLError(.badServerResponse) }
        struct SignedArtwork: Decodable {
            struct Artwork: Decodable { let delivery: String; let sig: String }
            struct Config: Decodable { let base: String; let parcelValidation: String }
            let aw: Artwork
            let cfg: Config
        }
        let signed = try JSONDecoder().decode(SignedArtwork.self, from: signedData)
        guard let url = URL(string: "https\(signed.cfg.base)\(signed.aw.delivery)?\(signed.cfg.parcelValidation)=\(signed.aw.sig)"),
              url.scheme == "https", url.host != nil, url.user == nil, url.password == nil else { return nil }
        let asset = AVURLAsset(url: url)
        guard try await asset.load(.isPlayable) else { return nil }
        return url
    }

    /// Spicy Lyrics' Canvas service, also used by the Android app. No Spotify OAuth required.
    func canvasURL(trackURI: String) async throws -> URL? {
        guard trackURI.hasPrefix("spotify:track:") else { return nil }
        return try await SpotifyCanvasService.shared.find(trackID: String(trackURI.dropFirst("spotify:track:".count)))
    }
}
