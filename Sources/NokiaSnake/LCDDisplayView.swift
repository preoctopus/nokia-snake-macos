import SnakeCore
import SwiftUI

/// Renders a `96 × 64` ``LCDFramebuffer`` using SwiftUI `Canvas` with authentic monochrome
/// dot-matrix sub-pixel gaps, subtle reflective backing shadow ghosting, and Nokia 3310 backlight themes.
struct LCDDisplayView: View {
    /// Monochrome pixel grid to display.
    let framebuffer: LCDFramebuffer
    /// Active backlight/glass color palette.
    let backlight: BacklightStyle

    /// Resolves LCD background, active ink, inactive matrix, and shadow colors for ``backlight``.
    private var palette: LCDPalette {
        switch backlight {
        case .nokiaGreen:
            return LCDPalette(
                bgTop: Color(red: 0.60, green: 0.78, blue: 0.18),
                bgBottom: Color(red: 0.51, green: 0.69, blue: 0.14),
                pixelOn: Color(red: 0.09, green: 0.14, blue: 0.05),
                pixelShadow: Color(red: 0.12, green: 0.20, blue: 0.06, opacity: 0.22),
                pixelOff: Color(red: 0.12, green: 0.20, blue: 0.06, opacity: 0.065),
                glow: Color(red: 0.58, green: 0.80, blue: 0.16, opacity: 0.35)
            )
        case .classicOlive:
            return LCDPalette(
                bgTop: Color(red: 0.65, green: 0.69, blue: 0.53),
                bgBottom: Color(red: 0.57, green: 0.61, blue: 0.46),
                pixelOn: Color(red: 0.13, green: 0.15, blue: 0.11),
                pixelShadow: Color(red: 0.15, green: 0.17, blue: 0.12, opacity: 0.20),
                pixelOff: Color(red: 0.15, green: 0.17, blue: 0.12, opacity: 0.055),
                glow: Color.clear
            )
        case .iceBlue:
            return LCDPalette(
                bgTop: Color(red: 0.54, green: 0.82, blue: 0.94),
                bgBottom: Color(red: 0.42, green: 0.72, blue: 0.87),
                pixelOn: Color(red: 0.05, green: 0.13, blue: 0.20),
                pixelShadow: Color(red: 0.06, green: 0.15, blue: 0.24, opacity: 0.22),
                pixelOff: Color(red: 0.06, green: 0.15, blue: 0.24, opacity: 0.065),
                glow: Color(red: 0.45, green: 0.80, blue: 0.96, opacity: 0.35)
            )
        }
    }

    var body: some View {
        let p = palette
        ZStack {
            // Reflective LCD glass backing gradient
            LinearGradient(
                colors: [p.bgTop, p.bgBottom],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            // Crisp dot-matrix pixel grid rendered in CoreGraphics Canvas
            Canvas { context, size in
                let cols = LCDFramebuffer.width
                let rows = LCDFramebuffer.height
                let padX: CGFloat = max(4, size.width * 0.025)
                let padY: CGFloat = max(4, size.height * 0.03)
                let usableW = size.width - padX * 2
                let usableH = size.height - padY * 2

                let pitch = min(usableW / CGFloat(cols), usableH / CGFloat(rows))
                let gridW = pitch * CGFloat(cols)
                let gridH = pitch * CGFloat(rows)
                let originX = (size.width - gridW) / 2
                let originY = (size.height - gridH) / 2

                let gap = max(0.45, pitch * 0.13)
                let dotSize = max(1.0, pitch - gap)
                let shadowOffset = max(0.5, pitch * 0.18)

                // Batch all off, shadow, and on pixel rects into three paths so CoreGraphics
                // draws the entire 6,144-pixel matrix in just 3 fill calls per frame.
                var offPath = Path()
                var shadowPath = Path()
                var onPath = Path()

                for y in 0..<rows {
                    let py = originY + CGFloat(y) * pitch
                    for x in 0..<cols {
                        let px = originX + CGFloat(x) * pitch
                        let rect = CGRect(x: px, y: py, width: dotSize, height: dotSize)
                        if framebuffer[x, y] {
                            onPath.addRect(rect)
                            shadowPath.addRect(rect.offsetBy(dx: shadowOffset, dy: shadowOffset))
                        } else {
                            offPath.addRect(rect)
                        }
                    }
                }

                context.fill(offPath, with: .color(p.pixelOff))
                context.fill(shadowPath, with: .color(p.pixelShadow))
                context.fill(onPath, with: .color(p.pixelOn))
            }

            // Subtle top-left glass reflection sheen & recessed bezel inner shadow
            LinearGradient(
                colors: [
                    Color.white.opacity(0.14),
                    Color.white.opacity(0.02),
                    Color.clear
                ],
                startPoint: .topLeading,
                endPoint: .center
            )
            .allowsHitTesting(false)

            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .strokeBorder(Color.black.opacity(0.35), lineWidth: 2)
                .blur(radius: 1.5)
                .allowsHitTesting(false)
        }
        .aspectRatio(CGFloat(LCDFramebuffer.width) / CGFloat(LCDFramebuffer.height), contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .strokeBorder(Color.black.opacity(0.65), lineWidth: 1.5)
        )
        .shadow(color: p.glow, radius: 10, x: 0, y: 0)
    }
}

/// Color tokens defining a single monochrome LCD backlight appearance.
private struct LCDPalette {
    let bgTop: Color
    let bgBottom: Color
    let pixelOn: Color
    let pixelShadow: Color
    let pixelOff: Color
    let glow: Color
}
