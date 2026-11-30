import SwiftUI

private struct ScaledVectorPath: Shape {
    let path: Path
    var viewBox: CGFloat = 16.0

    func path(in rect: CGRect) -> Path {
        let s = min(rect.width, rect.height) / viewBox
        return path.applying(CGAffineTransform(scaleX: s, y: s))
    }
}

private struct WirelessArcShape: Shape {
    let path: Path

    func path(in rect: CGRect) -> Path {
        let sx = rect.width / 16.0
        let sy = (rect.height * (11.0 / 13.0)) / 12.0
        let yPad = (rect.height - (12.0 * sy)) / 2.0
        let transform = CGAffineTransform(scaleX: sx, y: sy).translatedBy(x: 0, y: yPad / max(sy, 0.01))
        return path.applying(transform)
    }
}

nonisolated enum ColdBrewLogoStyle: Sendable {
    case header
    case sidebar
    case menuBar

    var isCompact: Bool {
        switch self {
        case .header: return false
        case .sidebar, .menuBar: return true
        }
    }

    var strokeWidth: CGFloat {
        isCompact ? 1.35 : 1.3
    }

    var usesUniformCubes: Bool {
        self == .menuBar
    }
}

struct ColdBrewLogoIcon: View {
    var size: CGFloat = 16
    var style: ColdBrewLogoStyle = .header
    var primaryColor: Color? = nil
    var outlineColor: Color? = nil
    var secondaryCubeColor: Color? = nil

    @Environment(\.colorScheme) private var colorScheme

    private static let cachedStrawPath = strawPath()
    private static let cachedCupPath = cupPath()
    private static let cachedUpperCompactPath = upperIceCubePath(compact: true)
    private static let cachedUpperRegularPath = upperIceCubePath(compact: false)
    private static let cachedLowerCompactPath = lowerIceCubePath(compact: true)
    private static let cachedLowerRegularPath = lowerIceCubePath(compact: false)

    var body: some View {
        let palette = ColdBrewTheme.palette(for: colorScheme)
        let resolvedPrimary = primaryColor ?? palette.brandPrimary
        let resolvedOutline = outlineColor ?? palette.brandOutline
        let resolvedSecondaryCube = secondaryCubeColor ?? palette.brandSecondary
        let resolvedLowerCube = style.usesUniformCubes ? resolvedPrimary : resolvedSecondaryCube
        let s = size / 16.0

        ZStack {
            ScaledVectorPath(path: Self.cachedStrawPath)
                .stroke(resolvedPrimary, style: StrokeStyle(lineWidth: style.strokeWidth * s, lineCap: .round))

            ScaledVectorPath(path: Self.cachedCupPath)
                .stroke(resolvedOutline, style: StrokeStyle(lineWidth: style.strokeWidth * s, lineCap: .round, lineJoin: .round))

            ScaledVectorPath(path: style.isCompact ? Self.cachedUpperCompactPath : Self.cachedUpperRegularPath)
                .fill(resolvedPrimary)

            ScaledVectorPath(path: style.isCompact ? Self.cachedLowerCompactPath : Self.cachedLowerRegularPath)
                .fill(resolvedLowerCube)
        }
        .frame(width: size, height: size)
    }

