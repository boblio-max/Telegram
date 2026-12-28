import Foundation

struct SignalFeatures {
    let sampleCount: Int
    let duration: Double
    let sampleRateHz: Double
    let peakMagnitude: Double
    let rmsMagnitude: Double
    let dominantFrequencyHz: Double?
    let decayRatePerSecond: Double?
}

enum SignalProcessor {
    static func features(from samples: [AccelerationSample]) -> SignalFeatures {
        guard samples.count > 1 else {
            return SignalFeatures(sampleCount: samples.count, duration: 0, sampleRateHz: 0,
                                  peakMagnitude: 0, rmsMagnitude: 0,
                                  dominantFrequencyHz: nil, decayRatePerSecond: nil)
        }

        let times = samples.map(\\.timestamp)
        let duration = (times.last ?? 0) - (times.first ?? 0)
        let intervals = zip(times.dropFirst(), times).map { $0 - $1 }
        let meanInterval = intervals.isEmpty ? 0 : intervals.reduce(0, +) / Double(intervals.count)
        let rate = meanInterval > 0 ? 1 / meanInterval : 0

        // Remove the mean from acceleration magnitude before basic spectral analysis.
        let values = samples.map(\\.magnitude)
        let mean = values.reduce(0, +) / Double(values.count)
        let centered = values.map { $0 - mean }
        let peak = centered.map(abs).max() ?? 0
        let rms = sqrt(centered.reduce(0) { $0 + $1 * $1 } / Double(centered.count))
        let dominant = dominantFrequency(values: centered, sampleRate: rate)
        let decay = estimateDecay(values: centered, times: times)

        return SignalFeatures(sampleCount: samples.count, duration: duration, sampleRateHz: rate,
                              peakMagnitude: peak, rmsMagnitude: rms,
                              dominantFrequencyHz: dominant, decayRatePerSecond: decay)
    }

    // Direct DFT is intentionally used for a small, transparent first prototype.
    // It is a coarse feature extractor, not a validated modal-identification algorithm.
    private static func dominantFrequency(values: [Double], sampleRate: Double) -> Double? {
        let n = values.count
        guard n >= 16, sampleRate > 0 else { return nil }
        let upper = n / 2
        guard upper > 2 else { return nil }
        var bestIndex = 1
        var bestPower = -Double.infinity

        for k in 1..<upper {
            var real = 0.0
            var imaginary = 0.0
            for i in 0..<n {
                let angle = 2 * Double.pi * Double(k * i) / Double(n)
                real += values[i] * cos(angle)
                imaginary -= values[i] * sin(angle)
            }
            let power = real * real + imaginary * imaginary
            if power > bestPower {
                bestPower = power
                bestIndex = k
            }
        }
        return Double(bestIndex) * sampleRate / Double(n)
    }

    // Fits log(abs(envelope)) against time using a simple peak-envelope proxy.
    // Returns nil when too few useful points exist; validate against ring-down data.
    private static func estimateDecay(values: [Double], times: [Double]) -> Double? {
        guard values.count == times.count, values.count >= 20 else { return nil }
        let stride = max(1, values.count / 40)
        var points: [(Double, Double)] = []
        for start in Swift.stride(from: 0, to: values.count - stride, by: stride) {
            let end = min(values.count, start + stride)
            let localPeak = values[start..<end].map(abs).max() ?? 0
            if localPeak > 1e-8 {
                points.append((times[start], log(localPeak)))
            }
        }
        guard points.count >= 4 else { return nil }
        let meanX = points.map(\.0).reduce(0, +) / Double(points.count)
        let meanY = points.map(\.1).reduce(0, +) / Double(points.count)
        let numerator = points.reduce(0) { $0 + ($1.0 - meanX) * ($1.1 - meanY) }
        let denominator = points.reduce(0) { $0 + pow($1.0 - meanX, 2) }
        guard denominator > 0 else { return nil }
        let slope = numerator / denominator
        return slope < 0 ? -slope : nil
    }
}
