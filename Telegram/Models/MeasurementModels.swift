import Foundation

struct AccelerationSample: Codable, Identifiable {
    var id: Double { timestamp }
    let timestamp: Double
    let x: Double
    let y: Double
    let z: Double
    let magnitude: Double
}

struct TrialSummary: Identifiable {
    let id = UUID()
    let label: String
    let sampleCount: Int
    let duration: Double
    let actualSampleRate: Double
    let peakMagnitude: Double
    let rmsMagnitude: Double
    let dominantFrequency: Double?
    let decayRate: Double?
    let samples: [AccelerationSample]
}

struct CalibrationState {
    var baselineFrequencyHz: Double?
    var effectiveModalMassGrams: Double?
    var referenceMassGrams: Double?
}
