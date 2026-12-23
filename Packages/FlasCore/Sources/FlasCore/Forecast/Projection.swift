import Foundation

/// The three calorie numbers on the Burn screen: rate now, hour pace and the
/// projected finish with its band.
public enum Projection {
    /// Per-minute damping of the power sag, so the projected trend flattens out.
    public static let phi = 0.97

    /// P̂(t+h) = P_now − sag · (1 − φ^h) / (1 − φ). Sag is positive when power falls.
    public static func projectedPower(now: Double, sagPerMinute: Double, minutesAhead h: Double) -> Double {
        now - sagPerMinute * (1 - pow(phi, h)) / (1 - phi)
    }

    /// Projected total at the planned end: burned so far, plus the hold minutes
    /// left on the damped power path, plus the known cool-down (one power per minute).
    public static func finish(
        burned: Double, powerNow: Double, sagPerMinute: Double, residualSigmaWatts: Double,
        holdMinutesLeft: Double, coolDownPowers: [Double], model: EnergyModel, rer: Double,
        bandFraction: Double
    ) -> (kcal: Double, band: Double) {
        var kcal = burned
        var minute = 0.0
        let holdLeft = max(holdMinutesLeft, 0)
        while minute < holdLeft {
            let length = min(1, holdLeft - minute)
            let power = max(projectedPower(now: powerNow, sagPerMinute: sagPerMinute, minutesAhead: minute + length), 0)
            kcal += model.totalKcalPerMinute(power: power, rer: rer) * length
            minute += length
        }
        for power in coolDownPowers {
            kcal += model.totalKcalPerMinute(power: power, rer: rer)
        }
        // How much one watt of error moves the rate, so a power σ becomes a kcal σ.
        let kcalPerWatt = model.totalKcalPerMinute(power: powerNow + 1, rer: rer) - model.totalKcalPerMinute(power: powerNow, rer: rer)
        let forecastSigma = residualSigmaWatts * kcalPerWatt * holdLeft.squareRoot()
        let modelSigma = bandFraction * kcal
        return (kcal, (modelSigma * modelSigma + forecastSigma * forecastSigma).squareRoot())
    }

    /// Metabolic rate from the last 30 s of power, in kcal per hour.
    public static func ratePerHour(powers30s: [Double], model: EnergyModel, rer: Double) -> Double {
        guard !powers30s.isEmpty else { return 0 }
        let mean = powers30s.reduce(0, +) / Double(powers30s.count)
        return model.totalKcalPerMinute(power: mean, rer: rer) * 60
    }

    /// Under an hour: burned so far plus a forecast for the rest of the hour.
    /// After the first hour: the trailing 60 minutes.
    /// `forecastPerMinute` receives minutes ahead (1, 2, …) and returns kcal for that minute.
    public static func hourPace(kcalPerMinuteSoFar: [Double], forecastPerMinute: (Double) -> Double) -> Double {
        if kcalPerMinuteSoFar.count >= 60 {
            return kcalPerMinuteSoFar.suffix(60).reduce(0, +)
        }
        let sum = kcalPerMinuteSoFar.reduce(0, +)
        let remaining = 60 - kcalPerMinuteSoFar.count
        return sum + (1...max(remaining, 1)).prefix(remaining).reduce(0) { $0 + forecastPerMinute(Double($1)) }
    }
}
