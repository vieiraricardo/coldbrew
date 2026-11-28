import SwiftUI

struct ColdBrewSwirlIcon: View {
    var size: CGFloat = 16
    var uniformBlades: Bool = false
    var primaryColor: Color? = nil
    var bladeColor: Color? = nil
    var secondaryBladeColor: Color? = nil

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ColdBrewTheme.palette(for: colorScheme)
        let resolvedPrimary = primaryColor ?? palette.swirlPrimary
        let resolvedBlade = bladeColor ?? palette.swirlBlade
        let resolvedSecondaryBlade = secondaryBladeColor ?? palette.swirlSecondaryBlade

        Canvas { context, canvasSize in
            let s = min(canvasSize.width, canvasSize.height) / 16.0
            let scale = CGAffineTransform(scaleX: s, y: s)

            let dotRect = CGRect(x: 8 - 1.8, y: 8 - 1.8, width: 3.6, height: 3.6).applying(scale)
            context.fill(Path(ellipseIn: dotRect), with: .color(resolvedPrimary))

            let strokeWidth = (uniformBlades ? 1.35 : 1.4) * s
            let style = StrokeStyle(lineWidth: strokeWidth, lineCap: .round, lineJoin: .round)

            var blade1 = Path()
            if uniformBlades {
                blade1.move(to: CGPoint(x: 8, y: 2.2))
                blade1.addCurve(to: CGPoint(x: 10.2, y: 4.9), control1: CGPoint(x: 9.6, y: 2.2), control2: CGPoint(x: 10.6, y: 3.4))
                blade1.addCurve(to: CGPoint(x: 8.4, y: 6.5), control1: CGPoint(x: 9.9, y: 5.9), control2: CGPoint(x: 9.0, y: 6.3))
            } else {
                blade1.move(to: CGPoint(x: 8, y: 2))
                blade1.addCurve(to: CGPoint(x: 10.5, y: 5), control1: CGPoint(x: 9.8, y: 2), control2: CGPoint(x: 11.0, y: 3.3))
                blade1.addCurve(to: CGPoint(x: 8.4, y: 6.7), control1: CGPoint(x: 10.1, y: 6.1), control2: CGPoint(x: 9.1, y: 6.5))
            }
            context.stroke(blade1.applying(scale), with: .color(resolvedBlade), style: style)

            var blade2 = Path()
            if uniformBlades {
                blade2.move(to: CGPoint(x: 13, y: 10.9))
                blade2.addCurve(to: CGPoint(x: 9.5, y: 11.5), control1: CGPoint(x: 12.2, y: 12.3), control2: CGPoint(x: 10.7, y: 12.6))
                blade2.addCurve(to: CGPoint(x: 9.0, y: 9.2), control1: CGPoint(x: 8.8, y: 10.8), control2: CGPoint(x: 8.9, y: 9.8))
            } else {
                blade2.move(to: CGPoint(x: 13.2, y: 11))
                blade2.addCurve(to: CGPoint(x: 9.4, y: 11.7), control1: CGPoint(x: 12.3, y: 12.6), control2: CGPoint(x: 10.6, y: 12.9))
                blade2.addCurve(to: CGPoint(x: 8.9, y: 9.2), control1: CGPoint(x: 8.6, y: 10.9), control2: CGPoint(x: 8.7, y: 9.9))
            }
            context.stroke(
                blade2.applying(scale),
                with: .color(uniformBlades ? resolvedBlade : resolvedSecondaryBlade),
                style: style
            )

            var blade3 = Path()
            if uniformBlades {
                blade3.move(to: CGPoint(x: 3, y: 10.9))
                blade3.addCurve(to: CGPoint(x: 4.2, y: 7.5), control1: CGPoint(x: 2.2, y: 9.5), control2: CGPoint(x: 2.7, y: 8.0))
                blade3.addCurve(to: CGPoint(x: 6.5, y: 8.2), control1: CGPoint(x: 5.1, y: 7.2), control2: CGPoint(x: 6.0, y: 7.8))
            } else {
                blade3.move(to: CGPoint(x: 2.8, y: 11))
                blade3.addCurve(to: CGPoint(x: 4.1, y: 7.3), control1: CGPoint(x: 1.9, y: 9.4), control2: CGPoint(x: 2.5, y: 7.8))
                blade3.addCurve(to: CGPoint(x: 6.5, y: 8.1), control1: CGPoint(x: 5.1, y: 7.0), control2: CGPoint(x: 6.0, y: 7.7))
            }
            context.stroke(blade3.applying(scale), with: .color(resolvedBlade), style: style)
        }
        .frame(width: size, height: size)
    }
}

