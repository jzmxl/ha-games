import Foundation

/// Where things on a 3D table show on the screen, and where a finger lands on the table.
public struct Lens: Equatable {
    public let from: V3, at: V3, up: V3, width: Double, height: Double
    private let c: Double, s: Double, t: Double
    /// `box` is [x0, x1, y0, y1, z0, z1] and always fits the picture. `tilt` is degrees above the table.
    public init(box b: [Double], tilt: Double, width: Double, height: Double, fov: Double = 28) {
        let a = tilt * .pi / 180, c = cos(a), s = sin(a), t = tan(fov * .pi / 360), aspect = max(0.05, width / max(1, height))
        let mid = V3((b[0] + b[1]) / 2, (b[2] + b[3]) / 2, (b[4] + b[5]) / 2); var d = 40.0, sx = 0.0, sy = 0.0
        for _ in 0..<24 {
            var l = 1e9, r = -1e9, lo = 1e9, hi = -1e9
            for x in b[0...1] { for y in b[2...3] { for z in b[4...5] {
                let q = V3(x - mid.x, y - mid.y, z - mid.z), X = q.x - sx, Y = q.y * c - q.z * s - sy, Z = d - (q.y * s + q.z * c), u = X / (Z * t * aspect), v = Y / (Z * t)
                l = min(l, u); r = max(r, u); lo = min(lo, v); hi = max(hi, v)
            } } }
            sx += (l + r) / 2 * d * t * aspect * 0.9; sy += (lo + hi) / 2 * d * t * 0.9; d *= 1 + (max((r - l) / 2, (hi - lo) / 2) - 0.985) * 0.8
        }
        at = V3(mid.x + sx, mid.y + sy * c, mid.z - sy * s); from = V3(at.x, at.y + s * d, at.z + c * d); up = V3(0, c, -s); self.c = c; self.s = s; self.t = t; self.width = width; self.height = max(1, height)
    }
    public func spot(_ x: Double, _ y: Double, _ z: Double) -> (x: Double, y: Double) {
        let q = V3(x - from.x, y - from.y, z - from.z), depth = max(0.01, -q.y * s - q.z * c), k = width / height
        return ((q.x / (depth * t * k) + 1) / 2 * width, (1 - (q.y * c - q.z * s) / (depth * t)) / 2 * height)
    }
    /// On a table: x and z at a height above it. On an upright board: x and y at a distance in front of it.
    public func touch(_ px: Double, _ py: Double, upright: Bool = false, lift: Double = 0) -> (Double, Double) {
        let a = (px / width * 2 - 1) * t * width / height, b = (1 - py / height * 2) * t, d = V3(a, -s + b * c, -c - b * s)
        let k = upright ? (lift - from.z) / d.z : (lift - from.y) / d.y
        return (from.x + d.x * k, upright ? from.y + d.y * k : from.z + d.z * k)
    }
}
