import SwiftUI

struct SmartCurveChartView: View {
    let cpuTemperatureC: Double
    let profile: SmartCurveProfile
    let deltaRPM: Double
    var unit: TemperatureUnit = .celsius

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ColdBrewTheme.palette(for: colorScheme)
        let params = SmartFanCurve.curveParameters(for: profile)
        let quantizedTempC = (cpuTemperatureC * 2).rounded() / 2

        VStack(spacing: 4) {
            ZStack {
                SmartCurveStaticLayer(
                    startTemperatureC: params.start,
                    smoothWeight: params.smoothWeight,
                    powerExponent: params.powerExponent,
                    palette: palette
                )
                .animation(.spring(response: 0.34, dampingFraction: 0.86), value: profile)

                SmartCurveOperatingPointLayer(
                    cpuTemperatureC: quantizedTempC,
                    startTemperatureC: params.start,
                    smoothWeight: params.smoothWeight,
                    powerExponent: params.powerExponent,
                    palette: palette
                )
            }
            .frame(height: 88)

            HStack {
                Text(ColdBrewFormatter.temperatureWithDegree(40, unit: unit))
                    .font(ColdBrewFont.mono(10))
                    .foregroundStyle(palette.textMonoMuted)
                Spacer()
                Text(ColdBrewFormatter.temperatureWithDegree(55, unit: unit))
                    .font(ColdBrewFont.mono(10))
                    .foregroundStyle(palette.textMonoMuted)
                Spacer()
                Text(operatingPointCaption)
                    .font(ColdBrewFont.mono(10, weight: .semibold))
                    .foregroundStyle(palette.textPrimary)
                Spacer()
                Text(ColdBrewFormatter.temperatureWithDegree(95, unit: unit))
                    .font(ColdBrewFont.mono(10))
                    .foregroundStyle(palette.textMonoMuted)
            }
        }
    }

    private var operatingPointCaption: String {
        let tempText = ColdBrewFormatter.temperatureWithDegree(cpuTemperatureC, unit: unit)
        let deltaRounded = (deltaRPM / 100.0).rounded() * 100.0
        if deltaRounded >= 100 {
            return "\(tempText) · +\(ColdBrewFormatter.rpmCompact(deltaRounded)) RPM"
        }
        return L10n.fmt("chart.operating_point.base", tempText)
    }
}

private struct SmartCurveGeometry {
    let width: CGFloat
    let height: CGFloat
    let padX: CGFloat
    let topY: CGFloat
    let midY: CGFloat
    let gridTopY: CGFloat
    let bottomY: CGFloat
    let usableWidth: CGFloat
    let usableHeight: CGFloat

    init(size: CGSize) {
        width = size.width
        height = size.height
        padX = 8 * (width / 300.0)
        topY = 10 * (height / 88.0)
        midY = 44 * (height / 88.0)
        gridTopY = 14 * (height / 88.0)
        bottomY = 74 * (height / 88.0)
        usableWidth = max(width - padX * 2, 1)
        usableHeight = max(bottomY - topY, 1)
    }

    func xForTemp(_ temp: Double) -> CGFloat {
        let norm = min(max((temp - SmartFanCurve.minScaleTempC) / (SmartFanCurve.maxScaleTempC - SmartFanCurve.minScaleTempC), 0), 1)
        return padX + CGFloat(norm) * usableWidth
    }

    func yForFraction(_ fraction: Double) -> CGFloat {
        let clamped = min(max(fraction, 0), 1)
        return bottomY - CGFloat(clamped) * usableHeight
    }
}

private struct SmartCurveStaticLayer: View, Animatable {
    var startTemperatureC: Double
    var smoothWeight: Double
    var powerExponent: Double
    let palette: ColdBrewPalette

    var animatableData: AnimatablePair<Double, AnimatablePair<Double, Double>> {
        get {
            AnimatablePair(startTemperatureC, AnimatablePair(smoothWeight, powerExponent))
        }
        set {
            startTemperatureC = newValue.first
            smoothWeight = newValue.second.first
            powerExponent = newValue.second.second
        }
    }