struct CheckCircleIcon: View {
    var size: CGFloat = 12
    var color: Color? = nil

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let resolvedColor = color ?? ColdBrewTheme.palette(for: colorScheme).accentCool

        Canvas { context, canvasSize in
            let s = min(canvasSize.width, canvasSize.height) / 16.0
            let scale = CGAffineTransform(scaleX: s, y: s)
            let style = StrokeStyle(lineWidth: 1.3 * s, lineCap: .round, lineJoin: .round)

            let circle = Path(ellipseIn: CGRect(x: 2.5, y: 2.5, width: 11, height: 11)).applying(scale)
            context.stroke(circle, with: .color(resolvedColor), style: style)

            var check = Path()
            check.move(to: CGPoint(x: 5.5, y: 8.2))
            check.addLine(to: CGPoint(x: 7.2, y: 9.9))
            check.addLine(to: CGPoint(x: 10.8, y: 6.2))
            context.stroke(check.applying(scale), with: .color(resolvedColor), style: style)
        }
        .frame(width: size, height: size)
    }
}

struct CheckmarkIcon: View {
    var size: CGFloat = 10
    var color: Color? = nil

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let resolvedColor = color ?? ColdBrewTheme.palette(for: colorScheme).textPrimary

        Canvas { context, canvasSize in
            let s = min(canvasSize.width, canvasSize.height) / 12.0
            let scale = CGAffineTransform(scaleX: s, y: s)
            var p = Path()
            p.move(to: CGPoint(x: 2.2, y: 6.2))
            p.addLine(to: CGPoint(x: 4.8, y: 8.8))
            p.addLine(to: CGPoint(x: 9.8, y: 3.4))
            context.stroke(
                p.applying(scale),
                with: .color(resolvedColor),
                style: StrokeStyle(lineWidth: 1.5 * s, lineCap: .round, lineJoin: .round)
            )
        }
        .frame(width: size, height: size)
    }
}

struct ChevronLeftIcon: View {
    var size: CGFloat = 12
    var color: Color? = nil

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let resolvedColor = color ?? ColdBrewTheme.palette(for: colorScheme).textPrimary

        Canvas { context, canvasSize in
            let s = min(canvasSize.width, canvasSize.height) / 12.0
            let scale = CGAffineTransform(scaleX: s, y: s)
            var p = Path()
            p.move(to: CGPoint(x: 7.5, y: 2.5))
            p.addLine(to: CGPoint(x: 4.0, y: 6.0))
            p.addLine(to: CGPoint(x: 7.5, y: 9.5))
            context.stroke(
                p.applying(scale),
                with: .color(resolvedColor),
                style: StrokeStyle(lineWidth: 1.4 * s, lineCap: .round, lineJoin: .round)
            )
        }
        .frame(width: size, height: size)
    }
}

struct ChevronRightIcon: View {
    var size: CGFloat = 10
    var color: Color? = nil

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let resolvedColor = color ?? ColdBrewTheme.palette(for: colorScheme).textSecondary

        Canvas { context, canvasSize in
            let s = min(canvasSize.width, canvasSize.height) / 12.0
            let scale = CGAffineTransform(scaleX: s, y: s)
            var p = Path()
            p.move(to: CGPoint(x: 4.5, y: 2.5))
            p.addLine(to: CGPoint(x: 8.0, y: 6.0))
            p.addLine(to: CGPoint(x: 4.5, y: 9.5))
            context.stroke(
                p.applying(scale),
                with: .color(resolvedColor),
                style: StrokeStyle(lineWidth: 1.35 * s, lineCap: .round, lineJoin: .round)
            )
        }
        .frame(width: size, height: size)
    }
}

struct CoffeeCupIcon: View {
    var isActive: Bool
    var size: CGFloat = 15
    var showSteam: Bool = true
    var overrideColor: Color? = nil

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ColdBrewTheme.palette(for: colorScheme)
        let cupColor = overrideColor ?? (isActive ? palette.textPrimary : palette.textSecondary)
        let steamColor = isActive ? palette.accentBrew : palette.textMuted

