import SwiftUI

/**
 * First launch: Welcome → Terms → Church → Style → Sign in, as on Android. Each step saves as soon as it is confirmed,
 * so the app reopens where the person left off.
 */
struct OnboardingView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme

    private enum Step: Int, CaseIterable { case welcome, terms, tradition, style, account }

    @State private var step: Step = .welcome

    var body: some View {
        ZStack {
            AmbientBackground()
            Group {
                switch step {
                case .welcome: WelcomeStep { model.settings.welcomeSeen = true; go(.terms) }
                case .terms: TermsStep(accepted: model.settings.termsAccepted) { model.settings.termsAccepted = true; go(.tradition) }
                case .tradition: TraditionStep(current: model.settings.tradition) { model.settings.tradition = $0; go(.style) }
                case .style:
                    StyleStep(current: model.settings.style) {
                        model.settings.style = $0
                        model.previewStyle = nil
                        go(.account)
                    }
                case .account: AccountStep()
                }
            }
            .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .opacity))
        }
        .overlay(alignment: .topLeading) {
            if step.rawValue > 0 {
                Button { go(Step(rawValue: step.rawValue - 1) ?? .welcome) } label: {
                    Image(systemName: "chevron.left").font(.system(size: 17, weight: .semibold)).frame(width: 44, height: 44)
                }
                .foregroundStyle(theme.colors.ink)
                .agapeGlass(.clear, in: Circle(), interactive: true)
                .padding(.leading, 16).padding(.top, 4)
                .accessibilityLabel("Back")
            }
        }
        .onAppear { step = firstOpen }
    }

    private var firstOpen: Step {
        let s = model.settings
        if !s.welcomeSeen { return .welcome }
        if !s.termsAccepted { return .terms }
        if s.tradition == nil { return .tradition }
        if s.style == nil { return .style }
        return .account
    }

    private func go(_ next: Step) {
        if next.rawValue < Step.style.rawValue { model.previewStyle = nil }
        withAnimation(.smooth(duration: 0.35)) { step = next }
    }
}

// MARK: - Shared layout

/** A step: kicker, title, subtitle, content, and the main button fixed at the foot on glass. */
private struct StepScaffold<Content: View>: View {
    @Environment(\.agape) private var theme
    let stepNumber: Int?
    let title: String
    let subtitle: String?
    let primary: String
    var primaryEnabled = true
    let onPrimary: () -> Void
    @ViewBuilder var content: Content

    var body: some View {
        let c = theme.colors
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if let stepNumber { Kicker(theme.t("onboarding_step", stepNumber, 4)) }
                Text(title).textRole(theme.type.headlineLarge).foregroundStyle(c.ink).padding(.top, 8)
                if let subtitle {
                    Text(subtitle).textRole(theme.type.bodyLarge).foregroundStyle(c.inkMuted).padding(.top, 8)
                }
                content.padding(.top, 24)
            }
            .padding(.horizontal, 24).padding(.top, 60).padding(.bottom, 24)
        }
        .safeAreaInset(edge: .bottom) {
            PrimaryButton(title: primary, enabled: primaryEnabled, action: onPrimary)
                .padding(.horizontal, 24).padding(.vertical, 12)
        }
    }
}

/** The main action of a screen: a wide prominent glass button. */
struct PrimaryButton: View {
    @Environment(\.agape) private var theme
    let title: String
    var enabled = true
    var busy = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Text(title).textRole(theme.type.labelLarge).opacity(busy ? 0 : 1)
                if busy { ProgressView().tint(theme.colors.onPrimary) }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
        }
        .agapeGlassButton(prominent: true)
        .controlSize(.large)
        .disabled(!enabled || busy)
    }
}

/** A selectable card with a radio mark, for the Church and the style. */
private struct ChoiceCard<Extra: View>: View {
    @Environment(\.agape) private var theme
    let selected: Bool
    let title: String
    let text: String
    let onTap: () -> Void
    @ViewBuilder var extra: Extra

