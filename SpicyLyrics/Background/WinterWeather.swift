import SwiftUI

/// A single transparent canvas composites all flakes. The static frost uses its own layer so it
/// stays still even as playback changes the snow's speed.
struct WinterWeather: View {
    let player: PlayerModel
    let amount: Double
    let frost: Bool
    let analysis: WinterAudioAnalysis?
    let animated: Bool
    let reducedFrameRate: Bool
    @State private var motion = SnowMotion()

    var body: some View {
        ZStack {
            if frost {
                Canvas { context, size in
                    Self.drawFrost(context, size: size)
                }
            }
            if animated {
                TimelineView(.animation(minimumInterval: 1.0 / (reducedFrameRate ? 12 : 30))) { tick in
                    let energy = analysis?.energy(at: player.playbackPosition())
                    let elapsed = motion.advance(at: tick.date, playing: player.isPlaying, energy: energy)
                    snow(distance: elapsed.distance, wind: elapsed.wind)
                }
            } else {
                snow(distance: 0, wind: 0)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func snow(distance: Double, wind: Double) -> some View {
        Canvas { context, size in
            let density = min(max(amount.isFinite ? amount : 100, 25), 200) / 100
            let area = Double(size.width * size.height)
            let count = Int(min(220, max(12, (36 + area / 11_000) * density)))
            Self.drawSnow(context, size: size, count: count, distance: distance, wind: wind)
        }
    }

    private static func drawSnow(_ context: GraphicsContext, size: CGSize, count: Int, distance: Double, wind: Double) {
        let width = Double(size.width) + 32
        let height = Double(size.height) + 24
        for index in 0..<count {
            let flake = flakes[index]
            let curve = sin(distance * flake.sway + flake.phase)
            let x = wrapped(flake.x * width + curve * flake.drift + wind * flake.depth, within: width) - 16
            let y = wrapped(flake.y * height + distance * flake.speed, within: height) - 12
            let edge = min(1, max(abs(x - width / 2) / (width / 2), abs(y - height / 2) / (height / 2)))
            let diameter = flake.radius * 2
            let path = Path(ellipseIn: CGRect(x: x, y: y, width: diameter, height: diameter))
            let opacity = flake.opacity * (0.5 + 0.5 * edge)
            context.fill(path, with: .color(.white.opacity(opacity)))
            context.stroke(path, with: .color(Color.black.opacity(opacity * 0.28)), lineWidth: 0.6)
        }
    }

    private static func drawFrost(_ context: GraphicsContext, size: CGSize) {
        let bounds = CGRect(origin: .zero, size: size)
        let reach = min(size.width, size.height) * 0.13
        guard reach > 0 else { return }
        var random = SnowRandom(seed: 0x5EED)
        for side in 0..<4 {
            let horizontal = side < 2
            let atStart = side.isMultiple(of: 2)
            let length = horizontal ? size.width : size.height
            let edge = atStart ? 0 : (horizontal ? size.height : size.width)
            let inward: CGFloat = atStart ? 1 : -1
            let start = horizontal ? CGPoint(x: 0, y: edge) : CGPoint(x: edge, y: 0)
            let end = horizontal ? CGPoint(x: 0, y: edge + reach * inward) : CGPoint(x: edge + reach * inward, y: 0)

            context.fill(Path(bounds), with: .linearGradient(
                Gradient(colors: [Color(red: 0.66, green: 0.86, blue: 1).opacity(0.26), .clear]),
                startPoint: start, endPoint: end
            ))

            func point(_ along: CGFloat, _ depth: CGFloat) -> CGPoint {
                horizontal ? CGPoint(x: along, y: edge + depth * inward)
                    : CGPoint(x: edge + depth * inward, y: along)
            }

            var branches = Path()
            let count = Int(min(44, max(8, length / 28)))
            for index in 0..<count {
                let along = (CGFloat(index) + CGFloat(random.next())) * length / CGFloat(count)
                let height = reach * (0.12 + 0.7 * CGFloat(random.next()))
                let lean = (CGFloat(random.next()) - 0.5) * height
                branches.move(to: point(along, 0))
                branches.addLine(to: point(along + lean, height))
                for step in [CGFloat(0.2), 0.43, 0.66] {
                    let root = along + lean * step
                    let depth = height * step
                    let twig = height * (0.28 - 0.17 * step)
                    for direction in [CGFloat(-1), 1] {
                        branches.move(to: point(root, depth))
                        branches.addLine(to: point(root + twig * direction, depth + twig))
                    }
                }
            }
            context.stroke(branches, with: .color(.white.opacity(0.23)), lineWidth: 0.65)
        }
    }

    private static func wrapped(_ value: Double, within limit: Double) -> Double {
        let remainder = value.truncatingRemainder(dividingBy: limit)
        return remainder >= 0 ? remainder : remainder + limit
    }

    private struct Flake {
        let x, y, depth, radius, speed, sway, drift, phase, opacity: Double
    }

    private static let flakes: [Flake] = {
        var random = SnowRandom(seed: 0xA7C12)
        return (0..<220).map { _ in
            let depth = random.next()
            return Flake(x: random.next(), y: random.next(), depth: depth,
                         radius: 0.65 + depth * depth * 2.5, speed: 17 + 65 * depth,
                         sway: 0.4 + random.next(), drift: 5 + 32 * random.next(),
                         phase: random.next() * 2 * .pi, opacity: 0.25 + random.next() * 0.62)
        }
    }()

    private struct SnowRandom {
        var seed: UInt64

        mutating func next() -> Double {
            seed = 2_862_933_555_777_941_757 &* seed &+ 3_037_000_493
            return Double(seed >> 40) / Double(1 << 24)
        }
    }

    private final class SnowMotion {
        private var previous: Date?
        private var distance = 0.0
        private var speed = 0.15
        private var wind = 0.0
        private var phase = 0.0

        func advance(at date: Date, playing: Bool, energy: Double?) -> (distance: Double, wind: Double) {
            let dt = min(0.1, max(0, previous.map { date.timeIntervalSince($0) } ?? 0))
            previous = date
            let pace = energy.map { 0.75 + 0.7 * $0 } ?? 1
            speed += ((playing ? pace : 0.15) - speed) * (1 - exp(-3 * dt))
            distance += speed * dt
            phase += dt * 0.37
            let gust = playing ? sin(phase) * (energy.map { 10 + 45 * $0 } ?? 15) : 0
            wind += (gust - wind) * (1 - exp(-dt))
            return (distance, wind)
        }
    }
}
