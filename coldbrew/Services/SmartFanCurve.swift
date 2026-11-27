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

    static func proactiveFraction(temperatureC: Double, profile: SmartCurveProfile) -> Double {
        let start = profile.startTemperatureC
        guard temperatureC > start else { return 0 }

        let t = clamp((temperatureC - start) / (maxScaleTempC - start), min: 0, max: 1)

        let gamma: Double
        switch profile {
        case .gentle:
            gamma = 1.05
        case .balanced:
            gamma = 0.88
        case .aggressive:
            gamma = 0.72
        }

        let warped = pow(t, gamma)
        return warped * warped * (3 - 2 * warped)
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
