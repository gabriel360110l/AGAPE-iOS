import Foundation

/**
 * The dove of the Holy Spirit in the opening animation (DoveModel.kt, the same numbers): a small 3D feather model,
 * projected to the screen for every frame. Each wing has nine primaries, ten secondaries, a row of greater and of
 * median coverts and a smooth leading edge; the tail is a fan of eleven feathers. The wing turns at the shoulder (the
 * beat), the hand a little later at the wrist, and on the upstroke the hand folds back and the primaries close.
 *
 * Body frame: x = the dove's right, y = forward (the head), z = its back. One wing length = 1.
 */
enum DoveModel {
    /** One moment of the dove. Angles in radians; `x`, `y` the screen point of the body, `scale` pt per wing length. */
    struct Pose {
        var flap, hand, fold, spread, tailSpread, pitch, roll, yaw, x, y, scale: Double
    }

    /** A filled feather (or the leading edge) on the screen, with its brightness 0...1 and whether we see its underside. */
    struct Part {
        let points: [Double]
        let tone: Double
        let under: Bool
    }

    /** Everything to draw, back to front: tail, far wing, body, near wing, head (with beak and eyes). */
    struct Shape {
        let tail: [Part]
        let farWing: [Part]
        let body: [Double]
        let nearWing: [Part]
        let headX, headY, headR: Double
        /** Beak triangle: base left, tip, base right (x, y pairs). */
        let beak: [Double]
        /** Both eyes (x, y pairs). */
        let eyes: [Double]
    }

    private static let deg = Double.pi / 180
    /** Perspective: the eye is this many wing lengths in front of the dove. */
    private static let k = 5.5
    private static let wristX = 0.40
    private static let light = normalized(-0.35, 0.75, 0.55)

    private enum Kind {
        case primary, secondary, greater, median, edge
        var tone: Double {
            switch self {
            case .primary: -0.03
            case .secondary: 0
            case .greater: 0.03
            case .median: 0.045
            case .edge: 0.06
            }
        }
    }

    private struct Feather {
        let kind: Kind
        let pts: [Double]
    }

    private static let primaries = 9, secondaries = 10, greater = 9, median = 11, tailCount = 11

    /** Spine stations (forward position, radius) from the tail to the neck. */
    private static let spine: [(Double, Double)] = [
        (-0.28, 0.045), (-0.19, 0.08), (-0.07, 0.12), (0.05, 0.135), (0.16, 0.12), (0.25, 0.09), (0.32, 0.078), (0.37, 0.078),
    ]

