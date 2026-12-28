import Foundation
import CoreMotion

@MainActor
final class SensorEngine: ObservableObject {
    @Published private(set) var isRecording = false
    @Published private(set) var latestSampleRateHz: Double = 0
    @Published private(set) var samples: [AccelerationSample] = []
    @Published var status = "Ready"

    private let manager = CMMotionManager()
    private let queue: OperationQueue = {
        let queue = OperationQueue()
        queue.name = "Telegram.CoreMotion"
        queue.qualityOfService = .userInitiated
        return queue
    }()

    func startRecording(duration: TimeInterval = 2.0) async -> [AccelerationSample] {
        guard manager.isAccelerometerAvailable else {
            status = "Accelerometer unavailable"
            return []
        }
        guard !isRecording else { return [] }

        isRecording = true
        status = "Recording accelerometer"

        let interval = 1.0 / 200.0
        manager.accelerometerUpdateInterval = interval
        samples = []

        let collected = await withCheckedContinuation { continuation in
            let lock = NSLock()
            var buffer: [AccelerationSample] = []
            let start = ProcessInfo.processInfo.systemUptime

            manager.startAccelerometerUpdates(to: queue) { [weak self] data, error in
                if error != nil { return }
                guard let data else { return }

                let a = data.acceleration
                let t = data.timestamp
                let sample = AccelerationSample(
                    timestamp: t,
                    x: a.x, y: a.y, z: a.z,
                    magnitude: sqrt(a.x * a.x + a.y * a.y + a.z * a.z)
                )

                lock.lock()
                buffer.append(sample)
                let finished = t - start >= duration
                lock.unlock()

                if finished {
                    self?.manager.stopAccelerometerUpdates()
                    lock.lock()
                    let result = buffer
                    lock.unlock()
                    continuation.resume(returning: result)
                }
            }
        }

        manager.stopAccelerometerUpdates()
        isRecording = false
        samples = collected

        if collected.count > 1 {
            let intervals = zip(collected.dropFirst(), collected).map { $0.timestamp - $1.timestamp }
            let mean = intervals.reduce(0, +) / Double(intervals.count)
            latestSampleRateHz = mean > 0 ? 1.0 / mean : 0
        } else {
            latestSampleRateHz = 0
        }

        status = "Captured \(collected.count) samples"
        return collected
    }
}