    var body: some View {
        Canvas { context, size in
            let geometry = SmartCurveGeometry(size: size)

            for (y, gridColor) in [(geometry.gridTopY, palette.curveGridLine), (geometry.midY, palette.curveGridLine), (geometry.bottomY, palette.curveGridBase)] {
                var line = Path()
                line.move(to: CGPoint(x: 0, y: y))
                line.addLine(to: CGPoint(x: geometry.width, y: y))
                context.stroke(line, with: .color(gridColor), lineWidth: 1)
            }

            let sampleCount = 48
            var baselinePath = Path()
            var proactivePath = Path()
            var areaPath = Path()

            for step in 0...sampleCount {
                let t = Double(step) / Double(sampleCount)
                let temp = SmartFanCurve.minScaleTempC + t * (SmartFanCurve.maxScaleTempC - SmartFanCurve.minScaleTempC)
                let x = geometry.xForTemp(temp)
                let baseY = geometry.yForFraction(SmartFanCurve.macOSBaselineFraction(temperatureC: temp))
                let smartFraction = SmartFanCurve.proactiveFraction(
                    temperatureC: temp,
                    startTemperatureC: startTemperatureC,
                    smoothWeight: smoothWeight,
                    powerExponent: powerExponent
                )
                let smartY = geometry.yForFraction(smartFraction)

                if step == 0 {
                    baselinePath.move(to: CGPoint(x: x, y: baseY))
                    proactivePath.move(to: CGPoint(x: x, y: smartY))
                    areaPath.move(to: CGPoint(x: x, y: geometry.bottomY))
                    areaPath.addLine(to: CGPoint(x: x, y: smartY))
                } else {
                    baselinePath.addLine(to: CGPoint(x: x, y: baseY))
                    proactivePath.addLine(to: CGPoint(x: x, y: smartY))
                    areaPath.addLine(to: CGPoint(x: x, y: smartY))
                }
            }
            areaPath.addLine(to: CGPoint(x: geometry.xForTemp(SmartFanCurve.maxScaleTempC), y: geometry.bottomY))
            areaPath.closeSubpath()

            context.stroke(
                baselinePath,
                with: .color(palette.curveBaseline),
                style: StrokeStyle(lineWidth: 1.4, lineCap: .round, dash: [4, 4])
            )

            let gradient = Gradient(stops: [
                .init(color: palette.curveAreaTop, location: 0),
                .init(color: palette.curveAreaTop.opacity(0.0), location: 1)
            ])
            context.fill(
                areaPath,
                with: .linearGradient(
                    gradient,
                    startPoint: CGPoint(x: 0, y: 0),
                    endPoint: CGPoint(x: 0, y: geometry.height)
                )
            )

            context.stroke(
                proactivePath,
                with: .color(palette.accentCurve),
                style: StrokeStyle(lineWidth: 2.0, lineCap: .round, lineJoin: .round)
            )
        }
    }
}

private struct SmartCurveOperatingPointLayer: View {
    let cpuTemperatureC: Double
    let startTemperatureC: Double
    let smoothWeight: Double
    let powerExponent: Double
    let palette: ColdBrewPalette

    var body: some View {
        Canvas { context, size in
            let geometry = SmartCurveGeometry(size: size)
            let activeTemp = min(max(cpuTemperatureC, SmartFanCurve.minScaleTempC), SmartFanCurve.maxScaleTempC)
            let activeX = geometry.xForTemp(activeTemp)
            let activeBaseY = geometry.yForFraction(SmartFanCurve.macOSBaselineFraction(temperatureC: activeTemp))
            let activeSmartY = geometry.yForFraction(
                SmartFanCurve.proactiveFraction(
                    temperatureC: activeTemp,
                    startTemperatureC: startTemperatureC,
                    smoothWeight: smoothWeight,
                    powerExponent: powerExponent
                )
            )

            if abs(activeBaseY - activeSmartY) > 4 {
                var deltaLine = Path()
                deltaLine.move(to: CGPoint(x: activeX, y: activeSmartY + 4))
                deltaLine.addLine(to: CGPoint(x: activeX, y: activeBaseY - 2))
                context.stroke(
                    deltaLine,
                    with: .color(palette.curveDeltaLine),
                    style: StrokeStyle(lineWidth: 1.2, dash: [2, 3])
                )
            }

            let baseDot = Path(ellipseIn: CGRect(x: activeX - 2.6, y: activeBaseY - 2.6, width: 5.2, height: 5.2))
            context.fill(baseDot, with: .color(palette.curveBaseline))

            let halo = Path(ellipseIn: CGRect(x: activeX - 7.5, y: activeSmartY - 7.5, width: 15, height: 15))
            context.fill(halo, with: .color(palette.curveActiveHalo))

            let activeDot = Path(ellipseIn: CGRect(x: activeX - 3.8, y: activeSmartY - 3.8, width: 7.6, height: 7.6))
            context.fill(activeDot, with: .color(palette.curveActiveDotFill))
            context.stroke(activeDot, with: .color(palette.curveActiveDotStroke), lineWidth: 1.5)
        }
    }
}
