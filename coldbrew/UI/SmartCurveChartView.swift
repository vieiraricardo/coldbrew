import SwiftUI

struct SmartCurveChartView: View {
    let cpuTemperatureC: Double
    let profile: SmartCurveProfile
    let deltaRPM: Double

    var body: some View {
        VStack(spacing: 4) {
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

                // Horizontal grid hairlines
                for (y, opacity) in [(gridTopY, 0.06), (midY, 0.06), (bottomY, 0.08)] {
                    var line = Path()
                    line.move(to: CGPoint(x: 0, y: y))
                    line.addLine(to: CGPoint(x: width, y: y))
                    context.stroke(line, with: .color(Color.white.opacity(opacity)), lineWidth: 1)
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
                    let smartY = yForFraction(SmartFanCurve.proactiveFraction(temperatureC: temp, profile: profile))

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

                // macOS dashed baseline
                context.stroke(
                    baselinePath,
                    with: .color(ColdBrewTheme.textMuted),
                    style: StrokeStyle(lineWidth: 1.4, lineCap: .round, dash: [4, 4])
                )

                // Area gradient under Cold Brew curve
                let gradient = Gradient(stops: [
                    .init(color: ColdBrewTheme.accentCurve.opacity(0.18), location: 0),
                    .init(color: ColdBrewTheme.accentCurve.opacity(0.0), location: 1)
                ])
                context.fill(
                    areaPath,
                    with: .linearGradient(
                        gradient,
                        startPoint: CGPoint(x: 0, y: 0),
                        endPoint: CGPoint(x: 0, y: height)
                    )
                )

                // Cold Brew proactive curve
                context.stroke(
                    proactivePath,
                    with: .color(ColdBrewTheme.accentCurve),
                    style: StrokeStyle(lineWidth: 2.0, lineCap: .round, lineJoin: .round)
                )

                // Active operating point
                let activeTemp = min(max(cpuTemperatureC, SmartFanCurve.minScaleTempC), SmartFanCurve.maxScaleTempC)
                let activeX = xForTemp(activeTemp)
                let activeBaseY = yForFraction(SmartFanCurve.macOSBaselineFraction(temperatureC: activeTemp))
                let activeSmartY = yForFraction(SmartFanCurve.proactiveFraction(temperatureC: activeTemp, profile: profile))

                if abs(activeBaseY - activeSmartY) > 4 {
                    var deltaLine = Path()
                    deltaLine.move(to: CGPoint(x: activeX, y: activeSmartY + 4))
                    deltaLine.addLine(to: CGPoint(x: activeX, y: activeBaseY - 2))
                    context.stroke(
                        deltaLine,
                        with: .color(ColdBrewTheme.textPrimary.opacity(0.40)),
                        style: StrokeStyle(lineWidth: 1.2, dash: [2, 3])
                    )
                }

                let baseDot = Path(ellipseIn: CGRect(x: activeX - 2.6, y: activeBaseY - 2.6, width: 5.2, height: 5.2))
                context.fill(baseDot, with: .color(ColdBrewTheme.textMuted))

                let halo = Path(ellipseIn: CGRect(x: activeX - 7.5, y: activeSmartY - 7.5, width: 15, height: 15))
                context.fill(halo, with: .color(ColdBrewTheme.textPrimary.opacity(0.18)))

                let activeDot = Path(ellipseIn: CGRect(x: activeX - 3.8, y: activeSmartY - 3.8, width: 7.6, height: 7.6))
                context.fill(activeDot, with: .color(ColdBrewTheme.textPrimary))
                context.stroke(activeDot, with: .color(ColdBrewTheme.toggleActiveKnob), lineWidth: 1.5)
            }
            .frame(height: 88)

            HStack {
                Text("40°")
                    .font(ColdBrewFont.mono(10))
                    .foregroundStyle(ColdBrewTheme.textMonoMuted)
                Spacer()
                Text("55°")
                    .font(ColdBrewFont.mono(10))
                    .foregroundStyle(ColdBrewTheme.textMonoMuted)
                Spacer()
                Text(operatingPointCaption)
                    .font(ColdBrewFont.mono(10, weight: .semibold))
                    .foregroundStyle(ColdBrewTheme.textPrimary)
                Spacer()
                Text("95°")
                    .font(ColdBrewFont.mono(10))
                    .foregroundStyle(ColdBrewTheme.textMonoMuted)
            }
        }
    }

    private var operatingPointCaption: String {
        let tempText = "\(ColdBrewFormatter.temperatureWhole(cpuTemperatureC))°"
        let deltaRounded = (deltaRPM / 100.0).rounded() * 100.0
        if deltaRounded >= 100 {
            return "\(tempText) · +\(ColdBrewFormatter.rpmCompact(deltaRounded)) RPM"
        }
        return "\(tempText) · base"
    }
}