    nonisolated static func strawPath() -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 11.55, y: 1.4))
        path.addLine(to: CGPoint(x: 9.95, y: 6.8))
        return path
    }

    nonisolated static func cupPath() -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 3.6, y: 4.8))
        path.addLine(to: CGPoint(x: 12.2, y: 4.8))
        path.addLine(to: CGPoint(x: 11.3, y: 13.1))
        path.addCurve(
            to: CGPoint(x: 9.85, y: 14.4),
            control1: CGPoint(x: 11.2, y: 13.85),
            control2: CGPoint(x: 10.6, y: 14.4)
        )
        path.addLine(to: CGPoint(x: 5.95, y: 14.4))
        path.addCurve(
            to: CGPoint(x: 4.5, y: 13.1),
            control1: CGPoint(x: 5.2, y: 14.4),
            control2: CGPoint(x: 4.6, y: 13.85)
        )
        path.closeSubpath()
        return path
    }

    nonisolated static func upperIceCubePath(compact: Bool) -> Path {
        var path = Path()
        if compact {
            path.move(to: CGPoint(x: 5.82, y: 6.99))
            path.addLine(to: CGPoint(x: 7.10, y: 6.71))
            path.addQuadCurve(to: CGPoint(x: 7.71, y: 7.12), control: CGPoint(x: 7.61, y: 6.61))
            path.addLine(to: CGPoint(x: 7.99, y: 8.40))
            path.addQuadCurve(to: CGPoint(x: 7.58, y: 9.01), control: CGPoint(x: 8.09, y: 8.91))
            path.addLine(to: CGPoint(x: 6.30, y: 9.29))
            path.addQuadCurve(to: CGPoint(x: 5.69, y: 8.88), control: CGPoint(x: 5.79, y: 9.39))
            path.addLine(to: CGPoint(x: 5.41, y: 7.60))
            path.addQuadCurve(to: CGPoint(x: 5.82, y: 6.99), control: CGPoint(x: 5.31, y: 7.09))
        } else {
            path.move(to: CGPoint(x: 5.92, y: 7.03))
            path.addLine(to: CGPoint(x: 7.11, y: 6.77))
            path.addQuadCurve(to: CGPoint(x: 7.72, y: 7.17), control: CGPoint(x: 7.62, y: 6.67))
            path.addLine(to: CGPoint(x: 7.98, y: 8.36))
            path.addQuadCurve(to: CGPoint(x: 7.58, y: 8.97), control: CGPoint(x: 8.08, y: 8.87))
            path.addLine(to: CGPoint(x: 6.39, y: 9.23))
            path.addQuadCurve(to: CGPoint(x: 5.78, y: 8.83), control: CGPoint(x: 5.88, y: 9.33))
            path.addLine(to: CGPoint(x: 5.52, y: 7.64))
            path.addQuadCurve(to: CGPoint(x: 5.92, y: 7.03), control: CGPoint(x: 5.42, y: 7.13))
        }
        path.closeSubpath()
        return path
    }

    nonisolated static func lowerIceCubePath(compact: Bool) -> Path {
        var path = Path()
        if compact {
            path.move(to: CGPoint(x: 8.48, y: 9.98))
            path.addLine(to: CGPoint(x: 9.74, y: 10.28))
            path.addQuadCurve(to: CGPoint(x: 10.12, y: 10.88), control: CGPoint(x: 10.23, y: 10.39))
            path.addLine(to: CGPoint(x: 9.82, y: 12.14))
            path.addQuadCurve(to: CGPoint(x: 9.22, y: 12.52), control: CGPoint(x: 9.71, y: 12.63))
            path.addLine(to: CGPoint(x: 7.96, y: 12.22))
            path.addQuadCurve(to: CGPoint(x: 7.58, y: 11.62), control: CGPoint(x: 7.47, y: 12.11))
            path.addLine(to: CGPoint(x: 7.88, y: 10.36))
            path.addQuadCurve(to: CGPoint(x: 8.48, y: 9.98), control: CGPoint(x: 7.99, y: 9.87))
        } else {
            path.move(to: CGPoint(x: 8.53, y: 10.04))
            path.addLine(to: CGPoint(x: 9.70, y: 10.33))
            path.addQuadCurve(to: CGPoint(x: 10.06, y: 10.93), control: CGPoint(x: 10.18, y: 10.45))
            path.addLine(to: CGPoint(x: 9.77, y: 12.10))
            path.addQuadCurve(to: CGPoint(x: 9.17, y: 12.46), control: CGPoint(x: 9.65, y: 12.58))
            path.addLine(to: CGPoint(x: 8.00, y: 12.17))
            path.addQuadCurve(to: CGPoint(x: 7.64, y: 11.57), control: CGPoint(x: 7.52, y: 12.05))
            path.addLine(to: CGPoint(x: 7.93, y: 10.40))
            path.addQuadCurve(to: CGPoint(x: 8.53, y: 10.04), control: CGPoint(x: 8.05, y: 9.92))
        }
        path.closeSubpath()
        return path
    }
}

struct CheckCircleIcon: View {
    var size: CGFloat = 12
    var color: Color? = nil

    @Environment(\.colorScheme) private var colorScheme

    private static let circleAndCheckPath: Path = {
        var path = Path(ellipseIn: CGRect(x: 2.5, y: 2.5, width: 11, height: 11))
        path.move(to: CGPoint(x: 5.5, y: 8.2))
        path.addLine(to: CGPoint(x: 7.2, y: 9.9))
        path.addLine(to: CGPoint(x: 10.8, y: 6.2))
        return path
    }()

