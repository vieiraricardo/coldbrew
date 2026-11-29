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

        VStack(spacing: 4) {
            SmartCurveCanvas(
                cpuTemperatureC: cpuTemperatureC,
                startTemperatureC: params.start,
                smoothWeight: params.smoothWeight,
                powerExponent: params.powerExponent,
                palette: palette
            )
            .frame(height: 88)
            .animation(.spring(response: 0.34, dampingFraction: 0.86), value: profile)
            .animation(.easeOut(duration: 0.30), value: cpuTemperatureC)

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
                    .contentTransition(.numericText())
                    .animation(.easeOut(duration: 0.22), value: operatingPointCaption)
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

private struct SmartCurveCanvas: View, Animatable {
    var cpuTemperatureC: Double
    var startTemperatureC: Double
    var smoothWeight: Double
    var powerExponent: Double
    let palette: ColdBrewPalette

    var animatableData: AnimatablePair<AnimatablePair<Double, Double>, AnimatablePair<Double, Double>> {
        get {
            AnimatablePair(
                AnimatablePair(cpuTemperatureC, startTemperatureC),
                AnimatablePair(smoothWeight, powerExponent)
            )
        }
        set {
            cpuTemperatureC = newValue.first.first
            startTemperatureC = newValue.first.second
            smoothWeight = newValue.second.first
            powerExponent = newValue.second.second
        }
    }

    var body: some View {
        Canvas { context, size in
            let width = size.width
            let height = size.height
            let padX: CGFloat = 8 * (width / 300.0)
            let topY: CGFloat = 10 * (height / 88.0)
            let midY: CGFloat = 44 * (height / 88.0)
            let gridTopY: CGFloat = 14 * (height / 88.0)
            let bottomY: CGFloat = 74 * (height / 88.0)
            let usableWidth = max(width - padX * 2, 1)
            let usableHeight = max(bottomY - topY, 1)

            func xForTemp(_ temp: Double) -> CGFloat {
                let norm = min(max((temp - SmartFanCurve.minScaleTempC) / (SmartFanCurve.maxScaleTempC - SmartFanCurve.minScaleTempC), 0), 1)
                return padX + CGFloat(norm) * usableWidth
            }

            func yForFraction(_ fraction: Double) -> CGFloat {
                let clamped = min(max(fraction, 0), 1)
                return bottomY - CGFloat(clamped) * usableHeight
            }

            for (y, gridColor) in [(gridTopY, palette.curveGridLine), (midY, palette.curveGridLine), (bottomY, palette.curveGridBase)] {
                var line = Path()
                line.move(to: CGPoint(x: 0, y: y))
                line.addLine(to: CGPoint(x: width, y: y))
                context.stroke(line, with: .color(gridColor), lineWidth: 1)
            }

            let sampleCount = 48
            var baselinePath = Path()
            var proactivePath = Path()
            var areaPath = Path()

            for step in 0...sampleCount {
                let t = Double(step) / Double(sampleCount)
                let temp = SmartFanCurve.minScaleTempC + t * (SmartFanCurve.maxScaleTempC - SmartFanCurve.minScaleTempC)
                let x = xForTemp(temp)
                let baseY = yForFraction(SmartFanCurve.macOSBaselineFraction(temperatureC: temp))
                let smartFraction = SmartFanCurve.proactiveFraction(
                    temperatureC: temp,
                    startTemperatureC: startTemperatureC,
                    smoothWeight: smoothWeight,
                    powerExponent: powerExponent
                )
                let smartY = yForFraction(smartFraction)

                if step == 0 {
                    baselinePath.move(to: CGPoint(x: x, y: baseY))
                    proactivePath.move(to: CGPoint(x: x, y: smartY))
                    areaPath.move(to: CGPoint(x: x, y: bottomY))
                    areaPath.addLine(to: CGPoint(x: x, y: smartY))
                } else {
                    baselinePath.addLine(to: CGPoint(x: x, y: baseY))
                    proactivePath.addLine(to: CGPoint(x: x, y: smartY))
                    areaPath.addLine(to: CGPoint(x: x, y: smartY))
                }
            }
            areaPath.addLine(to: CGPoint(x: xForTemp(SmartFanCurve.maxScaleTempC), y: bottomY))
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
                    endPoint: CGPoint(x: 0, y: height)
                )
            )

            context.stroke(
                proactivePath,
                with: .color(palette.accentCurve),
                style: StrokeStyle(lineWidth: 2.0, lineCap: .round, lineJoin: .round)
            )

            let activeTemp = min(max(cpuTemperatureC, SmartFanCurve.minScaleTempC), SmartFanCurve.maxScaleTempC)
            let activeX = xForTemp(activeTemp)
            let activeBaseY = yForFraction(SmartFanCurve.macOSBaselineFraction(temperatureC: activeTemp))
            let activeSmartY = yForFraction(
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
