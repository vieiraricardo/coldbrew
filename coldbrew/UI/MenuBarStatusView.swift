import AppKit
import SwiftUI

nonisolated struct MenuBarRenderState: Equatable, Sendable {
    let tempText: String?
    let rpmText: String?
    let showsAwakeDot: Bool
    let isPopoverOpen: Bool
}

enum MenuBarStatusItemRenderer {
    private static let height: CGFloat = 22
    private static let horizontalPadding: CGFloat = 9
    private static let itemSpacing: CGFloat = 6
    private static let iconSize: CGFloat = 13
    private static let awakeDotSize: CGFloat = 4
    private static let minWidth: CGFloat = 44
    private static let textKern: CGFloat = -0.22

    private static let tempFont = ColdBrewFont.nsMono(11, weight: .medium)
    private static let rpmFont = ColdBrewFont.nsMono(11, weight: .regular)

    private static let strawPath = ColdBrewLogoIcon.strawPath().cgPath
    private static let cupPath = ColdBrewLogoIcon.cupPath().cgPath
    private static let upperIceCubePath = ColdBrewLogoIcon.upperIceCubePath(compact: true).cgPath
    private static let lowerIceCubePath = ColdBrewLogoIcon.lowerIceCubePath(compact: true).cgPath

    static func makeImage(for state: MenuBarRenderState) -> NSImage {
        let tempFont = Self.tempFont
        let rpmFont = Self.rpmFont
        let strawPath = Self.strawPath
        let cupPath = Self.cupPath
        let upperIceCubePath = Self.upperIceCubePath
        let lowerIceCubePath = Self.lowerIceCubePath

        let tempMeasure = state.tempText.map {
            NSAttributedString(string: $0, attributes: [.font: tempFont, .kern: textKern]).size()
        }
        let rpmMeasure = state.rpmText.map {
            NSAttributedString(string: $0, attributes: [.font: rpmFont, .kern: textKern]).size()
        }

        var itemCount = 1 // logo icon
        var contentWidth = iconSize

        if let tempMeasure {
            itemCount += 1
            contentWidth += ceil(tempMeasure.width)
        }
        if state.showsAwakeDot {
            itemCount += 1
            contentWidth += awakeDotSize
        }
        if let rpmMeasure {
            itemCount += 1
            contentWidth += ceil(rpmMeasure.width)
        }
        if itemCount > 1 {
            contentWidth += itemSpacing * CGFloat(itemCount - 1)
        }

        let totalWidth = max(ceil(contentWidth + horizontalPadding * 2), minWidth)

        let image = NSImage(size: NSSize(width: totalWidth, height: height), flipped: true) { rect in
            let isLight = NSAppearance.currentDrawing().bestMatch(from: [.darkAqua, .aqua]) == .aqua
            let palette = isLight ? ColdBrewPalette.light : ColdBrewPalette.dark

            if state.isPopoverOpen {
                let pillRect = NSRect(x: 0.5, y: 0.5, width: rect.width - 1, height: rect.height - 1)
                let pillPath = NSBezierPath(roundedRect: pillRect, xRadius: 6, yRadius: 6)
                NSColor(palette.menuBarActivePillFill).setFill()
                pillPath.fill()
                NSColor(palette.menuBarActivePillBorder).setStroke()
                pillPath.lineWidth = 1
                pillPath.stroke()
            }

            var cursorX = (rect.width - contentWidth) / 2.0

            if let ctx = NSGraphicsContext.current?.cgContext {
                let scale = iconSize / 16.0
                let iconY = (rect.height - iconSize) / 2.0
                ctx.saveGState()
                ctx.translateBy(x: cursorX, y: iconY)
                ctx.scaleBy(x: scale, y: scale)
                ctx.setLineCap(.round)
                ctx.setLineJoin(.round)
                ctx.setLineWidth(ColdBrewLogoStyle.menuBar.strokeWidth)

                ctx.setStrokeColor(NSColor(palette.brandPrimary).cgColor)
                ctx.addPath(strawPath)
                ctx.strokePath()

                ctx.setStrokeColor(NSColor(palette.brandOutline).cgColor)
                ctx.addPath(cupPath)
                ctx.strokePath()

                ctx.setFillColor(NSColor(palette.brandPrimary).cgColor)
                ctx.addPath(upperIceCubePath)
                ctx.fillPath()
                ctx.addPath(lowerIceCubePath)
                ctx.fillPath()
                ctx.restoreGState()
            }
            cursorX += iconSize

            if let tempText = state.tempText, let tempMeasure {
                cursorX += itemSpacing
                let attr = NSAttributedString(
                    string: tempText,
                    attributes: [
                        .font: tempFont,
                        .kern: textKern,
                        .foregroundColor: NSColor(palette.textPrimary)
                    ]
                )
                let textY = (rect.height - tempMeasure.height) / 2.0
                attr.draw(at: NSPoint(x: cursorX, y: textY))
                cursorX += ceil(tempMeasure.width)
            }

            if state.showsAwakeDot {
                cursorX += itemSpacing
                let dotRect = NSRect(
                    x: cursorX,
                    y: (rect.height - awakeDotSize) / 2.0,
                    width: awakeDotSize,
                    height: awakeDotSize
                )
                NSColor(palette.accentBrew).setFill()
                NSBezierPath(ovalIn: dotRect).fill()
                cursorX += awakeDotSize
            }

            if let rpmText = state.rpmText, let rpmMeasure {
                cursorX += itemSpacing
                let attr = NSAttributedString(
                    string: rpmText,
                    attributes: [
                        .font: rpmFont,
                        .kern: textKern,
                        .foregroundColor: NSColor(palette.textPrimary.opacity(0.72))
                    ]
                )
                let textY = (rect.height - rpmMeasure.height) / 2.0
                attr.draw(at: NSPoint(x: cursorX, y: textY))
            }

            return true
        }
        image.isTemplate = false
        return image
    }
}

struct MenuBarStatusView: View {
    @Bindable var store: ColdBrewStore
    let isPopoverOpen: Bool
    var previewAwakeDot: Bool = false

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ColdBrewTheme.palette(for: colorScheme)

        HStack(spacing: 6) {
            ColdBrewLogoIcon(size: 13, style: .menuBar)

            if store.preferences.showMenuBarTemperature {
                Text(store.statusBarTempText)
                    .font(ColdBrewFont.mono(11, weight: .medium))
                    .tracking(-0.22)
                    .foregroundStyle(palette.textPrimary)
                    .contentTransition(.numericText())
                    .animation(.easeOut(duration: 0.20), value: store.statusBarTempText)
            }

            if (store.awakeManager.isActive || previewAwakeDot) && store.preferences.showMenuBarAwakeDot {
                Circle()
                    .fill(palette.accentBrew)
                    .frame(width: 4, height: 4)
                    .transition(.scale.combined(with: .opacity))
            }

            if store.preferences.showMenuBarRPM {
                Text(store.statusBarRPMText)
                    .font(ColdBrewFont.mono(11))
                    .tracking(-0.22)
                    .foregroundStyle(palette.textPrimary.opacity(0.72))
                    .contentTransition(.numericText())
                    .animation(.easeOut(duration: 0.20), value: store.statusBarRPMText)
            }
        }
        .padding(.horizontal, 9)
        .frame(height: 22)
        .background {
            if isPopoverOpen {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(palette.menuBarActivePillFill)
                    .overlay {
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .strokeBorder(palette.menuBarActivePillBorder, lineWidth: 1)
                    }
            }
        }
        .animation(.easeOut(duration: 0.16), value: isPopoverOpen)
        .fixedSize()
    }
}