    var body: some View {
        let c = theme.colors
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(title).textRole(theme.type.titleLarge).foregroundStyle(c.ink)
                    Spacer()
                    ZStack {
                        Circle().stroke(selected ? c.primary : c.line, lineWidth: 2).frame(width: 20, height: 20)
                        if selected { Circle().fill(c.primary).frame(width: 10, height: 10) }
                    }
                }
                Text(text).textRole(theme.type.bodyMedium).foregroundStyle(c.inkMuted)
                    .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                extra
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(theme.cardShape)
        }
        .buttonStyle(PressableStyle())
        .agapeGlass(.surface, in: theme.cardShape, interactive: true)
        .overlay(theme.cardShape.stroke(selected ? c.primary : .clear, lineWidth: 2))
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
        .animation(.snappy, value: selected)
    }
}

// MARK: - Steps

private struct WelcomeStep: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme
    let onContinue: () -> Void

    var body: some View {
        let c = theme.colors
        VStack(spacing: 0) {
            HStack {
                Spacer()
                LanguageSwitch()
            }
            .padding(16)
            ScrollView {
                VStack(spacing: 0) {
                    Ornament(width: 160).padding(.top, 40)
                    Text("AGAPE")
                        .font(theme.type.display.font(size: 44 * (theme.style == .navyCream ? 1.12 : 1), weight: 600))
                        .tracking(10)
                        .foregroundStyle(c.primary)
                        .padding(.top, 20)
                    Text(theme.t("welcome_tagline")).textRole(theme.type.titleLarge).foregroundStyle(c.ink)
                        .multilineTextAlignment(.center).padding(.top, 6)
                    Text(theme.t("welcome_body")).textRole(theme.type.bodyLarge).foregroundStyle(c.inkMuted)
                        .multilineTextAlignment(.center).padding(.top, 28)
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(["welcome_point_scripture", "welcome_point_prayer", "welcome_point_growth"], id: \.self) { key in
                            HStack(spacing: 12) {
                                Circle().fill(c.accent).frame(width: 6, height: 6)
                                Text(theme.t(key)).textRole(theme.type.bodyMedium).foregroundStyle(c.ink)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 28)
                }
                .padding(.horizontal, 32)
            }
        }
        .safeAreaInset(edge: .bottom) {
            PrimaryButton(title: theme.t("welcome_begin"), action: onContinue).padding(.horizontal, 24).padding(.vertical, 12)
        }
    }
}

/** English | Nederlands, available from the very first screen. */
private struct LanguageSwitch: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var settings = model.settings
        Picker("", selection: $settings.language) {
            ForEach(AppLanguage.allCases) { Text($0.displayName).tag($0) }
        }
        .pickerStyle(.segmented)
        .fixedSize()
    }
}

private struct TermsStep: View {
    @Environment(\.agape) private var theme
    let accepted: Bool
    let onAccept: () -> Void
    @State private var checked = false
    @State private var openDoc: String?