        Canvas { context, canvasSize in
            let s = min(canvasSize.width, canvasSize.height) / 16.0
            let scale = CGAffineTransform(scaleX: s, y: s)

            var cup = Path()
            cup.move(to: CGPoint(x: 3, y: 6.5))
            cup.addLine(to: CGPoint(x: 11, y: 6.5))
            cup.addLine(to: CGPoint(x: 11, y: 10.5))
            cup.addCurve(to: CGPoint(x: 8, y: 13.5), control1: CGPoint(x: 11, y: 12.2), control2: CGPoint(x: 9.7, y: 13.5))
            cup.addLine(to: CGPoint(x: 6, y: 13.5))
            cup.addCurve(to: CGPoint(x: 3, y: 10.5), control1: CGPoint(x: 4.3, y: 13.5), control2: CGPoint(x: 3, y: 12.2))
            cup.closeSubpath()
            context.stroke(
                cup.applying(scale),
                with: .color(cupColor),
                style: StrokeStyle(lineWidth: 1.35 * s, lineCap: .round, lineJoin: .round)
            )

            var handle = Path()
            handle.move(to: CGPoint(x: 11, y: 7.5))
            handle.addLine(to: CGPoint(x: 12.2, y: 7.5))
            handle.addCurve(to: CGPoint(x: 13.6, y: 8.9), control1: CGPoint(x: 13.0, y: 7.5), control2: CGPoint(x: 13.6, y: 8.1))
            handle.addCurve(to: CGPoint(x: 12.2, y: 10.3), control1: CGPoint(x: 13.6, y: 9.7), control2: CGPoint(x: 13.0, y: 10.3))
            handle.addLine(to: CGPoint(x: 11, y: 10.3))
            context.stroke(
                handle.applying(scale),
                with: .color(cupColor),
                style: StrokeStyle(lineWidth: 1.35 * s, lineCap: .round)
            )

            if showSteam {
                var steam1 = Path()
                steam1.move(to: CGPoint(x: 5.5, y: 2.5))
                steam1.addCurve(to: CGPoint(x: 6.2, y: 4.5), control1: CGPoint(x: 5.5, y: 3.4), control2: CGPoint(x: 6.2, y: 3.7))
                context.stroke(steam1.applying(scale), with: .color(steamColor), style: StrokeStyle(lineWidth: 1.25 * s, lineCap: .round))

                var steam2 = Path()
                steam2.move(to: CGPoint(x: 8.5, y: 2.5))
                steam2.addCurve(to: CGPoint(x: 9.2, y: 4.5), control1: CGPoint(x: 8.5, y: 3.4), control2: CGPoint(x: 9.2, y: 3.7))
                context.stroke(steam2.applying(scale), with: .color(steamColor), style: StrokeStyle(lineWidth: 1.25 * s, lineCap: .round))
            }
        }
        .frame(width: size, height: size)
    }
}

struct ChevronDownIcon: View {
    var size: CGFloat = 10
    var color: Color? = nil

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let resolvedColor = color ?? ColdBrewTheme.palette(for: colorScheme).textSecondary

        Canvas { context, canvasSize in
            let s = min(canvasSize.width, canvasSize.height) / 12.0
            let scale = CGAffineTransform(scaleX: s, y: s)
            var p = Path()
            p.move(to: CGPoint(x: 3.0, y: 4.5))
            p.addLine(to: CGPoint(x: 6.0, y: 7.5))
            p.addLine(to: CGPoint(x: 9.0, y: 4.5))
            context.stroke(
                p.applying(scale),
                with: .color(resolvedColor),
                style: StrokeStyle(lineWidth: 1.3 * s, lineCap: .round, lineJoin: .round)
            )
        }
        .frame(width: size, height: size)
    }
}

struct SlidersTabIcon: View {
    var size: CGFloat = 13
    var color: Color? = nil

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ColdBrewTheme.palette(for: colorScheme)
        let resolvedColor = color ?? palette.textPrimary

        Canvas { context, canvasSize in
            let s = min(canvasSize.width, canvasSize.height) / 16.0
            let scale = CGAffineTransform(scaleX: s, y: s)
            var lines = Path()
            for y in [4.5, 8.0, 11.5] {
                lines.move(to: CGPoint(x: 2.5, y: y))
                lines.addLine(to: CGPoint(x: 13.5, y: y))
            }
            context.stroke(
                lines.applying(scale),
                with: .color(resolvedColor),
                style: StrokeStyle(lineWidth: 1.25 * s, lineCap: .round)
            )

            for (cx, cy) in [(5.5, 4.5), (10.5, 8.0), (7.0, 11.5)] {
                let circle = Path(ellipseIn: CGRect(x: cx - 1.4, y: cy - 1.4, width: 2.8, height: 2.8)).applying(scale)
                context.fill(circle, with: .color(palette.slidersKnobCenter))
                context.stroke(circle, with: .color(resolvedColor), style: StrokeStyle(lineWidth: 1.2 * s))
            }
        }
        .frame(width: size, height: size)
    }
}