    var body: some View {
        let resolvedColor = color ?? ColdBrewTheme.palette(for: colorScheme).accentCool
        let s = size / 16.0

        ScaledVectorPath(path: Self.circleAndCheckPath)
            .stroke(resolvedColor, style: StrokeStyle(lineWidth: 1.3 * s, lineCap: .round, lineJoin: .round))
            .frame(width: size, height: size)
    }
}

struct CheckmarkIcon: View {
    var size: CGFloat = 10
    var color: Color? = nil

    @Environment(\.colorScheme) private var colorScheme

    private static let checkPath: Path = {
        var p = Path()
        p.move(to: CGPoint(x: 2.2, y: 6.2))
        p.addLine(to: CGPoint(x: 4.8, y: 8.8))
        p.addLine(to: CGPoint(x: 9.8, y: 3.4))
        return p
    }()

    var body: some View {
        let resolvedColor = color ?? ColdBrewTheme.palette(for: colorScheme).textPrimary
        let s = size / 12.0

        ScaledVectorPath(path: Self.checkPath, viewBox: 12.0)
            .stroke(resolvedColor, style: StrokeStyle(lineWidth: 1.5 * s, lineCap: .round, lineJoin: .round))
            .frame(width: size, height: size)
    }
}

struct ChevronLeftIcon: View {
    var size: CGFloat = 12
    var color: Color? = nil

    @Environment(\.colorScheme) private var colorScheme

    private static let chevronPath: Path = {
        var p = Path()
        p.move(to: CGPoint(x: 7.5, y: 2.5))
        p.addLine(to: CGPoint(x: 4.0, y: 6.0))
        p.addLine(to: CGPoint(x: 7.5, y: 9.5))
        return p
    }()

    var body: some View {
        let resolvedColor = color ?? ColdBrewTheme.palette(for: colorScheme).textPrimary
        let s = size / 12.0

        ScaledVectorPath(path: Self.chevronPath, viewBox: 12.0)
            .stroke(resolvedColor, style: StrokeStyle(lineWidth: 1.4 * s, lineCap: .round, lineJoin: .round))
            .frame(width: size, height: size)
    }
}

struct ChevronRightIcon: View {
    var size: CGFloat = 10
    var color: Color? = nil

    @Environment(\.colorScheme) private var colorScheme

    private static let chevronPath: Path = {
        var p = Path()
        p.move(to: CGPoint(x: 4.5, y: 2.5))
        p.addLine(to: CGPoint(x: 8.0, y: 6.0))
        p.addLine(to: CGPoint(x: 4.5, y: 9.5))
        return p
    }()

    var body: some View {
        let resolvedColor = color ?? ColdBrewTheme.palette(for: colorScheme).textSecondary
        let s = size / 12.0

        ScaledVectorPath(path: Self.chevronPath, viewBox: 12.0)
            .stroke(resolvedColor, style: StrokeStyle(lineWidth: 1.35 * s, lineCap: .round, lineJoin: .round))
            .frame(width: size, height: size)
    }
}

struct CoffeeCupIcon: View {
    var isActive: Bool
    var size: CGFloat = 15
    var showSteam: Bool = true
    var overrideColor: Color? = nil

    @Environment(\.colorScheme) private var colorScheme

    private static let cupPath: Path = {
        var cup = Path()
        cup.move(to: CGPoint(x: 3, y: 6.5))
        cup.addLine(to: CGPoint(x: 11, y: 6.5))
        cup.addLine(to: CGPoint(x: 11, y: 10.5))
        cup.addCurve(to: CGPoint(x: 8, y: 13.5), control1: CGPoint(x: 11, y: 12.2), control2: CGPoint(x: 9.7, y: 13.5))
        cup.addLine(to: CGPoint(x: 6, y: 13.5))
        cup.addCurve(to: CGPoint(x: 3, y: 10.5), control1: CGPoint(x: 4.3, y: 13.5), control2: CGPoint(x: 3, y: 12.2))
        cup.closeSubpath()
        return cup
    }()

