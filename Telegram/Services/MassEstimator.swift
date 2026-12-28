import Foundation

struct MassEstimator {
    /// Effective modal mass is identified using a known reference mass:
    /// m_eff = m_ref / ((f_baseline / f_reference)^2 - 1)
    /// The candidate estimate then uses m = m_eff * ((f0 / f_loaded)^2 - 1).
    /// This is valid only for the same mode and approximately unchanged stiffness.
    static func effectiveModalMassGrams(
        referenceMassGrams: Double,
        baselineFrequencyHz: Double,
        referenceLoadedFrequencyHz: Double
    ) -> Double? {
        guard referenceMassGrams > 0, baselineFrequencyHz > 0,
              referenceLoadedFrequencyHz > 0,
              referenceLoadedFrequencyHz < baselineFrequencyHz else { return nil }
        let ratio = pow(baselineFrequencyHz / referenceLoadedFrequencyHz, 2) - 1
        guard ratio > 1e-9 else { return nil }
        return referenceMassGrams / ratio
    }

    static func estimateAddedMassGrams(
        effectiveModalMassGrams: Double,
        baselineFrequencyHz: Double,
        loadedFrequencyHz: Double
    ) -> Double? {
        guard effectiveModalMassGrams > 0, baselineFrequencyHz > 0,
              loadedFrequencyHz > 0, loadedFrequencyHz <= baselineFrequencyHz else { return nil }
        let estimate = effectiveModalMassGrams *
            (pow(baselineFrequencyHz / loadedFrequencyHz, 2) - 1)
        return estimate.isFinite && estimate >= 0 ? estimate : nil
    }
}