    static func shape(_ p: Pose) -> Shape {
        let cp = cos(p.pitch), sp = sin(p.pitch)
        let cr = cos(p.roll), sr = sin(p.roll)
        let cy = cos(p.yaw), sy = sin(p.yaw)

        // Body -> world (X right, Y up, Z toward the viewer): roll about the spine, pitch toward the viewer, then turn
        // in the screen plane.
        func toWorld(_ x: Double, _ y: Double, _ z: Double) -> (Double, Double, Double) {
            let x1 = x * cr + z * sr
            let z1 = -x * sr + z * cr
            let y2 = y * cp - z1 * sp
            let z2 = y * sp + z1 * cp
            return (x1 * cy - y2 * sy, x1 * sy + y2 * cy, z2)
        }
        func proj(_ w: (Double, Double, Double)) -> (Double, Double) {
            let f = k / (k - w.2) * p.scale
            return (p.x + w.0 * f, p.y - w.1 * f)
        }
        func projR(_ r: Double, _ w: (Double, Double, Double)) -> Double { r * p.scale * k / (k - w.2) }

        let plan = wingPlan(fold: p.fold, spread: p.spread)
        var wings: [(Double, [Part])] = []
        for side in [-1.0, 1.0] {
            let s = side
            let ca = cos(p.flap), sa = sin(p.flap)
            let ch = cos(p.hand), sh = sin(p.hand)
            // The wing's normal for a point inside or beyond the wrist.
            let armN = toWorld(s * -sa, 0, ca)
            let handN = toWorld(s * -sin(p.flap + p.hand), 0, cos(p.flap + p.hand))
            var depthSum = 0.0, depthCount = 0
            var parts: [Part] = []
            parts.reserveCapacity(plan.count)
            for f in plan {
                var out = [Double](repeating: 0, count: f.pts.count)
                var uSum = 0.0
                var i = 0
                while i < f.pts.count {
                    let u = f.pts[i], v = f.pts[i + 1]
                    uSum += u
                    var x = u, z = 0.0
                    if u > wristX {
                        let du = u - wristX
                        x = wristX + du * ch
                        z = du * sh
                    }
                    let bx = x * ca - z * sa
                    let bz = x * sa + z * ca
                    let w = toWorld(s * 0.07 + s * bx, 0.10 + v, 0.03 + bz)
                    depthSum += w.2; depthCount += 1
                    let q = proj(w)
                    out[i] = q.0; out[i + 1] = q.1
                    i += 2
                }
                let n = uSum / Double(f.pts.count / 2) > wristX ? handN : armN
                parts.append(Part(points: out, tone: tone(n, f.kind), under: n.2 < 0))
            }
            // Seen from below, the layers stack the other way round.
            wings.append((depthSum / Double(depthCount), handN.2 >= 0 ? parts : parts.reversed()))
        }
        wings.sort { $0.0 < $1.0 }

        // Tail: eleven feathers fanned behind the body, outer ones first so the middle one lies on top.
        let tn = toWorld(0, 0.15, 1)
        let tailN = normalized(tn.0, tn.1, tn.2)
        var tail: [(Int, Part)] = []
        for i in 0..<tailCount {
            let s = Double(i) / Double(tailCount - 1) - 0.5
            let ang = -90 * deg + s * mix(24, 66, p.tailSpread) * deg
            let o = feather(s * 0.03, -0.24, ang, 0.38 - abs(s) * 0.06, 0.10, -s * 8 * deg)
            var out = [Double](repeating: 0, count: o.count)
            var j = 0
            while j < o.count {
                let q = proj(toWorld(o[j], o[j + 1], -0.02 + (o[j + 1] + 0.27) * 0.08))
                out[j] = q.0; out[j + 1] = q.1
                j += 2
            }
            tail.append((abs(i - tailCount / 2), Part(points: out, tone: tone(tailN, .secondary), under: false)))
        }
        // A stable sort, like Kotlin's sortByDescending.
        tail = tail.enumerated().sorted { a, b in a.element.0 != b.element.0 ? a.element.0 > b.element.0 : a.offset < b.offset }.map(\.element)

        // Body: a tube along the spine, outlined on the screen and smoothed.
        let n = spine.count
        var cx = [Double](repeating: 0, count: n), cyA = cx, rr = cx
        for i in 0..<n {
            let w = toWorld(0, spine[i].0, 0.02)
            let q = proj(w)
            cx[i] = q.0; cyA[i] = q.1; rr[i] = projR(spine[i].1, w)
        }
        var outline = [Double](repeating: 0, count: n * 4)
        for i in 0..<n {
            let a = max(0, i - 1), b = min(n - 1, i + 1)
            var dx = cx[b] - cx[a], dy = cyA[b] - cyA[a]
            let d0 = hypot(dx, dy)
            let d = d0 > 0 ? d0 : 1
            dx /= d; dy /= d
            outline[i * 2] = cx[i] - dy * rr[i]
            outline[i * 2 + 1] = cyA[i] + dx * rr[i]
            let r = n * 2 - 1 - i
            outline[r * 2] = cx[i] + dy * rr[i]
            outline[r * 2 + 1] = cyA[i] - dx * rr[i]
        }
        let body = smoothClosed(outline, 3)

        let hw = toWorld(0, 0.37, 0.04)
        let h = proj(hw)
        let hr = projR(0.082, hw)
        let bb = proj(toWorld(0, 0.435, 0.03))
        let bt = proj(toWorld(0, 0.485, 0.015))
        let bw = hr * 0.26
        let bdx = bt.0 - bb.0, bdy = bt.1 - bb.1
        let bl0 = hypot(bdx, bdy)
        let bl = bl0 > 0 ? bl0 : 1
        let beak = [bb.0 - bdy / bl * bw, bb.1 + bdx / bl * bw, bt.0, bt.1, bb.0 + bdy / bl * bw, bb.1 - bdx / bl * bw]
        let e1 = proj(toWorld(-0.072, 0.39, 0.035))
        let e2 = proj(toWorld(0.072, 0.39, 0.035))

        return Shape(
            tail: tail.map(\.1),
            farWing: wings[0].1,
            body: body,
            nearWing: wings[1].1,
            headX: h.0, headY: h.1, headR: hr,
            beak: beak,
            eyes: [e1.0, e1.1, e2.0, e2.1]
        )
    }

