# Telegram — iPhone Vibration Mass Research

An iOS research prototype for investigating whether an iPhone 15 Pro can estimate added mass from its haptic response and Core Motion accelerometer measurements.

## Status

**Experimental data-collection prototype. Not a validated weighing scale.**

The app records an unloaded baseline and repeated loaded trials, extracts basic signal features, and exports timestamped CSV data. It also includes a clearly marked candidate frequency-ratio estimator.

## Important physics limitation

For a single-degree-of-freedom oscillator with unchanged stiffness,

\[
m_{added}=m_{eff,0}\left[\left(\frac{f_0}{f_1}\right)^2-1\right].
\]

The effective unloaded mass \(m_{eff,0}\) is not known from an unloaded frequency measurement alone. The estimator therefore requires a known reference mass calibration in addition to the unloaded baseline. The app does not silently assume that the phone's physical mass is its effective modal mass.

Also, a dominant spectral peak during haptic excitation may be the excitation frequency rather than a natural resonance. Treat extracted frequencies as exploratory features until ring-down behavior and mode identity are experimentally validated.

## Prototype workflow

1. Place the phone in a repeatable orientation on a repeatable support surface.
2. Record an unloaded baseline.
3. Optionally record a known reference mass to identify effective modal mass.
4. Record repeated loaded trials.
5. Inspect frequency, RMS, peak acceleration, and decay proxy.
6. Export raw samples and trial summaries as CSV.

## Build

Open `Telegram.xcodeproj` in Xcode, select an iPhone 15 Pro (or another supported iPhone), set a unique signing team and bundle identifier, then run.

CoreHaptics availability and device behavior are checked at runtime. iOS does not expose raw Taptic Engine motor drive or guarantee a calibrated mechanical impulse. Haptic patterns here are repeatable software requests, not calibrated force inputs.

## Data integrity

- Raw accelerometer samples retain Core Motion timestamps.
- Sampling interval is calculated from timestamps, not assumed from the requested update interval.
- Each trial is kept separate; the app reports variability instead of hiding it with a single average.
- CSV exports include metadata and raw samples.

## Safety / device care

Use only small, soft, stable test objects and avoid loading, pressing, or striking the display. Do not use fragile, sharp, hot, liquid, or heavy objects. Stop if the phone moves, heats, or behaves unexpectedly.

## Next research questions

- Is a repeatable ring-down mode observable in the accelerometer bandwidth?
- Does its frequency shift monotonically with known added mass?
- How strongly do support surface, object position, and contact compliance affect the response?
- Can the same modal parameter be tracked across unloaded and loaded states?