    private static let handlePath: Path = {
        var handle = Path()
        handle.move(to: CGPoint(x: 11, y: 7.5))
        handle.addLine(to: CGPoint(x: 12.2, y: 7.5))
        handle.addCurve(to: CGPoint(x: 13.6, y: 8.9), control1: CGPoint(x: 13.0, y: 7.5), control2: CGPoint(x: 13.6, y: 8.1))
        handle.addCurve(to: CGPoint(x: 12.2, y: 10.3), control1: CGPoint(x: 13.6, y: 9.7), control2: CGPoint(x: 13.0, y: 10.3))
        handle.addLine(to: CGPoint(x: 11, y: 10.3))
        return handle
    }()

    private static let steamPath: Path = {
        var steam = Path()
        steam.move(to: CGPoint(x: 5.5, y: 2.5))
        steam.addCurve(to: CGPoint(x: 6.2, y: 4.5), control1: CGPoint(x: 5.5, y: 3.4), control2: CGPoint(x: 6.2, y: 3.7))
        steam.move(to: CGPoint(x: 8.5, y: 2.5))
        steam.addCurve(to: CGPoint(x: 9.2, y: 4.5), control1: CGPoint(x: 8.5, y: 3.4), control2: CGPoint(x: 9.2, y: 3.7))
        return steam
    }()

    var body: some View {
        let palette = ColdBrewTheme.palette(for: colorScheme)
        let cupColor = overrideColor ?? (isActive ? palette.textPrimary : palette.textSecondary)
        let steamColor = isActive ? palette.accentBrew : palette.textMuted
        let s = size / 16.0

        ZStack {
            ScaledVectorPath(path: Self.cupPath)
                .stroke(cupColor, style: StrokeStyle(lineWidth: 1.35 * s, lineCap: .round, lineJoin: .round))

            ScaledVectorPath(path: Self.handlePath)
                .stroke(cupColor, style: StrokeStyle(lineWidth: 1.35 * s, lineCap: .round))

            if showSteam {
                ScaledVectorPath(path: Self.steamPath)
                    .stroke(steamColor, style: StrokeStyle(lineWidth: 1.25 * s, lineCap: .round))
            }
        }
        .frame(width: size, height: size)
    }
}

struct ChevronDownIcon: View {
    var size: CGFloat = 10
    var color: Color? = nil

    @Environment(\.colorScheme) private var colorScheme

    private static let chevronPath: Path = {
        var p = Path()
        p.move(to: CGPoint(x: 3.0, y: 4.5))
        p.addLine(to: CGPoint(x: 6.0, y: 7.5))
        p.addLine(to: CGPoint(x: 9.0, y: 4.5))
        return p
    }()

    var body: some View {
        let resolvedColor = color ?? ColdBrewTheme.palette(for: colorScheme).textSecondary
        let s = size / 12.0

        ScaledVectorPath(path: Self.chevronPath, viewBox: 12.0)
            .stroke(resolvedColor, style: StrokeStyle(lineWidth: 1.3 * s, lineCap: .round, lineJoin: .round))
            .frame(width: size, height: size)
    }
}

struct SlidersTabIcon: View {
    var size: CGFloat = 13
    var color: Color? = nil

    @Environment(\.colorScheme) private var colorScheme

    private static let linesPath: Path = {
        var lines = Path()
        for y in [4.5, 8.0, 11.5] {
            lines.move(to: CGPoint(x: 2.5, y: y))
            lines.addLine(to: CGPoint(x: 13.5, y: y))
        }
        return lines
    }()

    private static let knobsPath: Path = {
        var knobs = Path()
        for (cx, cy) in [(5.5, 4.5), (10.5, 8.0), (7.0, 11.5)] {
            knobs.addEllipse(in: CGRect(x: cx - 1.4, y: cy - 1.4, width: 2.8, height: 2.8))
        }
        return knobs
    }()

    var body: some View {
        let palette = ColdBrewTheme.palette(for: colorScheme)
        let resolvedColor = color ?? palette.textPrimary
        let s = size / 16.0

        ZStack {
            ScaledVectorPath(path: Self.linesPath)
                .stroke(resolvedColor, style: StrokeStyle(lineWidth: 1.25 * s, lineCap: .round))

            ScaledVectorPath(path: Self.knobsPath)
                .fill(palette.slidersKnobCenter)

            ScaledVectorPath(path: Self.knobsPath)
                .stroke(resolvedColor, style: StrokeStyle(lineWidth: 1.2 * s))
        }
        .frame(width: size, height: size)
    }
}

struct CurveTabIcon: View {
    var size: CGFloat = 13
    var color: Color? = nil

    @Environment(\.colorScheme) private var colorScheme