    /** Brightness of a feather facing `n`: lit from the upper left, the underside a little darker. */
    private static func tone(_ n: (Double, Double, Double), _ kind: Kind) -> Double {
        let lit = max(0, n.0 * light.0 + n.1 * light.1 + n.2 * light.2)
        return (n.2 < 0 ? 0.80 : 0.86) + lit * 0.14 + kind.tone
    }

    /** The right wing in its own plane (shoulder at the origin), drawn bottom layer first. */
    private static func wingPlan(fold: Double, spread: Double) -> [Feather] {
        let wristBend = -fold * 38 * deg
        let wx = 0.40, wy = 0.06
        let handDir = -8 * deg + wristBend
        let handLen = 0.30
        let hdx = cos(handDir), hdy = sin(handDir)

        var sec: [Feather] = []
        for i in 0..<secondaries {
            let s = (Double(i) + 0.5) / Double(secondaries)
            let ang = mix(-98, -84, s) * deg + wristBend * 0.25 * s
            let len = mix(0.33, 0.37, s) * (1 - fold * 0.12)
            sec.append(Feather(kind: .secondary, pts: feather(mix(0.05, wx, s), mix(0, wy, s) - 0.015, ang, len, 0.095, 6 * deg)))
        }
        var pri: [Feather] = []
        let fanOpen = mix(1, 0.35, fold) * spread
        for i in 0..<primaries {
            let s = Double(i) / Double(primaries - 1)
            let inner = -80 * deg, outer = -6 * deg
            let fanned: Double = mix(inner + 8 * deg, outer + 8 * deg, s) * fanOpen
            let closed: Double = (1 - fanOpen) * (-62 * deg) * (1 - s * 0.3)
            let ang = handDir + fanned + closed
            let len = s < 0.75 ? mix(0.38, 0.47, s / 0.75) : mix(0.47, 0.40, (s - 0.75) / 0.25)
            pri.append(Feather(kind: .primary, pts: feather(wx + hdx * handLen * s * 0.85, wy + hdy * handLen * s * 0.85, ang, len,
                                                            mix(0.10, 0.075, s), mix(10, 4, s) * deg)))
        }
        var gc: [Feather] = []
        for i in 0..<greater {
            let s = (Double(i) + 0.5) / Double(greater)
            let onHand = s > 0.62
            let hs = onHand ? (s - 0.62) / 0.38 : 0
            let rx = onHand ? wx + hdx * handLen * hs * 0.55 : mix(0.05, wx, s / 0.62)
            let ry = (onHand ? wy + hdy * handLen * hs * 0.55 : mix(0.02, wy, s / 0.62)) - 0.04
            let ang = (onHand ? mix(-80, -45, hs) : mix(-100, -86, s / 0.62)) * deg + (onHand ? wristBend * 0.6 : 0)
            gc.append(Feather(kind: .greater, pts: feather(rx, ry, ang, onHand ? 0.17 : 0.15, 0.10, 4 * deg, n: 6)))
        }
        var mc: [Feather] = []
        for i in 0..<median {
            let s = (Double(i) + 0.5) / Double(median)
            let onHand = s > 0.66
            let hs = onHand ? (s - 0.66) / 0.34 : 0
            let rx = onHand ? wx + hdx * handLen * hs * 0.7 : mix(0.04, wx, s / 0.66)
            let ry = (onHand ? wy + hdy * handLen * hs * 0.7 : mix(0.04, wy, s / 0.66)) - 0.005
            let ang = (onHand ? mix(-75, -40, hs) : mix(-100, -84, s / 0.66)) * deg + (onHand ? wristBend * 0.8 : 0)
            mc.append(Feather(kind: .median, pts: feather(rx, ry, ang, 0.10, 0.075, 0, n: 5)))
        }
        let tx = wx + hdx * handLen, ty = wy + hdy * handLen
        var outline: [Double] = [0, 0.07, 0.18, 0.105, wx, wy + 0.03]
        outline += [mix(wx, tx, 0.55), mix(wy, ty, 0.55) + 0.02, tx, ty]
        outline += [tx - 0.05, ty - 0.02, mix(wx, tx, 0.4), mix(wy, ty, 0.4) - 0.035]
        outline += [wx - 0.03, wy - 0.03, 0.22, 0.03, 0.03, 0.01]
        let edge = smoothClosed(outline, 4)
        var plan: [Feather] = pri.reversed()
        plan += sec.reversed()
        plan += gc.reversed()
        plan += mc.reversed()
        plan.append(Feather(kind: .edge, pts: edge))
        return plan
    }

