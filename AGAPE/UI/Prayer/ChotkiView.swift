import SwiftUI
import UIKit

/**
 * The prayer rope for the Jesus Prayer: 33, 50 or 100 knots round a circle, a gold bead every 11 or 10 knots and a
 * woven cross below. Each tap moves one knot on with a light tap of the phone, a firmer one on a bead and at the end;
 * a finished round counts as prayed (ChotkiScreen.kt).
 */
struct ChotkiView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme

    @State private var totalKnots = 33
    @State private var knot = 0
    @State private var rounds = 0
    @State private var speakEachKnot = false
    @State private var speaker = Speaker()

    private var dutch: Bool { theme.language == .dutch }
    private var jesusPrayer: String {
        dutch ? "Heer Jezus Christus, Zoon van God, ontferm U over mij, zondaar." : "Lord Jesus Christ, Son of God, have mercy on me, a sinner."
    }
    private var theotokosPrayer: String { dutch ? "Allerheiligste Moeder Gods, red ons." : "Most Holy Theotokos, save us." }
    private func isBead(_ i: Int) -> Bool { i > 0 && (totalKnots == 33 ? i % 11 == 0 : i % 10 == 0) }

    var body: some View {
        let c = theme.colors
        ScrollView {
            VStack(spacing: 0) {
                Kicker(dutch ? "Het Jezusgebed · Komvoschoinion" : "The Jesus Prayer · Komvoschoinion")
                Text(dutch ? "Interactief Gebedssnoer" : "Interactive Prayer Rope")
                    .textRole(theme.type.headlineMedium).foregroundStyle(c.primary).multilineTextAlignment(.center)
                    .padding(.top, 6)

                GlassGroup(spacing: 8) {
                    HStack(spacing: 8) {
                        ForEach([33, 50, 100], id: \.self) { count in
                            ChoicePill(text: dutch ? "\(count) knopen" : "\(count) knots", selected: totalKnots == count) {
                                withAnimation(.snappy) { totalKnots = count; knot = 0 }
                            }
                        }
                    }
                }
                .padding(.top, 12)

                rope.padding(.top, 22)

                AgapeCard {
                    VStack(spacing: 0) {
                        Kicker(dutch ? "Het Jezusgebed" : "The Jesus Prayer")
                        Text(jesusPrayer)
                            .font(theme.type.scripture.family.font(size: theme.type.scripture.size * 1.15, weight: theme.type.scripture.weight))
                            .foregroundStyle(c.ink).padding(.top, 10)
                        Text("Κύριε Ἰησοῦ Χριστέ, Υἱὲ τοῦ Θεοῦ, ἐλέησόν με τὸν ἁμαρτωλόν.")
                            .textRole(theme.type.bodySmall).italic().foregroundStyle(c.inkMuted).padding(.top, 8)
                        if isBead(knot) {
                            Ornament(width: 72).padding(.top, 12)
                            Text(theotokosPrayer).textRole(theme.type.titleSmall).italic().foregroundStyle(c.accent).padding(.top, 8)
                                .transition(.opacity)
                        }
                        HStack(spacing: 10) {
                            SpeakerPill(text: jesusPrayer)
                            ChoicePill(text: dutch ? "Spreek bij elke knoop: \(speakEachKnot ? "Aan" : "Uit")"
                                : "Speak per knot: \(speakEachKnot ? "On" : "Off")", selected: speakEachKnot) {
                                speakEachKnot.toggle()
                                if !speakEachKnot { speaker.stop() }
                            }
                        }
                        .padding(.top, 14)
                    }
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                }
                .padding(.top, 20)

                PrimaryButton(title: knot < totalKnots
                    ? (dutch ? "Bid volgende knoop (\(knot + 1)/\(totalKnots))" : "Pray next knot (\(knot + 1)/\(totalKnots))")
                    : (dutch ? "Opnieuw beginnen" : "Start new round"), action: advance)
                    .padding(.top, 16)
                if knot > 0 {
                    Button(dutch ? "Teller terugzetten naar 0" : "Reset counter to 0") { withAnimation(.snappy) { knot = 0 } }
                        .buttonStyle(.borderless).tint(c.inkMuted).padding(.top, 10)
                }
                if rounds > 0 {
                    Text(dutch ? "Vandaag gebeden rondes: \(rounds)" : "Rounds prayed today: \(rounds)")
                        .textRole(theme.type.labelMedium).foregroundStyle(c.accent).padding(.top, 6)
                }
            }
            .padding(.horizontal, 24).padding(.vertical, 12).padding(.bottom, 24)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
        .navigationTitle(dutch ? "Gebedssnoer (Chotki)" : "Prayer Rope (Chotki)")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        .onDisappear { speaker.stop() }
    }

    private var rope: some View {
        let c = theme.colors
        let total = totalKnots
        let current = knot
        return ZStack {
            Circle().fill(c.surface)
            Circle().strokeBorder(c.line, lineWidth: 1)
            Canvas { ctx, size in
                let inset: CGFloat = 18
                let cx = size.width / 2, cy = size.height / 2
                let radius = min(size.width, size.height) / 2 - inset - 14
                let centre = CGPoint(x: cx, y: cy)
                ctx.stroke(Path(ellipseIn: CGRect(x: cx - radius, y: cy - radius, width: radius * 2, height: radius * 2)),
                           with: .color(c.line), lineWidth: 2)
                // The knots, starting from the cross at the bottom.
                for i in 1...total {
                    let angle = Double.pi / 2 + Double(i) / Double(total) * 2 * Double.pi
                    let p = CGPoint(x: centre.x + radius * cos(angle), y: centre.y + radius * sin(angle))
                    let bead = total == 33 ? i % 11 == 0 : i % 10 == 0
                    let prayed = i <= current
                    let isCurrent = i == current
                    let r: CGFloat = isCurrent ? 7.5 : bead ? 5.8 : total == 100 ? 2.8 : 4.2
                    let color: Color = isCurrent ? c.accent
                        : prayed && bead ? c.accent
                        : prayed ? c.primary
                        : bead ? c.accent.opacity(0.45)
                        : c.inkFaint.opacity(0.35)
                    ctx.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)), with: .color(color))
                }
                // The woven cross where the rope is tied.
                let crossY = cy + radius + 4
                var cross = Path()
                cross.move(to: CGPoint(x: cx, y: crossY - 8)); cross.addLine(to: CGPoint(x: cx, y: crossY + 12))
                cross.move(to: CGPoint(x: cx - 7, y: crossY)); cross.addLine(to: CGPoint(x: cx + 7, y: crossY))
                ctx.stroke(cross, with: .color(c.accent), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            }
            .padding(18)
            VStack(spacing: 0) {
                Text("☦").textRole(theme.type.headlineMedium).foregroundStyle(c.accent)
                Text("\(current)").font(AgapeFont.sourceSans.font(size: 36, weight: 600)).foregroundStyle(c.primary)
                    .contentTransition(.numericText()).padding(.top, 4)
                Text(dutch ? "van \(total) knopen" : "of \(total) knots").textRole(theme.type.labelMedium).foregroundStyle(c.inkMuted)
                Text(current == 0 ? (dutch ? "Tik om te bidden" : "Tap to pray")
                     : current == total ? (dutch ? "Snoer voltooid · Tik voor nieuwe ronde" : "Rope completed · Tap for new round")
                     : (dutch ? "Tik voor volgende knoop" : "Tap for next knot"))
                    .textRole(theme.type.labelSmall).foregroundStyle(c.accent).multilineTextAlignment(.center).padding(.top, 8)
            }
            .padding(.horizontal, 36)
        }
        .frame(width: 286, height: 286)
        .contentShape(Circle())
        .onTapGesture(perform: advance)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(dutch ? "Gebedssnoer, knoop \(current) van \(total)" : "Prayer rope, knot \(current) of \(total)")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(.default, advance)
    }

    private func advance() {
        if knot < totalKnots {
            withAnimation(.snappy) { knot += 1 }
            let bead = isBead(knot)
            if knot == totalKnots || bead {
                UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
            } else {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
            }
            if speakEachKnot {
                speaker.speak(bead && knot < totalKnots ? "\(jesusPrayer) \(theotokosPrayer)" : jesusPrayer, theme.language)
            }
            if knot == totalKnots {
                rounds += 1
                model.progress.markHourPrayed(ref: "prayer:chotki", title: dutch ? "Gebedssnoer (Chotki)" : "Prayer Rope (Chotki)")
            }
        } else {
            withAnimation(.snappy) { knot = 1 }
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            if speakEachKnot { speaker.speak(jesusPrayer, theme.language) }
        }
    }
}

