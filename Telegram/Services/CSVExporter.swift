import Foundation

enum CSVExporter {
    static func export(trials: [TrialSummary], baseline: TrialSummary?) -> URL? {
        var lines = ["record_type,trial_label,timestamp,x_g,y_g,z_g,magnitude_g,sample_rate_hz,dominant_frequency_hz,rms_g,peak_g,decay_rate_per_s"]
        let all = (baseline.map { [$0] } ?? []) + trials
        for trial in all {
            for sample in trial.samples {
                lines.append("sample,\(escape(trial.label)),\(sample.timestamp),\(sample.x),\(sample.y),\(sample.z),\(sample.magnitude),,,,,")
            }
            lines.append("summary,\(escape(trial.label)),,,,,,\(trial.actualSampleRate),\(trial.dominantFrequency ?? 0),\(trial.rmsMagnitude),\(trial.peakMagnitude),\(trial.decayRate ?? 0)")
        }
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("Telegram-\(Date.now.timeIntervalSince1970).csv")
        do {
            try lines.joined(separator: "\n").write(to: url, atomically: true, encoding: .utf8)
            return url
        } catch { return nil }
    }

    private static func escape(_ value: String) -> String {
        "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }
}
