import SwiftUI

enum BrandPalette {
    static let pink = Color(red: 1, green: 0.60, blue: 0.78)
    static let blue = Color(red: 0.60, green: 0.85, blue: 1)
    static let ink = Color(red: 0.08, green: 0.09, blue: 0.17)
    static let pinkSurface = Color(red: 0.24, green: 0.11, blue: 0.20)
    static let blueSurface = Color(red: 0.07, green: 0.17, blue: 0.25)
}

struct BrandBackdrop: View {
    var body: some View {
        ZStack {
            Color.black
            RadialGradient(colors: [BrandPalette.pink.opacity(0.20), .clear],
                           center: .topLeading, startRadius: 0, endRadius: 180)
            RadialGradient(colors: [BrandPalette.blue.opacity(0.17), .clear],
                           center: .bottomTrailing, startRadius: 0, endRadius: 170)
        }.ignoresSafeArea().accessibilityHidden(true)
    }
}

struct BrandGlass: ViewModifier {
    let tint: Color
    var interactive = false
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    private var useSolidPanels: Bool {
        #if DEBUG && targetEnvironment(simulator)
        if ProcessInfo.processInfo.environment["LULIE_PREVIEW_SOLID_PANELS"] == "1" { return true }
        #endif
        return contrast == .increased || reduceTransparency
    }

    @ViewBuilder
    func body(content: Content) -> some View {
        if useSolidPanels {
            content
                .background(BrandPalette.ink, in: RoundedRectangle(cornerRadius: 22))
                .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(tint, lineWidth: 2))
        } else if #available(watchOS 26, *) {
            content.glassEffect(.regular.tint(tint.opacity(interactive ? 0.65 : 0.12)).interactive(interactive),
                                in: RoundedRectangle(cornerRadius: 22))
        } else {
            content
                .background(LinearGradient(colors: [tint.opacity(0.28), BrandPalette.ink],
                                           startPoint: .topLeading, endPoint: .bottomTrailing),
                            in: RoundedRectangle(cornerRadius: 22))
                .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(
                    LinearGradient(colors: [tint.opacity(0.65), tint.opacity(0.15)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1))
        }
    }
}

struct BrandButtonStyle: ButtonStyle {
    var tint = BrandPalette.pink
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.isEnabled) private var isEnabled

    private var textColor: Color {
        #if DEBUG && targetEnvironment(simulator)
        if ProcessInfo.processInfo.environment["LULIE_PREVIEW_SOLID_PANELS"] == "1" { return .white }
        #endif
        if #available(watchOS 26, *), contrast != .increased, !reduceTransparency {
            return BrandPalette.ink
        }
        return .white
    }

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.body, design: .rounded, weight: .semibold))
            .foregroundStyle(textColor)
            .frame(maxWidth: .infinity, minHeight: 44)
            .padding(.horizontal, 10)
            .contentShape(RoundedRectangle(cornerRadius: 22))
            .modifier(BrandGlass(tint: tint, interactive: true))
            .opacity(isEnabled ? 1 : 0.5)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.96 : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

// Simulator-only visual checks; production always follows the wearer's settings.
struct PreviewTypography: ViewModifier {
    @ViewBuilder
    func body(content: Content) -> some View {
        #if DEBUG && targetEnvironment(simulator)
        if ProcessInfo.processInfo.environment["LULIE_PREVIEW_LARGE_TEXT"] == "1" {
            content.dynamicTypeSize(.xxxLarge)
        } else { content }
        #else
        content
        #endif
    }
}

struct CompanionMark: View {
    var size: CGFloat = 64
    var body: some View {
        Image("Companion")
            .resizable().scaledToFit()
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

struct DateCard: View {
    let title: String
    let day: String
    var editable = false
    var body: some View {
        HStack(spacing: 8) {
            DateLabel(title: title, day: day)
            Spacer(minLength: 0)
            if editable {
                Image(systemName: "chevron.right").font(.caption).foregroundStyle(BrandPalette.blue)
            }
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .padding(12)
        .modifier(BrandGlass(tint: BrandPalette.blue))
        .contentShape(RoundedRectangle(cornerRadius: 22))
    }
}

struct DateLabel: View {
    let title: String
    let day: String
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption).foregroundStyle(BrandPalette.blue)
            if day == CivilDay.key(Date()) { Text("Today").font(.headline) }
            else if let date = CivilDay.date(day) {
                Text(date, format: .dateTime.month(.abbreviated).day().year())
            }
        }
    }
}

