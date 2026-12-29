import Foundation
import Core
/// The app's own camera sums against the web version's.
func lensChecks() {
    let l = Lens(box: [-4.38, 4.38, -0.35, 0.3, -4.38, 4.38], tilt: 62, width: 390, height: 351)
    print("from", l.from, "at", l.at); let p = l.spot(0, 0, 2.53); print("striker", p.x / 390, p.y / 351)
    for (x, z) in [(0.0, 2.53), (-3.0, 1.0), (4.0, -4.0)] { let s = l.spot(x, 0.05, z), t = l.touch(s.x, s.y, lift: 0.05); print(x, z, "->", t) }
    let u = Lens(box: [-2.72, 2.72, -2.72, 2.72, -0.1, 0.1], tilt: 5, width: 300, height: 300), s = u.spot(1, -1.5, 0.1); print("upright", u.touch(s.x, s.y, upright: true, lift: 0.1))
}
