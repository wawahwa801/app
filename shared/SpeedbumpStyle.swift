import CoreText
import SwiftUI

enum SpeedbumpPalette {
    static func orange(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 1, green: 0.68, blue: 0.50) : Color(red: 0.61, green: 0.22, blue: 0.08)
    }

    static func teal(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.56, green: 0.82, blue: 0.77) : Color(red: 0.13, green: 0.41, blue: 0.38)
    }

    static func gray(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.14, green: 0.13, blue: 0.13) : Color(red: 0.92, green: 0.90, blue: 0.89)
    }
}

struct SpeedbumpHeading: View {
    let title: String
    @Environment(\.colorScheme) private var scheme
    @ScaledMetric(relativeTo: .largeTitle) private var size = 55.0

    init(_ title: String) { self.title = title }

    private static let fontName: String? = {
        guard let url = Bundle.main.url(forResource: "Sacramento-Regular", withExtension: "ttf"),
              let descriptors = CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor],
              let descriptor = descriptors.first,
              let name = CTFontDescriptorCopyAttribute(descriptor, kCTFontNameAttribute) as? String
        else { return nil }
        CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        return name
    }()

    var body: some View {
        Text(title)
            .font(Self.fontName.map { Font.custom($0, fixedSize: size) } ?? .largeTitle)
            .foregroundStyle(SpeedbumpPalette.orange(scheme))
            .accessibilityAddTraits(.isHeader)
    }
}

struct SpeedbumpBackdrop: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ZStack {
            SpeedbumpPalette.gray(scheme)
            RadialGradient(colors: [.orange.opacity(scheme == .dark ? 0.17 : 0.26), .clear],
                           center: .topLeading, startRadius: 0, endRadius: 390)
            RadialGradient(colors: [.teal.opacity(0.19), .clear],
                           center: .bottomTrailing, startRadius: 0, endRadius: 330)
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

struct SpeedbumpGlass: ViewModifier {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    private let shape = RoundedRectangle(cornerRadius: 24)

    func body(content: Content) -> some View {
        if reduceTransparency {
            content.background(SpeedbumpPalette.gray(scheme), in: shape)
                .overlay(shape.strokeBorder(.primary.opacity(0.14)))
        } else if #available(iOS 26.0, macOS 26.0, *) {
            content.glassEffect(.regular, in: shape)
        } else {
            content.background(.regularMaterial, in: shape)
                .overlay(shape.strokeBorder(.white.opacity(scheme == .dark ? 0.20 : 0.85)))
        }
    }
}