    /**
     * One feather in the wing plane: a shaft from (`rx`, `ry`) at angle `ang` (0 = out along the span, -90° = back),
     * `len` long, curving by `bend`; a leaf outline widest at 40 % with a rounded tip.
     */
    static func feather(_ rx: Double, _ ry: Double, _ ang: Double, _ len: Double, _ wid: Double, _ bend: Double, n: Int = 7) -> [Double] {
        var out = [Double](repeating: 0, count: (n + 1) * 4)
        let last = (n + 1) * 2 * 2 - 2
        for i in 0...n {
            let s = Double(i) / Double(n)
            let a = ang + bend * s * s
            let c = ang + bend * s * s / 3
            let px = rx + cos(c) * len * s
            let py = ry + sin(c) * len * s
            let rising: Double = 0.55 + 0.45 * sin((s / 0.4) * .pi / 2)
            let falling: Double = max(0, 1 - pow((s - 0.4) / 0.6, 2.2)).squareRoot()
            let wv = wid * (s < 0.4 ? rising : falling)
            let nx = -sin(a), ny = cos(a)
            out[i * 2] = px + nx * wv * 0.5
            out[i * 2 + 1] = py + ny * wv * 0.5
            out[last - i * 2] = px - nx * wv * 0.5
            out[last - i * 2 + 1] = py - ny * wv * 0.5
        }
        return out
    }

    /** A closed polygon (x, y pairs) rounded with a Catmull-Rom spline, `per` points per corner. */
    static func smoothClosed(_ pts: [Double], _ per: Int) -> [Double] {
        let n = pts.count / 2
        var out = [Double](repeating: 0, count: n * per * 2)
        var o = 0
        for i in 0..<n {
            let i0 = (i - 1 + n) % n, i2 = (i + 1) % n, i3 = (i + 2) % n
            for k in 0..<per {
                let t = Double(k) / Double(per), t2 = t * t, t3 = t2 * t
                for d in 0...1 {
                    let p0 = pts[i0 * 2 + d], p1 = pts[i * 2 + d], p2 = pts[i2 * 2 + d], p3 = pts[i3 * 2 + d]
                    let a = 2 * p1 + (-p0 + p2) * t
                    let b = (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2
                    let c = (-p0 + 3 * p1 - 3 * p2 + p3) * t3
                    out[o] = 0.5 * (a + b + c)
                    o += 1
                }
            }
        }
        return out
    }

    private static func mix(_ a: Double, _ b: Double, _ t: Double) -> Double { a + (b - a) * t }

    private static func normalized(_ x: Double, _ y: Double, _ z: Double) -> (Double, Double, Double) {
        let d = (x * x + y * y + z * z).squareRoot()
        return (x / d, y / d, z / d)
    }
}
