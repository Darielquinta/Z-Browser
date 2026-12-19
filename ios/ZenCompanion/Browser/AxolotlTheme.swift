import SwiftUI

/// A quiet accent for the browser's own controls. Page colors and private
/// browsing keep their existing appearance.
enum AxolotlTheme {
    static let key = "browser.axolotlTheme"

    static func iris(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.79, green: 0.75, blue: 0.98)
                        : Color(red: 0.38, green: 0.30, blue: 0.59)
    }

    static func rose(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 1, green: 0.73, blue: 0.81)
                        : Color(red: 0.61, green: 0.26, blue: 0.42)
    }
}

struct AxolotlRim: View {
    @Environment(\.colorScheme) private var scheme
    let enabled: Bool

    var body: some View {
        if enabled {
            Capsule()
                .strokeBorder(LinearGradient(
                    colors: [AxolotlTheme.iris(scheme).opacity(0.38),
                             AxolotlTheme.iris(scheme).opacity(0.08),
                             AxolotlTheme.rose(scheme).opacity(0.33)],
                    startPoint: .bottomLeading, endPoint: .topTrailing
                ), lineWidth: 1)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}

/// The hoodie patch, drawn in points so it stays crisp on both displays.
struct AxolotlPatch: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Canvas { context, size in
            let unit = min(size.width / 120, size.height / 72)
            context.translateBy(x: size.width / 2, y: size.height / 2)
            context.scaleBy(x: unit, y: unit)
            let plum = Color(red: 0.23, green: 0.17, blue: 0.34)
            let lilac = Color(red: 0.80, green: 0.76, blue: 0.98)
            let pink = Color(red: 1, green: 0.71, blue: 0.79)
            let cream = Color(red: 1, green: 0.94, blue: 0.88)
            let line = StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round)
            let outline = scheme == .dark ? lilac.opacity(0.65) : plum.opacity(0.82)
            for side in [-1.0, 1.0] {
                var gills = context
                gills.scaleBy(x: CGFloat(side), y: 1)
                for index in -1...1 {
                    var branch = gills
                    branch.translateBy(x: 21, y: CGFloat(index * 5))
                    branch.rotate(by: .degrees(Double(index) * 31))
                    let frill = Path(ellipseIn: CGRect(x: -2, y: -7, width: 34, height: 14))
                    branch.fill(frill, with: .color(pink))
                    branch.stroke(frill, with: .color(outline), style: line)
                    branch.fill(Path(ellipseIn: CGRect(x: 4, y: -4, width: 21, height: 8)),
                                with: .color(lilac))
                }
            }
            let face = Path(ellipseIn: CGRect(x: -31, y: -24, width: 62, height: 48))
            context.fill(face, with: .color(cream))
            context.stroke(face, with: .color(outline), style: line)
            for x in [CGFloat(-14), CGFloat(14)] {
                var eye = Path()
                eye.move(to: CGPoint(x: x - 4, y: 1))
                eye.addQuadCurve(to: CGPoint(x: x + 4, y: 1), control: CGPoint(x: x, y: 5))
                context.stroke(eye, with: .color(plum), style: line)
                context.fill(Path(ellipseIn: CGRect(x: x - 5, y: 7, width: 10, height: 4)),
                             with: .color(pink.opacity(0.8)))
            }
            var smile = Path()
            smile.move(to: CGPoint(x: -6, y: 8))
            smile.addQuadCurve(to: CGPoint(x: 0, y: 8), control: CGPoint(x: -3, y: 11))
            smile.addQuadCurve(to: CGPoint(x: 6, y: 8), control: CGPoint(x: 3, y: 11))
            context.stroke(smile, with: .color(plum), style: line)
            var star = Path()
            for i in 0..<10 {
                let angle = Double(i) * .pi / 5 - .pi / 2
                let radius: Double = i.isMultiple(of: 2) ? 6 : 3.2
                let point = CGPoint(x: cos(angle) * radius, y: -11 + sin(angle) * radius)
                if i == 0 { star.move(to: point) } else { star.addLine(to: point) }
            }
            star.closeSubpath()
            context.fill(star, with: .color(pink))
            context.stroke(star, with: .color(plum.opacity(0.55)),
                           style: StrokeStyle(lineWidth: 1.4, lineJoin: .round))
        }
        .aspectRatio(120.0 / 72.0, contentMode: .fit)
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

struct AxolotlStartPage: View {
    @Environment(\.colorScheme) private var scheme
    let bottomInset: CGFloat

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [AxolotlTheme.iris(scheme).opacity(0.07),
                         AxolotlTheme.rose(scheme).opacity(0.025)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
            GeometryReader { proxy in
                let room = proxy.size.height - bottomInset
                if room > 110 {
                    VStack(spacing: 2) {
                        AxolotlPatch()
                            .frame(width: min(100, proxy.size.width * 0.22))
                        Ellipse()
                            .fill(AxolotlTheme.iris(scheme).opacity(0.11))
                            .frame(width: 52, height: 5)
                    }
                    .position(x: proxy.size.width / 2, y: room / 2)
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