/** A small ring of knots with a cross below, the Chotki's mark on cards. */
struct ChotkiMark: View {
    @Environment(\.agape) private var theme

    var body: some View {
        let c = theme.colors
        Canvas { ctx, size in
            let r = min(size.width, size.height) * 0.36
            let centre = CGPoint(x: size.width / 2, y: size.height * 0.44)
            for i in 0..<12 {
                let a = Double(i) * (2 * Double.pi / 12) - Double.pi / 2
                let p = CGPoint(x: centre.x + r * cos(a), y: centre.y + r * sin(a))
                let k: CGFloat = i % 4 == 0 ? 3.2 : 2.2
                ctx.fill(Path(ellipseIn: CGRect(x: p.x - k, y: p.y - k, width: k * 2, height: k * 2)),
                         with: .color(i % 4 == 0 ? c.accent : c.primary))
            }
            let top = CGPoint(x: centre.x, y: centre.y + r + 2)
            let bottom = CGPoint(x: centre.x, y: size.height * 0.94)
            let crossY = top.y + (bottom.y - top.y) * 0.45
            var p = Path()
            p.move(to: top); p.addLine(to: bottom)
            p.move(to: CGPoint(x: centre.x - 4.5, y: crossY)); p.addLine(to: CGPoint(x: centre.x + 4.5, y: crossY))
            ctx.stroke(p, with: .color(c.accent), style: StrokeStyle(lineWidth: 2, lineCap: .round))
        }
        .accessibilityHidden(true)
    }
}