// App-owned pages inherit their entire presentation from this contract.
// Routes accept only BrandedScreen destinations; the build guard rejects custom bodies.
enum BrandScreenLayout { case scroll, fill }

protocol BrandedScreen: View {
    associatedtype ScreenContent: View
    var screenTitle: String? { get }
    var screenLayout: BrandScreenLayout { get }
    @ViewBuilder var screenContent: ScreenContent { get }
}

extension BrandedScreen {
    var screenTitle: String? { nil }
    var screenLayout: BrandScreenLayout { .scroll }
    var body: some View {
        BrandScreenShell(title: screenTitle, layout: screenLayout) { screenContent }
    }
}

private struct BrandScreenShell<Content: View>: View {
    let title: String?
    let layout: BrandScreenLayout
    @ViewBuilder var content: Content
    @Environment(\.isLuminanceReduced) private var dimmed

    var body: some View {
        Group {
            switch layout {
            case .scroll: BrandScroll { content }
            case .fill: content
            }
        }
        .background { BrandBackdrop() }
        .tint(BrandPalette.pink)
        .fontDesign(.rounded)
        .buttonStyle(BrandButtonStyle())
        .privacySensitive()
        .redacted(reason: dimmed ? .placeholder : [])
        .modifier(BrandTitle(title: title))
    }
}

private struct BrandTitle: ViewModifier {
    let title: String?
    @ViewBuilder func body(content: Content) -> some View {
        if let title { content.navigationTitle(title) }
        else { content }
    }
}

struct BrandScroll<Content: View>: View {
    var alignment: HorizontalAlignment = .leading
    var spacing: CGFloat = 10
    var verticalInset: CGFloat = 10
    var minimumHeight: CGFloat? = nil
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: alignment, spacing: spacing) { content }
                .padding(.horizontal, 10).padding(.vertical, verticalInset)
                .frame(maxWidth: .infinity, minHeight: minimumHeight)
        }
    }
}

struct BrandedNavigation<Root: BrandedScreen>: View {
    @ViewBuilder var root: Root
    var body: some View { NavigationStack { root } }
}

struct BrandedNavigationLink<Destination: BrandedScreen, Label: View>: View {
    @ViewBuilder var destination: Destination
    @ViewBuilder var label: Label
    var body: some View { NavigationLink { destination } label: { label } }
}

extension View {
    func brandSheet<Destination: BrandedScreen>(isPresented: Binding<Bool>,
        @ViewBuilder destination: @escaping () -> Destination) -> some View {
        sheet(isPresented: isPresented) { BrandedNavigation { destination() } }
    }
}

struct BrandWheel<Selection: Hashable, Options: View>: View {
    let title: String
    @Binding var selection: Selection
    @ViewBuilder var options: Options
    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: 2) {
            Text(title).font(.caption).foregroundStyle(BrandPalette.blue)
            Picker(title, selection: $selection) { options }
                .pickerStyle(.wheel).labelsHidden()
                .font(.system(size: 16, weight: .semibold, design: .rounded))
                .foregroundStyle(.white).tint(BrandPalette.blue)
                .focused($focused)
                .focusEffectDisabled()
                .overlay(RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(focused ? BrandPalette.blue : BrandPalette.pink.opacity(0.5), lineWidth: 2)
                    .allowsHitTesting(false))
        }.frame(maxWidth: .infinity)
    }
}

struct BrandToggle: View {
    let title: String
    @Binding var isOn: Bool
    var body: some View {
        Toggle(title, isOn: $isOn)
            .tint(BrandPalette.pink)
            .padding(12)
            .modifier(BrandGlass(tint: BrandPalette.blue))
    }
}

struct BrandCard<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 8) { content }
            .font(.callout)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .modifier(BrandGlass(tint: BrandPalette.blue))
    }
}
