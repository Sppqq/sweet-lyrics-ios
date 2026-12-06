import Foundation

@main
struct WinterModeChecks {
    static func main() throws {
        assert(WinterMode.matches(title: "Let It Snow!", album: "Live"))
        assert(WinterMode.matches(title: "Track 1", album: "Christmas Sessions"))
        assert(WinterMode.matches(title: "С Новым годом", album: "Сборник"))
        assert(!WinterMode.matches(title: "Noël Gallagher's High Flying Birds", album: "Live"))
        assert(!WinterMode.matches(title: "Snow", album: "Ordinary Days"))
        assert(WinterMode.winter.showsSnow(onWinterTrack: true))
        assert(!WinterMode.winter.showsSnow(onWinterTrack: false))
        assert(WinterMode.all.showsSnow(onWinterTrack: false))
        assert(!WinterMode.none.showsSnow(onWinterTrack: true))

        let bytes = Data("""
        {"segments":[
          {"start":0.0,"duration":2.0,"loudness_max":-35},
          {"start":2.0,"duration":1.0,"loudness_max":-17.5},
          {"start":4.0,"duration":1.0,"loudness_max":-2}
        ]}
        """.utf8)
        let analysis = try JSONDecoder().decode(WinterAudioAnalysis.self, from: bytes)
        assert(analysis.energy(at: -1) == nil)
        assert(analysis.energy(at: 0) == 0)
        assert(analysis.energy(at: 2) == 0.5)
        assert(analysis.energy(at: 3) == nil)
        assert(analysis.energy(at: 4) == 1)
        assert(analysis.energy(at: 5) == nil)
        print("Winter mode checks passed")
    }
}
