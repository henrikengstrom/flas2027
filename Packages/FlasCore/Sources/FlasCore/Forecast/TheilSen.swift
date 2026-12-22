/// Robust slope: the median of all pairwise slopes. One bad minute does not move it.
public enum TheilSen {
    public static func slope(_ points: [(x: Double, y: Double)]) -> Double? {
        var slopes: [Double] = []
        for i in points.indices {
            for j in points.indices where j > i {
                let dx = points[j].x - points[i].x
                if dx != 0 { slopes.append((points[j].y - points[i].y) / dx) }
            }
        }
        guard !slopes.isEmpty else { return nil }
        slopes.sort()
        let mid = slopes.count / 2
        return slopes.count.isMultiple(of: 2) ? (slopes[mid - 1] + slopes[mid]) / 2 : slopes[mid]
    }

    /// Spread of the points around the fitted line through their medians.
    public static func residualSigma(_ points: [(x: Double, y: Double)], slope: Double) -> Double {
        guard points.count > 2 else { return 0 }
        let intercepts = points.map { $0.y - slope * $0.x }.sorted()
        let intercept = intercepts[intercepts.count / 2]
        let residuals = points.map { $0.y - (intercept + slope * $0.x) }
        let mean = residuals.reduce(0, +) / Double(residuals.count)
        let variance = residuals.reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / Double(residuals.count - 1)
        return variance.squareRoot()
    }
}
