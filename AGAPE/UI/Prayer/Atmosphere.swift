import SwiftUI

/** Sky colours for the hour of the day: dawn, day, evening and night (daySky in Atmosphere.kt). */
struct DaySky {
    let top: Color
    let bottom: Color
    let text: Color
    let muted: Color

    static func at(_ date: Date = Date(), dark: Bool) -> DaySky {
        let h = Calendar.current.component(.hour, from: date)
        let sky: DaySky = switch h {
        case 5...8: DaySky(top: Color(argb: 0xFFF4C9A8), bottom: Color(argb: 0xFFE8B8C0), text: Color(argb: 0xFF3B2430), muted: Color(argb: 0xFF6E4E58))
        case 9...15: DaySky(top: Color(argb: 0xFFF6E7C1), bottom: Color(argb: 0xFFE9D3A6), text: Color(argb: 0xFF3A2C14), muted: Color(argb: 0xFF6E5A36))
        case 16...19: DaySky(top: Color(argb: 0xFFE7A272), bottom: Color(argb: 0xFFB4566A), text: Color(argb: 0xFFFFF4EA), muted: Color(argb: 0xFFF6DCCB))
        default: DaySky(top: Color(argb: 0xFF1E2A4A), bottom: Color(argb: 0xFF0E1426), text: Color(argb: 0xFFEDE6D6), muted: Color(argb: 0xFFB5BBCB))
        }
        if dark && (5...15).contains(h) {
            return DaySky(top: sky.top.opacity(0.85), bottom: sky.bottom.opacity(0.85), text: sky.text, muted: sky.muted)
        }
        return sky
    }

    /** Whether the sky is dark, so glass on it should be dark too. */
    static func isNight(_ date: Date = Date()) -> Bool {
        let h = Calendar.current.component(.hour, from: date)
        return !(5...19).contains(h) || (16...19).contains(h)
    }
}

/** A small candle flame that breathes gently. */
struct Flame: View {
    var size: CGFloat = 36
    var color = Color(argb: 0xFFF2B655)
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        // A slow candle needs no 120 frames a second: 30 keep it smooth and the phone cool. Still with Reduce Motion.
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            let sway = CGFloat(sin(t * 2 * .pi / 3.8))
            let breathe = CGFloat(0.99 + 0.07 * sin(t * 2 * .pi / 2.6))
            Canvas { ctx, s in
                let w = s.width, h = s.height
                let glowR = w * 0.5 * breathe
                ctx.fill(Path(ellipseIn: CGRect(x: w / 2 - glowR, y: h * 0.58 - glowR, width: glowR * 2, height: glowR * 2)),
                         with: .radialGradient(Gradient(colors: [color.opacity(0.35), .clear]), center: CGPoint(x: w / 2, y: h * 0.58), startRadius: 0, endRadius: glowR))
                let tip = CGPoint(x: w / 2 + sway * w * 0.06, y: h * (0.18 + (1 - breathe) * 0.4))
                var flame = Path()
                flame.move(to: tip)
                flame.addCurve(to: CGPoint(x: w / 2, y: h * 0.86), control1: CGPoint(x: w * 0.78, y: h * 0.45), control2: CGPoint(x: w * 0.70, y: h * 0.86))
                flame.addCurve(to: tip, control1: CGPoint(x: w * 0.30, y: h * 0.86), control2: CGPoint(x: w * 0.22, y: h * 0.45))
                ctx.fill(flame, with: .linearGradient(Gradient(colors: [Color(argb: 0xFFFFF3C4), color, Color(argb: 0xFFD9772E)]),
                                                      startPoint: CGPoint(x: w / 2, y: h * 0.2), endPoint: CGPoint(x: w / 2, y: h * 0.86)))
                let r = w * 0.07
                ctx.fill(Path(ellipseIn: CGRect(x: w / 2 - r, y: h * 0.70 - r, width: r * 2, height: r * 2)), with: .color(Color(argb: 0xFFFFFBEA).opacity(0.9)))
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
