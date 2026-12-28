import Foundation
import Combine
import CoreHaptics

@MainActor
final class HapticEngine: ObservableObject {
    @Published private(set) var isAvailable = false
    @Published var status = "Haptics not initialized"
    private var engine: CHHapticEngine?

    func prepare() {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else {
            status = "Haptics unavailable on this device"
            isAvailable = false
            return
        }
        do {
            let newEngine = try CHHapticEngine()
            newEngine.stoppedHandler = { [weak self] reason in
                Task { @MainActor in
                    self?.status = "Haptic engine stopped: \(reason.rawValue)"
                }
            }
            newEngine.resetHandler = { [weak self] in
                Task { @MainActor in
                    do { try self?.engine?.start() }
                    catch { self?.status = "Haptic reset failed: \(error.localizedDescription)" }
                }
            }
            try newEngine.start()
            engine = newEngine
            isAvailable = true
            status = "Haptic engine ready"
        } catch {
            status = "Haptic initialization failed: \(error.localizedDescription)"
            isAvailable = false
        }
    }

    func pulse() {
        guard let engine, isAvailable else {
            status = "Haptics unavailable"
            return
        }
        do {
            let event = CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.8),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.35)
                ],
                relativeTime: 0
            )
            let pattern = try CHHapticPattern(events: [event], parameters: [])
            let player = try engine.makePlayer(with: pattern)
            try player.start(atTime: 0)
        } catch {
            status = "Pulse failed: \(error.localizedDescription)"
        }
    }
}
