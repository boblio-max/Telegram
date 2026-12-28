import SwiftUI

struct ContentView: View {
    @StateObject private var sensor = SensorEngine()
    @StateObject private var haptics = HapticEngine()
    @State private var baseline: TrialSummary?
    @State private var trials: [TrialSummary] = []
    @State private var referenceMass = "50"
    @State private var referenceFrequency = ""
    @State private var loadedFrequency = ""
    @State private var estimatedMass: Double?
    @State private var isBusy = false
    @State private var exportURL: URL?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    header
                    statusPanel
                    calibrationPanel
                    measurementPanel
                    estimatorPanel
                    exportPanel
                    Text("Research prototype only. Readings are not validated and must not be treated as accurate measurements.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding()
            }
            .navigationTitle("Telegram")
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Text("iPhone lab").font(.caption).foregroundStyle(.secondary) } }
            .onAppear { haptics.prepare() }
            .fileExporter(
                isPresented: Binding(get: { exportURL != nil }, set: { if !$0 { exportURL = nil } }),
                document: exportURL.map { CSVDocument(url: $0) } ?? CSVDocument(data: Data()),
                contentType: .commaSeparatedText,
                defaultFilename: "Telegram-measurements"
            ) { _ in exportURL = nil }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Vibration mass research").font(.title2.bold())
            Text("Capture repeatable haptic responses and inspect whether added mass shifts the mechanical signature.")
                .font(.subheadline).foregroundStyle(.secondary)
        }
    }

    private var statusPanel: some View {
        GroupBox("Hardware status") {
            VStack(alignment: .leading, spacing: 8) {
                Label(sensor.status, systemImage: "waveform.path")
                Label(haptics.status, systemImage: "iphone.radiowaves.left.and.right")
                Text("Measured sample rate: \(sensor.latestSampleRateHz, specifier: "%.1f") Hz")
                    .font(.caption).foregroundStyle(.secondary)
            }.frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var calibrationPanel: some View {
        GroupBox("1 · Unloaded baseline") {
            VStack(alignment: .leading, spacing: 10) {
                Text("Keep the phone in the same position and on the same support surface for every trial.")
                    .font(.caption).foregroundStyle(.secondary)
                Button("Record unloaded baseline") { Task { await capture(label: "baseline", isBaseline: true) } }
                    .buttonStyle(.borderedProminent).disabled(isBusy)
                if let baseline {
                    featureRows(baseline)
                    Text("Baseline dominant frequency: \(baseline.dominantFrequency.map { String(format: "%.2f Hz", $0) } ?? "Not detected")")
                        .font(.caption)
                }
            }
        }
    }

    private var measurementPanel: some View {
        GroupBox("2 · Loaded trials") {
            VStack(alignment: .leading, spacing: 10) {
                Text("Place a small, stable test object gently in the same marked position. Each trial sends a short haptic pulse and records accelerometer data.")
                    .font(.caption).foregroundStyle(.secondary)
                Button("Record 10 loaded trials") {
                    Task {
                        isBusy = true
                        for index in 1...10 {
                            haptics.pulse()
                            try? await Task.sleep(for: .milliseconds(120))
                            await capture(label: "loaded_\(index)", isBaseline: false, pulseFirst: false)
                            try? await Task.sleep(for: .milliseconds(250))
                        }
                        isBusy = false
                    }
                }
                .buttonStyle(.borderedProminent)
                .disabled(isBusy || baseline == nil)
                ForEach(trials) { trial in
                    HStack {
                        Text(trial.label)
                        Spacer()
                        Text(trial.dominantFrequency.map { String(format: "%.2f Hz", $0) } ?? "No peak")
                            .monospacedDigit().foregroundStyle(.secondary)
                    }.font(.caption)
                }
            }
        }
    }

    private var estimatorPanel: some View {
        GroupBox("3 · Candidate equation") {
            VStack(alignment: .leading, spacing: 10) {
                Text("The frequency-ratio equation needs an effective modal mass, identified using a known reference mass. This is a hypothesis until the same mechanical mode is verified.")
                    .font(.caption).foregroundStyle(.secondary)
                TextField("Known reference mass (g)", text: $referenceMass).keyboardType(.decimalPad)
                    .textFieldStyle(.roundedBorder)
                TextField("Reference loaded frequency (Hz)", text: $referenceFrequency).keyboardType(.decimalPad)
                    .textFieldStyle(.roundedBorder)
                TextField("Unknown loaded frequency (Hz)", text: $loadedFrequency).keyboardType(.decimalPad)
                    .textFieldStyle(.roundedBorder)
                Button("Estimate mass") {
                    guard let base = baseline?.dominantFrequency,
                          let refMass = Double(referenceMass),
                          let refFreq = Double(referenceFrequency),
                          let loadedFreq = Double(loadedFrequency),
                          let effective = MassEstimator.effectiveModalMassGrams(
                            referenceMassGrams: refMass,
                            baselineFrequencyHz: base,
                            referenceLoadedFrequencyHz: refFreq
                          ) else { estimatedMass = nil; return }
                    estimatedMass = MassEstimator.estimateAddedMassGrams(
                        effectiveModalMassGrams: effective,
                        baselineFrequencyHz: base,
                        loadedFrequencyHz: loadedFreq
                    )
                }.buttonStyle(.bordered).disabled(baseline == nil)
                if let estimatedMass {
                    Text("Candidate estimate: \(estimatedMass, specifier: "%.2f") g")
                        .font(.title3.bold())
                }
            }
        }
    }

    private var exportPanel: some View {
        GroupBox("4 · Export experiment data") {
            VStack(alignment: .leading, spacing: 8) {
                Text("Exports raw timestamped samples and per-trial signal summaries.")
                    .font(.caption).foregroundStyle(.secondary)
                Button("Export CSV") {
                    exportURL = CSVExporter.export(trials: trials, baseline: baseline)
                }.buttonStyle(.bordered).disabled(baseline == nil && trials.isEmpty)
            }
        }
    }

    private func featureRows(_ trial: TrialSummary) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("Samples: \(trial.sampleCount) · Duration: \(trial.duration, specifier: "%.2f") s")
            Text("RMS: \(trial.rmsMagnitude, specifier: "%.5f") g · Peak: \(trial.peakMagnitude, specifier: "%.5f") g")
            Text("Measured rate: \(trial.actualSampleRate, specifier: "%.1f") Hz")
        }.font(.caption).foregroundStyle(.secondary)
    }

    private func capture(label: String, isBaseline: Bool, pulseFirst: Bool = true) async {
        guard !isBusy || label == "baseline" else { return }
        isBusy = true
        if pulseFirst { haptics.pulse(); try? await Task.sleep(for: .milliseconds(120)) }
        let samples = await sensor.startRecording(duration: 2.5)
        let features = SignalProcessor.features(from: samples)
        let summary = TrialSummary(
            label: label, sampleCount: features.sampleCount, duration: features.duration,
            actualSampleRate: features.sampleRateHz, peakMagnitude: features.peakMagnitude,
            rmsMagnitude: features.rmsMagnitude, dominantFrequency: features.dominantFrequencyHz,
            decayRate: features.decayRatePerSecond, samples: samples
        )
        if isBaseline { baseline = summary } else { trials.append(summary) }
        isBusy = false
    }
}

import UniformTypeIdentifiers

struct CSVDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.commaSeparatedText] }
    var data: Data
    init(data: Data) { self.data = data }
    init(url: URL) { self.data = (try? Data(contentsOf: url)) ?? Data() }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}