    private static let curvePath: Path = {
        var curve = Path()
        curve.move(to: CGPoint(x: 2.0, y: 12.5))
        curve.addCurve(to: CGPoint(x: 8.6, y: 7.0), control1: CGPoint(x: 5.2, y: 12.2), control2: CGPoint(x: 6.8, y: 9.2))
        curve.addCurve(to: CGPoint(x: 14.0, y: 3.5), control1: CGPoint(x: 10.2, y: 5.0), control2: CGPoint(x: 11.8, y: 3.8))
        return curve
    }()

    private static let dotPath = Path(ellipseIn: CGRect(x: 8.6 - 1.5, y: 7.0 - 1.5, width: 3.0, height: 3.0))

    var body: some View {
        let resolvedColor = color ?? ColdBrewTheme.palette(for: colorScheme).textSecondary
        let s = size / 16.0

        ZStack {
            ScaledVectorPath(path: Self.curvePath)
                .stroke(resolvedColor, style: StrokeStyle(lineWidth: 1.3 * s, lineCap: .round))

            ScaledVectorPath(path: Self.dotPath)
                .fill(resolvedColor)
        }
        .frame(width: size, height: size)
    }
}

struct MenuBarTabIcon: View {
    var size: CGFloat = 13
    var color: Color? = nil

    @Environment(\.colorScheme) private var colorScheme

    private static let framePath = Path(roundedRect: CGRect(x: 2, y: 3, width: 12, height: 10), cornerRadius: 2)

    private static let barPath: Path = {
        var bar = Path()
        bar.move(to: CGPoint(x: 2, y: 6))
        bar.addLine(to: CGPoint(x: 14, y: 6))
        return bar
    }()

    var body: some View {
        let resolvedColor = color ?? ColdBrewTheme.palette(for: colorScheme).textSecondary
        let s = size / 16.0

        ZStack {
            ScaledVectorPath(path: Self.framePath)
                .stroke(resolvedColor, style: StrokeStyle(lineWidth: 1.25 * s))

            ScaledVectorPath(path: Self.barPath)
                .stroke(resolvedColor, style: StrokeStyle(lineWidth: 1.2 * s))
        }
        .frame(width: size, height: size)
    }
}

struct DisplayIcon: View {
    var size: CGFloat = 14
    var color: Color? = nil

    @Environment(\.colorScheme) private var colorScheme

    private static let combinedPath: Path = {
        var path = Path(roundedRect: CGRect(x: 2, y: 3, width: 12, height: 8.5), cornerRadius: 1.6)
        path.move(to: CGPoint(x: 5.5, y: 13.5))
        path.addLine(to: CGPoint(x: 10.5, y: 13.5))
        return path
    }()

    var body: some View {
        let resolvedColor = color ?? ColdBrewTheme.palette(for: colorScheme).textSecondary
        let s = size / 16.0

        ScaledVectorPath(path: Self.combinedPath)
            .stroke(resolvedColor, style: StrokeStyle(lineWidth: 1.3 * s, lineCap: .round, lineJoin: .round))
            .frame(width: size, height: size)
    }
}

struct SensorRowIcon: View {
    let category: SensorCategory
    var size: CGFloat = 13
    var color: Color? = nil

    @Environment(\.colorScheme) private var colorScheme

    private static let cpuDiePath = Path(roundedRect: CGRect(x: 4, y: 4, width: 8, height: 8), cornerRadius: 1.4)
    private static let cpuPinsPath: Path = {
        var pins = Path()
        for offset in [6.2, 9.8] {
            pins.move(to: CGPoint(x: offset, y: 2))
            pins.addLine(to: CGPoint(x: offset, y: 4))
            pins.move(to: CGPoint(x: offset, y: 12))
            pins.addLine(to: CGPoint(x: offset, y: 14))
            pins.move(to: CGPoint(x: 2, y: offset))
            pins.addLine(to: CGPoint(x: 4, y: offset))
            pins.move(to: CGPoint(x: 12, y: offset))
            pins.addLine(to: CGPoint(x: 14, y: offset))
        }
        return pins
    }()

    private static let gpuCardPath = Path(roundedRect: CGRect(x: 2.5, y: 4.5, width: 11, height: 7), cornerRadius: 1.4)
    private static let gpuFanPath = Path(ellipseIn: CGRect(x: 6.2 - 1.5, y: 8 - 1.5, width: 3.0, height: 3.0))
    private static let gpuDotPath = Path(ellipseIn: CGRect(x: 10.4 - 1.1, y: 8 - 1.1, width: 2.2, height: 2.2))