struct CurveTabIcon: View {
    var size: CGFloat = 13
    var color: Color? = nil

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let resolvedColor = color ?? ColdBrewTheme.palette(for: colorScheme).textSecondary

        Canvas { context, canvasSize in
            let s = min(canvasSize.width, canvasSize.height) / 16.0
            let scale = CGAffineTransform(scaleX: s, y: s)
            var curve = Path()
            curve.move(to: CGPoint(x: 2.0, y: 12.5))
            curve.addCurve(to: CGPoint(x: 8.6, y: 7.0), control1: CGPoint(x: 5.2, y: 12.2), control2: CGPoint(x: 6.8, y: 9.2))
            curve.addCurve(to: CGPoint(x: 14.0, y: 3.5), control1: CGPoint(x: 10.2, y: 5.0), control2: CGPoint(x: 11.8, y: 3.8))
            context.stroke(
                curve.applying(scale),
                with: .color(resolvedColor),
                style: StrokeStyle(lineWidth: 1.3 * s, lineCap: .round)
            )
            let dot = Path(ellipseIn: CGRect(x: 8.6 - 1.5, y: 7.0 - 1.5, width: 3.0, height: 3.0)).applying(scale)
            context.fill(dot, with: .color(resolvedColor))
        }
        .frame(width: size, height: size)
    }
}

struct MenuBarTabIcon: View {
    var size: CGFloat = 13
    var color: Color? = nil

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let resolvedColor = color ?? ColdBrewTheme.palette(for: colorScheme).textSecondary

        Canvas { context, canvasSize in
            let s = min(canvasSize.width, canvasSize.height) / 16.0
            let scale = CGAffineTransform(scaleX: s, y: s)
            let frame = Path(roundedRect: CGRect(x: 2, y: 3, width: 12, height: 10), cornerRadius: 2).applying(scale)
            context.stroke(frame, with: .color(resolvedColor), style: StrokeStyle(lineWidth: 1.25 * s))

            var bar = Path()
            bar.move(to: CGPoint(x: 2, y: 6))
            bar.addLine(to: CGPoint(x: 14, y: 6))
            context.stroke(bar.applying(scale), with: .color(resolvedColor), style: StrokeStyle(lineWidth: 1.2 * s))
        }
        .frame(width: size, height: size)
    }
}

struct DisplayIcon: View {
    var size: CGFloat = 14
    var color: Color? = nil

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let resolvedColor = color ?? ColdBrewTheme.palette(for: colorScheme).textSecondary

        Canvas { context, canvasSize in
            let s = min(canvasSize.width, canvasSize.height) / 16.0
            let scale = CGAffineTransform(scaleX: s, y: s)
            let style = StrokeStyle(lineWidth: 1.3 * s, lineCap: .round, lineJoin: .round)

            let screen = Path(roundedRect: CGRect(x: 2, y: 3, width: 12, height: 8.5), cornerRadius: 1.6).applying(scale)
            context.stroke(screen, with: .color(resolvedColor), style: style)

            var stand = Path()
            stand.move(to: CGPoint(x: 5.5, y: 13.5))
            stand.addLine(to: CGPoint(x: 10.5, y: 13.5))
            context.stroke(stand.applying(scale), with: .color(resolvedColor), style: style)
        }
        .frame(width: size, height: size)
    }
}

struct SensorRowIcon: View {
    let category: SensorCategory
    var size: CGFloat = 13
    var color: Color? = nil

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let resolvedColor = color ?? ColdBrewTheme.palette(for: colorScheme).textSecondary

