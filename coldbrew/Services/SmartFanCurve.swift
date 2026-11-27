import Foundation
import IOKit

nonisolated enum SmartFanCurve {
    static let minScaleTempC: Double = 40
    static let maxScaleTempC: Double = 95

    static func macOSBaselineRPM(temperatureC: Double, minRPM: Double, maxRPM: Double) -> Double {
        let fraction = macOSBaselineFraction(temperatureC: temperatureC)
        return interpolateRPM(fraction: fraction, minRPM: minRPM, maxRPM: maxRPM)
    }

    static func targetRPM(
        temperatureC: Double,
        profile: SmartCurveProfile,
        minRPM: Double,
        maxRPM: Double
    ) -> Double {
        let fraction = proactiveFraction(temperatureC: temperatureC, profile: profile)
        return interpolateRPM(fraction: fraction, minRPM: minRPM, maxRPM: maxRPM)
    }

    static func macOSBaselineFraction(temperatureC: Double) -> Double {
        let idleKnee = 72.0
        guard temperatureC > idleKnee else { return 0 }
        let t = clamp((temperatureC - idleKnee) / (maxScaleTempC - idleKnee), min: 0, max: 1)
        return t * t * (3 - 2 * t)
    }

    static func curveParameters(for profile: SmartCurveProfile) -> (start: Double, smoothWeight: Double, powerExponent: Double) {
        switch profile {
        case .gentle:
            return (start: profile.startTemperatureC, smoothWeight: 0.70, powerExponent: 0.90)
        case .balanced:
            return (start: profile.startTemperatureC, smoothWeight: 0.60, powerExponent: 0.72)
        case .aggressive:
            return (start: profile.startTemperatureC, smoothWeight: 0.45, powerExponent: 0.58)
        }
    }

    static func proactiveFraction(temperatureC: Double, profile: SmartCurveProfile) -> Double {
        let params = curveParameters(for: profile)
        return proactiveFraction(
            temperatureC: temperatureC,
            startTemperatureC: params.start,
            smoothWeight: params.smoothWeight,
            powerExponent: params.powerExponent
        )
    }

    static func proactiveFraction(
        temperatureC: Double,
        startTemperatureC: Double,
        smoothWeight: Double,
        powerExponent: Double
    ) -> Double {
        let baseline = macOSBaselineFraction(temperatureC: temperatureC)
        guard temperatureC > startTemperatureC else { return baseline }

        let t = clamp((temperatureC - startTemperatureC) / (maxScaleTempC - startTemperatureC), min: 0, max: 1)
        let s = t * t * (3 - 2 * t)
        let powerWeight = 1.0 - smoothWeight
        let proactive = clamp(smoothWeight * s + powerWeight * pow(t, powerExponent), min: 0, max: 1)

        return Swift.max(proactive, baseline)
    }

    static func shouldApplyUpdate(
        currentTargetRPM: Double?,
        proposedRPM: Double,
        deadbandRPM: Double = 60
    ) -> Bool {
        guard let currentTargetRPM else { return true }
        return abs(proposedRPM - currentTargetRPM) >= deadbandRPM
    }

    private static func interpolateRPM(fraction: Double, minRPM: Double, maxRPM: Double) -> Double {
        let lower = min(minRPM, maxRPM)
        let upper = max(minRPM, maxRPM)
        return lower + clamp(fraction, min: 0, max: 1) * (upper - lower)
    }

    private static func clamp(_ value: Double, min lower: Double, max upper: Double) -> Double {
        Swift.min(Swift.max(value, lower), upper)
    }
}