    private static let powerBoltPath: Path = {
        var bolt = Path()
        bolt.move(to: CGPoint(x: 9.0, y: 2.0))
        bolt.addLine(to: CGPoint(x: 4.2, y: 8.8))
        bolt.addLine(to: CGPoint(x: 8.0, y: 8.8))
        bolt.addLine(to: CGPoint(x: 7.0, y: 14.0))
        bolt.addLine(to: CGPoint(x: 11.8, y: 7.2))
        bolt.addLine(to: CGPoint(x: 8.0, y: 7.2))
        bolt.closeSubpath()
        return bolt
    }()

    private static let diskBodyPath = Path(roundedRect: CGRect(x: 2.5, y: 4, width: 11, height: 8), cornerRadius: 1.4)
    private static let diskLabelPath: Path = {
        var label = Path()
        label.move(to: CGPoint(x: 5, y: 9.5))
        label.addLine(to: CGPoint(x: 8.5, y: 9.5))
        return label
    }()
    private static let diskLedPath = Path(ellipseIn: CGRect(x: 11 - 0.8, y: 9.5 - 0.8, width: 1.6, height: 1.6))

    private static let wirelessArcsPath: Path = {
        var arcs = Path()
        arcs.move(to: CGPoint(x: 1.8, y: 4.4))
        arcs.addCurve(to: CGPoint(x: 14.2, y: 4.4), control1: CGPoint(x: 5.2, y: 1.2), control2: CGPoint(x: 10.8, y: 1.2))
        arcs.move(to: CGPoint(x: 4.4, y: 7.1))
        arcs.addCurve(to: CGPoint(x: 11.6, y: 7.1), control1: CGPoint(x: 6.4, y: 5.3), control2: CGPoint(x: 9.6, y: 5.3))
        return arcs
    }()
    private static let wirelessDotPath = Path(ellipseIn: CGRect(x: 8 - 1.1, y: 9.8 - 1.1, width: 2.2, height: 2.2))

    var body: some View {
        let resolvedColor = color ?? ColdBrewTheme.palette(for: colorScheme).textSecondary
        let s = size / 16.0

        ZStack {
            switch category {
            case .cpu:
                ScaledVectorPath(path: Self.cpuDiePath)
                    .stroke(resolvedColor, style: StrokeStyle(lineWidth: 1.25 * s))
                ScaledVectorPath(path: Self.cpuPinsPath)
                    .stroke(resolvedColor, style: StrokeStyle(lineWidth: 1.2 * s, lineCap: .round))

            case .gpu:
                ScaledVectorPath(path: Self.gpuCardPath)
                    .stroke(resolvedColor, style: StrokeStyle(lineWidth: 1.25 * s))
                ScaledVectorPath(path: Self.gpuFanPath)
                    .stroke(resolvedColor, style: StrokeStyle(lineWidth: 1.15 * s))
                ScaledVectorPath(path: Self.gpuDotPath)
                    .fill(resolvedColor)

            case .power:
                ScaledVectorPath(path: Self.powerBoltPath)
                    .stroke(resolvedColor, style: StrokeStyle(lineWidth: 1.25 * s, lineCap: .round, lineJoin: .round))

            case .disk:
                ScaledVectorPath(path: Self.diskBodyPath)
                    .stroke(resolvedColor, style: StrokeStyle(lineWidth: 1.25 * s))
                ScaledVectorPath(path: Self.diskLabelPath)
                    .stroke(resolvedColor, style: StrokeStyle(lineWidth: 1.2 * s, lineCap: .round))
                ScaledVectorPath(path: Self.diskLedPath)
                    .fill(resolvedColor)

            case .wireless:
                WirelessArcShape(path: Self.wirelessArcsPath)
                    .stroke(resolvedColor, style: StrokeStyle(lineWidth: 1.25 * s, lineCap: .round))
                WirelessArcShape(path: Self.wirelessDotPath)
                    .fill(resolvedColor)

            case .airflow, .battery, .trackpad, .other:
                EmptyView()
            }
        }
        .frame(width: size, height: size)
    }
}

struct PreferencesGearIcon: View {
    var size: CGFloat = 13
    var color: Color? = nil