        Canvas { context, canvasSize in
            let s = min(canvasSize.width, canvasSize.height) / 16.0
            let scale = CGAffineTransform(scaleX: s, y: s)

            switch category {
            case .cpu:
                let die = Path(roundedRect: CGRect(x: 4, y: 4, width: 8, height: 8), cornerRadius: 1.4).applying(scale)
                context.stroke(die, with: .color(resolvedColor), style: StrokeStyle(lineWidth: 1.25 * s))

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
                context.stroke(pins.applying(scale), with: .color(resolvedColor), style: StrokeStyle(lineWidth: 1.2 * s, lineCap: .round))

            case .gpu:
                let card = Path(roundedRect: CGRect(x: 2.5, y: 4.5, width: 11, height: 7), cornerRadius: 1.4).applying(scale)
                context.stroke(card, with: .color(resolvedColor), style: StrokeStyle(lineWidth: 1.25 * s))

                let fan = Path(ellipseIn: CGRect(x: 6.2 - 1.5, y: 8 - 1.5, width: 3.0, height: 3.0)).applying(scale)
                context.stroke(fan, with: .color(resolvedColor), style: StrokeStyle(lineWidth: 1.15 * s))

                let dot = Path(ellipseIn: CGRect(x: 10.4 - 1.1, y: 8 - 1.1, width: 2.2, height: 2.2)).applying(scale)
                context.fill(dot, with: .color(resolvedColor))

            case .power:
                var bolt = Path()
                bolt.move(to: CGPoint(x: 9.0, y: 2.0))
                bolt.addLine(to: CGPoint(x: 4.2, y: 8.8))
                bolt.addLine(to: CGPoint(x: 8.0, y: 8.8))
                bolt.addLine(to: CGPoint(x: 7.0, y: 14.0))
                bolt.addLine(to: CGPoint(x: 11.8, y: 7.2))
                bolt.addLine(to: CGPoint(x: 8.0, y: 7.2))
                bolt.closeSubpath()
                context.stroke(
                    bolt.applying(scale),
                    with: .color(resolvedColor),
                    style: StrokeStyle(lineWidth: 1.25 * s, lineCap: .round, lineJoin: .round)
                )

            case .disk:
                let ssd = Path(roundedRect: CGRect(x: 2.5, y: 4, width: 11, height: 8), cornerRadius: 1.4).applying(scale)
                context.stroke(ssd, with: .color(resolvedColor), style: StrokeStyle(lineWidth: 1.25 * s))

                var label = Path()
                label.move(to: CGPoint(x: 5, y: 9.5))
                label.addLine(to: CGPoint(x: 8.5, y: 9.5))
                context.stroke(label.applying(scale), with: .color(resolvedColor), style: StrokeStyle(lineWidth: 1.2 * s, lineCap: .round))

                let led = Path(ellipseIn: CGRect(x: 11 - 0.8, y: 9.5 - 0.8, width: 1.6, height: 1.6)).applying(scale)
                context.fill(led, with: .color(resolvedColor))

            case .wireless:
                let sx = canvasSize.width / 16.0
                let sy = (canvasSize.height * (11.0 / 13.0)) / 12.0
                let yPad = (canvasSize.height - (12.0 * sy)) / 2.0
                let transform = CGAffineTransform(scaleX: sx, y: sy).translatedBy(x: 0, y: yPad / max(sy, 0.01))
                let wifiStyle = StrokeStyle(lineWidth: 1.25 * sx, lineCap: .round)

                var outerArc = Path()
                outerArc.move(to: CGPoint(x: 1.8, y: 4.4))
                outerArc.addCurve(to: CGPoint(x: 14.2, y: 4.4), control1: CGPoint(x: 5.2, y: 1.2), control2: CGPoint(x: 10.8, y: 1.2))
                context.stroke(outerArc.applying(transform), with: .color(resolvedColor), style: wifiStyle)

                var innerArc = Path()
                innerArc.move(to: CGPoint(x: 4.4, y: 7.1))
                innerArc.addCurve(to: CGPoint(x: 11.6, y: 7.1), control1: CGPoint(x: 6.4, y: 5.3), control2: CGPoint(x: 9.6, y: 5.3))
                context.stroke(innerArc.applying(transform), with: .color(resolvedColor), style: wifiStyle)

                let dot = Path(ellipseIn: CGRect(x: 8 - 1.1, y: 9.8 - 1.1, width: 2.2, height: 2.2)).applying(transform)
                context.fill(dot, with: .color(resolvedColor))

            case .airflow, .battery, .trackpad, .other:
                break
            }
        }
        .frame(width: size, height: size)
    }
}

struct PreferencesGearIcon: View {
    var size: CGFloat = 13
    var color: Color? = nil

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let resolvedColor = color ?? ColdBrewTheme.palette(for: colorScheme).textSecondary

        Canvas { context, canvasSize in
            let s = min(canvasSize.width, canvasSize.height) / 16.0
            let translateAndScale = CGAffineTransform(translationX: 0, y: -1.6).concatenating(CGAffineTransform(scaleX: s, y: s))
            let scale = CGAffineTransform(scaleX: s, y: s)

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

            context.stroke(
                gear.applying(translateAndScale),
                with: .color(resolvedColor),
                style: StrokeStyle(lineWidth: 1.25 * s, lineJoin: .round)
            )

            let inner = Path(ellipseIn: CGRect(x: 6, y: 6, width: 4, height: 4)).applying(scale)
            context.stroke(inner, with: .color(resolvedColor), style: StrokeStyle(lineWidth: 1.25 * s))
        }
        .frame(width: size, height: size)
    }
}
