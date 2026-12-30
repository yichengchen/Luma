#if os(tvOS)
import Foundation

// Keep the TV canvas independent of SwiftUI. Springs used by the timeline
// are non-overdamped. Carry the instantaneous velocity across target changes.
struct Spring {
    let omegaSquared: Double
    let decay: Double
    let frequency: Double

    init(mass: Double, stiffness: Double, damping: Double, allowOverDamping: Bool) {
        precondition(!allowOverDamping)
        omegaSquared = stiffness / mass
        decay = min(damping / (2 * mass), sqrt(omegaSquared))
        frequency = sqrt(max(0, omegaSquared - decay * decay))
    }

    private func sample(_ x: Double, _ v: Double, _ t: Double) -> (Double, Double) {
        let scale = exp(-decay * t)
        let c = cos(frequency * t)
        let s = frequency < 1e-7 ? t : sin(frequency * t) / frequency
        return (
            x + scale * (-x * c + (v - decay * x) * s),
            scale * (v * c + (omegaSquared * x - decay * v) * s)
        )
    }

    func value(target: Double, initialVelocity: Double, time: Double) -> Double {
        sample(target, initialVelocity, time).0
    }

    func velocity(target: Double, initialVelocity: Double, time: Double) -> Double {
        sample(target, initialVelocity, time).1
    }
}

typealias UnitPoint = CGPoint

struct UnitCurve {
    static let easeInOut = bezier(startControlPoint: CGPoint(x: 0.42, y: 0), endControlPoint: CGPoint(x: 0.58, y: 1))
    // Evaluate the monotone cubic once per control-point pair, not per glyph.
    private let table: [Double]

    static func bezier(startControlPoint a: CGPoint, endControlPoint b: CGPoint) -> Self {
        func cubic(_ t: Double, _ p: Double, _ q: Double) -> Double {
            let u = 1 - t
            return 3 * u * t * (u * p + t * q) + t * t * t
        }
        var samples = [0.0]
        for i in 1..<512 {
            let x = Double(i) / 512
            var lo = 0.0, hi = 1.0
            for _ in 0..<20 {
                let m = (lo + hi) / 2
                if cubic(m, a.x, b.x) < x { lo = m } else { hi = m }
            }
            samples.append(cubic((lo + hi) / 2, a.y, b.y))
        }
        samples.append(1)
        return Self(table: samples)
    }

    func value(at progress: Double) -> Double {
        let p = min(1, max(0, progress)) * 512
        let i = min(511, Int(p))
        return table[i] + (table[i+1] - table[i]) * (p - Double(i))
    }
}
#endif