    @Environment(\.colorScheme) private var colorScheme

    private static let gearOuterPath: Path = {
        var gear = Path()
        gear.move(to: CGPoint(x: 6.7, y: 2.2))
        gear.addLine(to: CGPoint(x: 9.3, y: 2.2))
        gear.addLine(to: CGPoint(x: 9.7, y: 3.7))
        gear.addCurve(to: CGPoint(x: 10.9, y: 4.2), control1: CGPoint(x: 10.1, y: 3.8), control2: CGPoint(x: 10.5, y: 4.0))
        gear.addLine(to: CGPoint(x: 12.3, y: 3.5))
        gear.addLine(to: CGPoint(x: 14.1, y: 5.3))
        gear.addLine(to: CGPoint(x: 13.4, y: 6.7))
        gear.addCurve(to: CGPoint(x: 13.9, y: 7.9), control1: CGPoint(x: 13.6, y: 7.1), control2: CGPoint(x: 13.8, y: 7.5))
        gear.addLine(to: CGPoint(x: 15.4, y: 8.3))
        gear.addLine(to: CGPoint(x: 15.4, y: 10.9))
        gear.addLine(to: CGPoint(x: 13.9, y: 11.3))
        gear.addCurve(to: CGPoint(x: 13.4, y: 12.5), control1: CGPoint(x: 13.8, y: 11.7), control2: CGPoint(x: 13.6, y: 12.1))
        gear.addLine(to: CGPoint(x: 14.1, y: 13.9))
        gear.addLine(to: CGPoint(x: 12.3, y: 15.7))
        gear.addLine(to: CGPoint(x: 10.9, y: 15.0))
        gear.addCurve(to: CGPoint(x: 9.7, y: 15.5), control1: CGPoint(x: 10.5, y: 15.2), control2: CGPoint(x: 10.1, y: 15.4))
        gear.addLine(to: CGPoint(x: 9.3, y: 17.0))
        gear.addLine(to: CGPoint(x: 6.7, y: 17.0))
        gear.addLine(to: CGPoint(x: 6.3, y: 15.5))
        gear.addCurve(to: CGPoint(x: 5.1, y: 15.0), control1: CGPoint(x: 5.9, y: 15.4), control2: CGPoint(x: 5.5, y: 15.2))
        gear.addLine(to: CGPoint(x: 3.7, y: 15.7))
        gear.addLine(to: CGPoint(x: 1.9, y: 13.9))
        gear.addLine(to: CGPoint(x: 2.6, y: 12.5))
        gear.addCurve(to: CGPoint(x: 2.1, y: 11.3), control1: CGPoint(x: 2.4, y: 12.1), control2: CGPoint(x: 2.2, y: 11.7))
        gear.addLine(to: CGPoint(x: 0.6, y: 10.9))
        gear.addLine(to: CGPoint(x: 0.6, y: 8.3))
        gear.addLine(to: CGPoint(x: 2.1, y: 7.9))
        gear.addCurve(to: CGPoint(x: 2.6, y: 6.7), control1: CGPoint(x: 2.2, y: 7.5), control2: CGPoint(x: 2.4, y: 7.1))
        gear.addLine(to: CGPoint(x: 1.9, y: 5.3))
        gear.addLine(to: CGPoint(x: 3.7, y: 3.5))
        gear.addLine(to: CGPoint(x: 5.1, y: 4.2))
        gear.addCurve(to: CGPoint(x: 6.3, y: 3.7), control1: CGPoint(x: 5.5, y: 4.0), control2: CGPoint(x: 5.9, y: 3.8))
        gear.closeSubpath()
        return gear.applying(CGAffineTransform(translationX: 0, y: -1.6))
    }()

    private static let gearInnerPath = Path(ellipseIn: CGRect(x: 6, y: 6, width: 4, height: 4))

    var body: some View {
        let resolvedColor = color ?? ColdBrewTheme.palette(for: colorScheme).textSecondary
        let s = size / 16.0

        ZStack {
            ScaledVectorPath(path: Self.gearOuterPath)
                .stroke(resolvedColor, style: StrokeStyle(lineWidth: 1.25 * s, lineJoin: .round))

            ScaledVectorPath(path: Self.gearInnerPath)
                .stroke(resolvedColor, style: StrokeStyle(lineWidth: 1.25 * s))
        }
        .frame(width: size, height: size)
    }
}