    var body: some View {
        let c = theme.colors
        StepScaffold(stepNumber: nil, title: theme.t("terms_title"), subtitle: theme.t("terms_subtitle"),
                     primary: theme.t("terms_accept_continue"), primaryEnabled: checked, onPrimary: onAccept) {
            VStack(alignment: .leading, spacing: 12) {
                AgapeCard {
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(["terms_point_1", "terms_point_2", "terms_point_3", "terms_point_4"], id: \.self) { key in
                            HStack(alignment: .firstTextBaseline, spacing: 10) {
                                Text("•").foregroundStyle(c.accentText)
                                Text(theme.t(key)).textRole(theme.type.bodyMedium).foregroundStyle(c.ink)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }
                HStack {
                    Button(theme.t("terms_read_terms")) { openDoc = "terms" }
                    Button(theme.t("terms_read_privacy")) { openDoc = "privacy" }
                }
                .buttonStyle(.borderless)
                .tint(c.primary)
                Toggle(isOn: $checked) {
                    Text(theme.t("terms_checkbox")).textRole(theme.type.bodyMedium).foregroundStyle(c.ink)
                }
                .tint(c.primary)
            }
        }
        .onAppear { checked = accepted }
        .sheet(item: Binding(get: { openDoc.map(LegalDoc.init) }, set: { openDoc = $0?.id })) { LegalSheet(doc: $0.id) }
    }

    private struct LegalDoc: Identifiable { let id: String }
}

private struct TraditionStep: View {
    @Environment(\.agape) private var theme
    let current: Tradition?
    let onChoose: (Tradition) -> Void
    @State private var selected: Tradition?

    private func description(_ t: Tradition) -> String {
        switch t {
        case .easternOrthodox: theme.t("tradition_eo_desc")
        case .orientalOrthodox: theme.t("tradition_oo_desc")
        case .catholic: theme.t("tradition_ca_desc")
        }
    }

    var body: some View {
        StepScaffold(stepNumber: 1, title: theme.t("tradition_title"), subtitle: theme.t("tradition_subtitle"),
                     primary: theme.t("continue_label"), primaryEnabled: selected != nil, onPrimary: { if let selected { onChoose(selected) } }) {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(Tradition.allCases) { t in
                    ChoiceCard(selected: selected == t, title: theme.t(t.nameKey), text: description(t), onTap: { selected = t }) { EmptyView() }
                }
                Text(theme.t("tradition_change_later")).textRole(theme.type.bodySmall).foregroundStyle(theme.colors.inkFaint)
            }
        }
        .onAppear { if selected == nil { selected = current } }
    }
}

private struct StyleStep: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme
    let current: VisualStyle?
    let onChoose: (VisualStyle) -> Void
    @State private var selected: VisualStyle = .navyCream

    private func description(_ s: VisualStyle) -> String {
        switch s {
        case .navyCream: theme.t("style_navy_desc")
        case .classicSacred: theme.t("style_sacred_desc")
        case .warmTerracotta: theme.t("style_terracotta_desc")
        }
    }

    var body: some View {
        @Bindable var settings = model.settings
        StepScaffold(stepNumber: 2, title: theme.t("style_title"), subtitle: theme.t("style_subtitle"),
                     primary: theme.t("continue_label"), onPrimary: { onChoose(selected) }) {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(VisualStyle.allCases) { s in
                    ChoiceCard(selected: selected == s, title: theme.t(s.nameKey), text: description(s), onTap: { selected = s }) {
                        StyleSwatches(style: s).padding(.top, 6)
                    }
                }
                Text(theme.t("appearance")).textRole(theme.type.titleMedium).foregroundStyle(theme.colors.ink).padding(.top, 8)
                Picker(theme.t("appearance"), selection: $settings.themeMode) {
                    ForEach(ThemeMode.allCases) { Text(theme.t($0.nameKey)).tag($0) }
                }
                .pickerStyle(.segmented)
            }
        }
        .onAppear { selected = current ?? .navyCream; model.previewStyle = selected }
        // The whole screen takes on the style while you choose, before it is saved.
        .onChange(of: selected) { _, new in withAnimation(.easeInOut) { model.previewStyle = new } }
    }
}

/** Light and dark swatch strips for a style, with a sample of its heading face. */
struct StyleSwatches: View {
    let style: VisualStyle

    var body: some View {
        HStack(spacing: 10) {
            ForEach([false, true], id: \.self) { dark in
                let p = Palettes.of(style, dark: dark)
                let type = AgapeType(style: style, scale: 1)
                HStack(spacing: 6) {
                    Text("Aa").font(type.display.font(size: 22, weight: 600)).foregroundStyle(p.ink)
                    ForEach(Array([p.primary, p.accent, p.surfaceSunken].enumerated()), id: \.offset) { _, color in
                        Circle().fill(color).frame(width: 14, height: 14).overlay(Circle().stroke(p.line))
                    }
                    Spacer(minLength: 0)
                }
                .padding(10)
                .frame(maxWidth: .infinity)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(p.background))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(p.line))
            }
        }
    }
}
